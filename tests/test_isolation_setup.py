import os
from pathlib import Path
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


class EngineSandboxTests(unittest.TestCase):
    """The direct-spawn engine: no shell, clean environment, hard limits."""

    def _fake_engine(self, root: Path) -> Path:
        """A static C engine that records how it was invoked."""
        source = root / 'engine.c'
        source.write_text('''#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
int main(int argc, char **argv) {
  /* write a file describing the invocation; the test asserts on it */
  const char *report = getenv("CATLOG_TEST_REPORT");
  if (!report) return 6;
  FILE *out = fopen(report, "w");
  if (!out) return 6;
  fprintf(out, "argv:");
  for (int i = 1; i < argc; i++) fprintf(out, " %s", argv[i]);
  fprintf(out, "\\nenv_token:%s\\nenv_path:%s\\n", getenv("DISCORD_TOKEN") ? "LEAKED" : "absent",
          getenv("PATH") ? getenv("PATH") : "absent");
  return 0;
}
''')
        binary = root / 'lune'
        built = subprocess.run(['gcc', '-static', str(source), '-o', str(binary)], capture_output=True)
        if built.returncode:
            self.skipTest('static C compiler not available')
        return binary

    def test_sample_runs_without_shell_and_without_secrets(self):
        """Direct exec: exact argv, no DISCORD_TOKEN, allowlisted env, private cwd."""
        if sys.platform != 'linux':
            self.skipTest('Linux is needed for the fixture')
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            binary = self._fake_engine(root)
            report = root / 'report.txt'
            sample = root / 'input.lua'
            sample.write_text('print("hi")')
            with patch.dict(os.environ, {'LUNE_BIN': str(binary), 'DISCORD_TOKEN': 'should-not-leak'}):
                proc = lune_engine._run_logger(binary, str(sample), 5,
                                               extra_env={'CATLOG_TEST_REPORT': str(report)})
            self.assertEqual(proc.returncode, 0, proc.stderr.decode('utf-8', 'replace'))
            text = report.read_text()
            self.assertIn(f'argv: run {lune_engine.DRIVER} {sample.resolve()}', text)
            self.assertIn('env_token:absent', text)
            self.assertEqual(text.split('env_path:')[1].split('\n')[0], os.environ['PATH'])
            self.assertNotIn('should-not-leak', text)

    def test_child_environment_is_built_not_inherited(self):
        """_run_logger builds the child env from scratch; inherited vars are dropped."""
        with tempfile.TemporaryDirectory() as tmp:
            sample = Path(tmp) / 'input.lua'
            sample.write_text('print("hi")')
            with patch.dict(os.environ, {'DISCORD_TOKEN': 'x', 'HOME': '/home/someone',
                                         'PATH': '/data/data/com.termux/files/usr/bin'}), \
                 patch.object(lune_engine.subprocess, 'run') as fake:
                fake.return_value = subprocess.CompletedProcess([], 0, stdout=b'{}', stderr=b'')
                lune_engine._run_logger(Path('/bin/true'), str(sample), 5)
                argv = fake.call_args.args[0]
                child_env = fake.call_args.kwargs['env']
            self.assertEqual(argv[:3], [str(Path('/bin/true').resolve()), 'run', str(lune_engine.DRIVER)])
            self.assertNotIn('DISCORD_TOKEN', child_env)
            self.assertNotIn('HOME', child_env)
            # PATH is the one inherited var: Termux's toolchain lives outside
            # /usr/bin, and a hardcoded prefix would break the engine there.
            self.assertEqual(child_env, {'PATH': '/data/data/com.termux/files/usr/bin'})

    def test_resource_limits_are_applied(self):
        """The preexec_fn sets the hard rlimits the engine relies on.

        The limits are verified inside a child process: applying them in this
        test process would poison every later test (hard limits cannot be
        raised again without privileges).
        """
        with tempfile.TemporaryDirectory() as tmp:
            sample = Path(tmp) / 'input.lua'
            sample.write_text('print("hi")')
            with patch.object(lune_engine.subprocess, 'run') as fake:
                fake.return_value = subprocess.CompletedProcess([], 0, stdout=b'{}', stderr=b'')
                lune_engine._run_logger(Path('/bin/true'), str(sample), 5)
                preexec = fake.call_args.kwargs.get('preexec_fn')
            self.assertTrue(callable(preexec))
            # The child imports the module itself and applies the same limits
            # (timeout=5 → cpu cap 5+2), then reports them: no cross-process
            # closure passing involved. On Android (Termux) the module skips
            # RLIMIT_AS and RLIMIT_NPROC — Bionic's allocator aborts under
            # the address-space cap and per-uid limits make NPROC moot — so
            # the child also reports which of the two variants it applied.
            child = ('import resource, sys; sys.path.insert(0, %r); '
                     'import lune_engine; '
                     'android = lune_engine._apply_limits(7).__wrapped_android__; '
                     'lune_engine._apply_limits(7)(); '
                     'print(resource.getrlimit(resource.RLIMIT_AS)[0], '
                     'resource.getrlimit(resource.RLIMIT_CPU)[0], '
                     'resource.getrlimit(resource.RLIMIT_FSIZE)[0], '
                     'resource.getrlimit(resource.RLIMIT_NPROC)[0], android)'
                     % str(ROOT / 'catlog'))
            proc = subprocess.run([sys.executable, '-c', child], capture_output=True,
                                  text=True, timeout=10)
            self.assertEqual(proc.returncode, 0, proc.stderr)
            as_, cpu, fsize, nproc, android = proc.stdout.split()
            android = android == 'True'
            if android:
                # Termux: only CPU and FSIZE are capped; AS/NPROC keep the
                # kernel defaults (a huge AS value here means "not set").
                self.assertGreater(int(as_), 1024 ** 3)
                self.assertEqual(int(cpu), 7)
                self.assertEqual(int(fsize), 20 * 1024 ** 2)
                self.assertGreater(int(nproc), 64)
            else:
                self.assertEqual(int(as_), 1024 ** 3)
                self.assertEqual(int(cpu), 7)
                self.assertEqual(int(fsize), 20 * 1024 ** 2)
                self.assertEqual(int(nproc), 64)

    def test_android_variant_skips_as_and_nproc_limits(self):
        """On Android the engine must NOT set RLIMIT_AS/RLIMIT_NPROC.

        Bionic reserves more address space than glibc, so the 1 GiB AS cap
        aborts the Lune binary at startup on Termux — the very failure mode
        this variant exists to avoid. The Android detection is patched in a
        child process (where the limits are applied) so this test stays
        meaningful on any host.
        """
        child = ('import resource, sys; sys.path.insert(0, %r); '
                 'import lune_engine; '
                 'lune_engine._IS_ANDROID = True; '
                 'limits = lune_engine._apply_limits(7); '
                 'assert limits.__wrapped_android__ is True; '
                 'limits(); '
                 'print(resource.getrlimit(resource.RLIMIT_CPU)[0], '
                 'resource.getrlimit(resource.RLIMIT_FSIZE)[0], '
                 'resource.getrlimit(resource.RLIMIT_AS)[0] in (-1, resource.RLIM_INFINITY), '
                 'resource.getrlimit(resource.RLIMIT_NPROC)[0] > 64)'
                 % str(ROOT / 'catlog'))
        proc = subprocess.run([sys.executable, '-c', child], capture_output=True,
                              text=True, timeout=10)
        self.assertEqual(proc.returncode, 0, proc.stderr)
        cpu, fsize, as_untouched, nproc_untouched = proc.stdout.split()
        self.assertEqual(int(cpu), 7)
        self.assertEqual(int(fsize), 20 * 1024 ** 2)
        self.assertTrue(as_untouched == 'True',
                        'RLIMIT_AS was capped on the Android variant')
        self.assertTrue(nproc_untouched == 'True',
                        'RLIMIT_NPROC was capped on the Android variant')

    def test_non_android_variant_sets_all_four_limits(self):
        """Off Android all four rlimits are applied — the pre-Termux behavior.

        Runs in a child process because hard limits cannot be raised again
        in the applying process.
        """
        child = ('import resource, sys; sys.path.insert(0, %r); '
                 'import lune_engine; '
                 'lune_engine._IS_ANDROID = False; '
                 'limits = lune_engine._apply_limits(7); '
                 'assert limits.__wrapped_android__ is False; '
                 'limits(); '
                 'print(resource.getrlimit(resource.RLIMIT_CPU)[0], '
                 'resource.getrlimit(resource.RLIMIT_FSIZE)[0], '
                 'resource.getrlimit(resource.RLIMIT_AS)[0], '
                 'resource.getrlimit(resource.RLIMIT_NPROC)[0])'
                 % str(ROOT / 'catlog'))
        proc = subprocess.run([sys.executable, '-c', child], capture_output=True,
                              text=True, timeout=10)
        self.assertEqual(proc.returncode, 0, proc.stderr)
        cpu, fsize, as_, nproc = proc.stdout.split()
        self.assertEqual(int(cpu), 7)
        self.assertEqual(int(fsize), 20 * 1024 ** 2)
        self.assertEqual(int(as_), 1024 ** 3)
        self.assertEqual(int(nproc), 64)

    def test_no_shell_in_command_line(self):
        """The sample path can contain shell metacharacters; nothing may interpret them.

        The engine is a stub that always fails, so the only thing under test
        is the argv: metacharacters must arrive as literal, unexpanded data
        in a single argument, with no shell binary in the command.
        """
        with tempfile.TemporaryDirectory(prefix='catlog-metachars') as tmp:
            sample = Path(tmp) / 'input; $(rm -rf ~).lua'
            sample.write_text('print("hi")')
            with patch.object(lune_engine.subprocess, 'run') as fake:
                fake.return_value = subprocess.CompletedProcess([], 0, stdout=b'{}', stderr=b'')
                lune_engine._run_logger(Path('/bin/true'), str(sample), 5)
                argv = fake.call_args.args[0]
            self.assertEqual(argv[0], str(Path('/bin/true').resolve()))
            self.assertIn(str(sample), argv)          # one literal argument, not expanded
            self.assertEqual(argv.count(str(sample)), 1)


class SetupPreflightTests(unittest.TestCase):
    def test_preflight_ok_on_this_host(self):
        if not (ROOT / '.lune/bin/lune').is_file() and not os.environ.get('LUNE_BIN'):
            self.skipTest('Lune is not installed on this host')
        self.assertEqual(lune_setup.problems(), [])

    def test_preflight_reports_missing_lune(self):
        with patch.dict(os.environ, {'LUNE_BIN': '/nonexistent/lune'}):
            issues = lune_setup.problems()
        self.assertTrue(issues)
        self.assertIn('Lune is not installed', issues[0])

    def test_preflight_reports_broken_engine(self):
        """An engine that cannot run is caught by the benign probe, with a clear message."""
        with tempfile.TemporaryDirectory() as tmp:
            broken = Path(tmp) / 'lune'
            broken.write_bytes(b'#!/bin/sh\nexit 7\n')
            broken.chmod(0o755)
            with patch.dict(os.environ, {'LUNE_BIN': str(broken)}):
                issues = lune_setup.problems()
        self.assertTrue(issues)
        self.assertIn('preflight failed', issues[0])


class FailureReasonTests(unittest.TestCase):
    def test_timeout_is_reported_sanitized(self):
        self.assertIn('timed out',
                      _failure_reason('[*] environment logger timed out before completing the trace'))

    def test_incomplete_trace_is_reported(self):
        self.assertIn('did not return',
                      _failure_reason('[*] environment logger did not return a complete trace'))

    def test_arbitrary_stderr_is_not_forwarded(self):
        self.assertEqual(_failure_reason('secret /tmp/home/path: Permission denied'), '')


class ConfigRangeTests(unittest.TestCase):
    def test_four_mib_default_is_valid(self):
        """Regression: the 4 MiB default must validate against its own range."""
        from bot.config import Config
        with patch.dict(os.environ, {'DISCORD_TOKEN': 't', 'MAX_INPUT_BYTES': '4194304'}):
            cfg = Config.from_env()
        self.assertEqual(cfg.max_input_bytes, 4194304)

    def test_byte_limit_ranges(self):
        from bot.config import Config
        cases = (('MAX_INPUT_BYTES', '1023', False), ('MAX_INPUT_BYTES', '1024', True),
                 ('MAX_INPUT_BYTES', '67108864', True), ('MAX_INPUT_BYTES', '67108865', False),
                 ('MAX_OUTPUT_BYTES', '4194304', True), ('MAX_OUTPUT_BYTES', '0', False))
        for name, value, ok in cases:
            with self.subTest(name=name, value=value):
                with patch.dict(os.environ, {'DISCORD_TOKEN': 't', name: value}):
                    if ok:
                        self.assertEqual(getattr(Config.from_env(), name.lower()), int(value))
                    else:
                        with self.assertRaises(SystemExit):
                            Config.from_env()
