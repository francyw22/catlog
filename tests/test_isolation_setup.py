import argparse
import contextlib
import io
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'catlog'))
import lune_engine
import lune_setup
from bot.runner import _failure_reason


class IsolationDiagnostics(unittest.TestCase):
    def test_setup_failure_is_sanitized_and_propagated(self):
        args = argparse.Namespace(timeout=2, budget=2, raw=None)
        def fake_run(cmd, **kw):
            kw['stderr'].write(b'private /tmp/secret\nCATLOG_ISOLATION_SETUP_FAILED: untrusted detail\n')
            return subprocess.CompletedProcess(cmd, 1)
        with tempfile.TemporaryDirectory() as tmp, patch.object(lune_engine.subprocess, 'run', side_effect=fake_run):
            output = Path(tmp) / 'out.lua'
            stderr = io.StringIO()
            with contextlib.redirect_stderr(stderr):
                lune_engine.deobfuscate('input.lua', '', str(output), args)
            self.assertEqual(output.read_bytes(), b'')
            self.assertEqual(_failure_reason(stderr.getvalue()), 'isolated Lune runner setup failed; check namespaces and mounts')
            self.assertNotIn('secret', stderr.getvalue())

    def test_preflight_runs_real_runner_and_rejects_broken_setup(self):
        fake = subprocess.CompletedProcess([], 1, stdout=b'', stderr=b'')
        with patch.object(lune_setup.Path, 'is_file', return_value=True), \
             patch.object(lune_setup.os, 'access', return_value=True), \
             patch.object(lune_setup.binpath, 'arch_problem', return_value=None), \
             patch.object(lune_setup.binpath, 'tool', return_value='/bin/true'), \
             patch.object(lune_setup.shutil, 'which', return_value='/bin/true'), \
             patch.object(lune_setup.subprocess, 'run', return_value=fake) as run:
            issues = lune_setup.problems()
        self.assertIn('isolated Lune preflight failed', issues[0])
        self.assertTrue(run.call_args.args[0][0].endswith('run_lune_isolated.sh'))
        self.assertNotIn('DISCORD_TOKEN', run.call_args.kwargs['env'])

    def test_missing_namespace_fails_closed_without_running_sample(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            fake_stat = root / 'stat'
            fake_stat.write_text('#!/bin/sh\nexit 1\n')
            fake_stat.chmod(0o755)
            sample = root / 'sample.lua'
            sample.write_text('print("must not run")')
            env = dict(os.environ, LUNE_BIN='/bin/true', PATH=str(root) + os.pathsep + os.environ.get('PATH', ''))
            result = subprocess.run([str(ROOT / 'tools/run_lune_isolated.sh'), str(sample)],
                                    env=env, capture_output=True, timeout=10)
            self.assertNotEqual(result.returncode, 0)
            self.assertEqual(result.stdout, b'')
            self.assertIn(b'cannot inspect user namespace; execution refused', result.stderr)

    def test_actual_namespace_runner_with_static_fixture(self):
        if sys.platform != 'linux' or not shutil.which('gcc'):
            self.skipTest('Linux and gcc are needed for the fixture')
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            source, binary, sample = root / 'fake.c', root / 'lune', root / 'sample.lua'
            source.write_text('''#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>
int main(void) {
  if (getenv("DISCORD_TOKEN") || access("/input.lua", R_OK) || access("/work/run.luau", R_OK)) return 9;
  puts("fixture reached isolated runtime");
  return 0;
}
''')
            built = subprocess.run(['gcc', '-static', str(source), '-o', str(binary)], capture_output=True)
            if built.returncode:
                self.skipTest('static C compiler not available')
            sample.write_text('print("hi")')
            result = subprocess.run([str(ROOT / 'tools/run_lune_isolated.sh'), str(sample)],
                                    env=dict(os.environ, LUNE_BIN=str(binary), DISCORD_TOKEN='should-not-leak'),
                                    stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=20)
            if result.returncode and b'Operation not permitted' in result.stderr:
                self.skipTest('kernel namespaces or mounts unavailable')
            self.assertEqual(result.returncode, 0, result.stderr.decode('utf-8', 'replace'))
            self.assertEqual(result.stdout, b'fixture reached isolated runtime\n')

    def test_synthetic_proc_fallback_runs_lune_without_proc_mount(self):
        """Kernels that refuse mounting procfs still get a working runner.

        Restricted environments (UserLAnd, some containers) reject a new
        procfs instance even inside an unprivileged user namespace. Lune only
        reads /proc/self/exe to locate its own binary, so the runner falls
        back to a synthetic proc containing exactly that symlink. A dynamic
        binary that merely needs the loader (like a real Lune build) proves
        the chroot still resolves its runtime libraries in that mode.
        """
        if sys.platform != 'linux' or not shutil.which('gcc'):
            self.skipTest('Linux and gcc are needed for the fixture')
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            source, binary, sample = root / 'fake.c', root / 'lune', root / 'sample.lua'
            # Read the symlink like Lune does: readlink("/proc/self/exe"),
            # then open that path and check it is a working executable.
            source.write_text('''#include <stdio.h>
#include <unistd.h>
#include <fcntl.h>
int main(void) {
  char buf[4096];
  ssize_t n = readlink("/proc/self/exe", buf, sizeof(buf) - 1);
  if (n <= 0) { puts("no proc self exe"); return 4; }
  buf[n] = 0;
  int fd = open(buf, O_RDONLY);
  if (fd < 0) { puts("exe path not openable"); return 5; }
  close(fd);
  puts("synthetic proc fallback ok");
  return 0;
}
''')
            built = subprocess.run(['gcc', str(source), '-o', str(binary)], capture_output=True)
            if built.returncode:
                self.skipTest('C compiler not available')
            sample.write_text('print("hi")')
            result = subprocess.run([str(ROOT / 'tools/run_lune_isolated.sh'), str(sample)],
                                    env=dict(os.environ, LUNE_BIN=str(binary), DISCORD_TOKEN='should-not-leak'),
                                    stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=20)
            if result.returncode and (b'Operation not permitted' in result.stderr
                                      or b'permission denied' in result.stderr
                                      or b' namespaces ' in result.stderr):
                self.skipTest('kernel namespaces or mounts unavailable')
            self.assertEqual(result.returncode, 0, result.stderr.decode('utf-8', 'replace'))
            self.assertEqual(result.stdout, b'synthetic proc fallback ok\n')

    def test_force_unisolated_mode_runs_without_namespaces(self):
        """CATLOG_FORCE_UNISOLATED=1 runs a working engine without namespaces.

        Hosts like UserLAnd cannot run the isolated runner at all; the opt-in
        reduced-safety mode must still execute the sample under limits and a
        clean environment, and announce the reduced safety on stderr.
        """
        if sys.platform != 'linux' or not shutil.which('gcc'):
            self.skipTest('Linux and gcc are needed for the fixture')
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            source, binary, sample = root / 'fake.c', root / 'lune', root / 'sample.lua'
            source.write_text('''#include <stdio.h>
#include <stdlib.h>
#include <string.h>
int main(int argc, char **argv) {
  if (getenv("DISCORD_TOKEN")) return 9;
  /* the runner invokes: <lune> run <run.luau> <input.lua> */
  const char *input = (argc >= 4) ? argv[3] : NULL;
  if (!input) return 8;
  FILE *f = fopen(input, "r");
  if (!f) return 7;
  fclose(f);
  puts("unisolated fixture ran the sample");
  return 0;
}
''')
            built = subprocess.run(['gcc', str(source), '-o', str(binary)], capture_output=True)
            if built.returncode:
                self.skipTest('C compiler not available')
            sample.write_text('print("hi")')
            result = subprocess.run([str(ROOT / 'tools/run_lune_isolated.sh'), str(sample)],
                                    env=dict(os.environ, LUNE_BIN=str(binary), DISCORD_TOKEN='should-not-leak',
                                             CATLOG_FORCE_UNISOLATED='1'),
                                    stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=20)
            self.assertEqual(result.returncode, 0, result.stderr.decode('utf-8', 'replace'))
            self.assertEqual(result.stdout, b'unisolated fixture ran the sample\n')
            self.assertIn(b'CATLOG_UNISOLATED_FALLBACK', result.stderr)

    def test_allow_mode_prefers_isolated_when_it_works(self):
        """CATLOG_ALLOW_UNISOLATED=1 must not weaken a working isolated setup."""
        if sys.platform != 'linux' or not shutil.which('gcc'):
            self.skipTest('Linux and gcc are needed for the fixture')
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            source, binary, sample = root / 'fake.c', root / 'lune', root / 'sample.lua'
            source.write_text('''#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>
int main(void) {
  if (getenv("DISCORD_TOKEN") || access("/input.lua", R_OK) || access("/work/run.luau", R_OK)) return 9;
  puts("fixture reached isolated runtime");
  return 0;
}
''')
            built = subprocess.run(['gcc', '-static', str(source), '-o', str(binary)], capture_output=True)
            if built.returncode:
                self.skipTest('static C compiler not available')
            sample.write_text('print("hi")')
            result = subprocess.run([str(ROOT / 'tools/run_lune_isolated.sh'), str(sample)],
                                    env=dict(os.environ, LUNE_BIN=str(binary), CATLOG_ALLOW_UNISOLATED='1'),
                                    stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=20)
            if result.returncode and b'Operation not permitted' in result.stderr:
                self.skipTest('kernel namespaces or mounts unavailable')
            self.assertEqual(result.returncode, 0, result.stderr.decode('utf-8', 'replace'))
            self.assertEqual(result.stdout, b'fixture reached isolated runtime\n')
            self.assertNotIn(b'CATLOG_UNISOLATED_FALLBACK', result.stderr)

    def test_preflight_failure_names_the_missing_kernel_capability(self):
        """The preflight turns runner diagnostics into an actionable sentence."""
        cases = {
            b'CATLOG_ISOLATION_SETUP_FAILED: user namespace was not isolated\n':
                'CATLOG_ALLOW_UNISOLATED=1',
            b'unshare: mount /proc/self/ns: Operation not permitted\n':
                'CATLOG_ALLOW_UNISOLATED=1',
            b'mount: /tmp/x: permission denied\nCATLOG_ISOLATION_SETUP_FAILED: isolated runner setup failed\n':
                'CATLOG_ALLOW_UNISOLATED=1',
            b'something else entirely\n':
                'isolated Lune preflight failed',
        }
        for stderr, expected in cases.items():
            with self.subTest(stderr=stderr):
                self.assertIn(expected, lune_setup._runner_failure(stderr))
