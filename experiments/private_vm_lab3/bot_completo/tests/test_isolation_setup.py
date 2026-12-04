import asyncio
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'catlog'))
sys.path.insert(0, str(ROOT))
import lune_setup
from bot import runner
from bot.runner import _failure_reason


class _FakeProc:
    """A failed-process stand-in: no result written, non-zero exit."""

    def __init__(self):
        self.returncode = 1
        self.pid = -1

    async def communicate(self):
        return b'', b''

    async def wait(self):
        return 1


class EngineSandboxTests(unittest.TestCase):
    """The direct-spawn engine: no shell, clean environment, hard limits."""

    def _spy_job(self):
        """Run one job with a spying create_subprocess_exec; return the call.

        The job directory is deleted before ``run_job`` returns, so everything
        this test wants to assert about it is captured inside the spy, while
        the directory still exists.
        """
        captured = {}

        async def spy_exec(*cmd, **kwargs):
            captured['cmd'] = list(cmd)
            captured['cwd'] = kwargs.get('cwd')
            captured['env'] = dict(kwargs.get('env') or {})
            captured['preexec'] = kwargs.get('preexec_fn')
            cwd = Path(captured['cwd'])
            captured['staged'] = (
                (cwd / 'core' / 'io' / 'apidump.json').is_symlink(),
                (cwd / 'core' / 'misc').is_dir(),
                cwd.name.startswith('catlog_job_'),
            )
            return _FakeProc()

        with patch('asyncio.create_subprocess_exec', spy_exec):
            asyncio.run(runner.run_job(b'print("hi")', timeout=5, name='sample.lua'))
        return captured

    def test_sample_runs_without_shell_and_without_secrets(self):
        """Direct exec: exact argv, no DISCORD_TOKEN, allowlisted env, private cwd."""
        with patch.dict(os.environ, {'DISCORD_TOKEN': 'should-not-leak'}):
            captured = self._spy_job()
        cmd = captured['cmd']
        # argv shape: <lune> run <engine> <input> <output>. The input name is
        # one the runner chose, and the output sits inside the job directory.
        self.assertEqual(cmd[0], str(runner._lune_bin().resolve()))
        self.assertEqual(cmd[1], 'run')
        self.assertEqual(cmd[2], str(runner.ENGINE.resolve()))
        self.assertEqual(cmd[3], 'input.lua')
        self.assertTrue(cmd[4].endswith('result.lua'))
        env = captured['env']
        self.assertNotIn('DISCORD_TOKEN', env)
        self.assertEqual(set(env), {'PATH', 'LUNE_LUAU_JIT', 'CATMIO_ENGINE_TIMEOUT', 'CATLOG_HTTP'} | ({'LD_LIBRARY_PATH'} if os.environ.get('LD_LIBRARY_PATH') else set()))
        self.assertEqual(env['LUNE_LUAU_JIT'], '0')
        # cwd is the throwaway job directory, and the engine's tree was staged
        # into it (symlinked API dump, diagnostics dir) before the spawn.
        apidump_symlink, misc_dir, job_name = captured['staged']
        self.assertTrue(job_name)
        self.assertTrue(apidump_symlink)
        self.assertTrue(misc_dir)
        self.assertTrue(callable(captured['preexec']))

    def test_child_environment_is_built_not_inherited(self):
        """run_job builds the child env from scratch; inherited vars are dropped."""
        with patch.dict(os.environ, {'DISCORD_TOKEN': 'x', 'HOME': '/home/someone',
                                     'PATH': '/data/data/com.termux/files/usr/bin'}):
            captured = self._spy_job()
        self.assertEqual(captured['env'],
                         {'PATH': '/data/data/com.termux/files/usr/bin',
                          'LUNE_LUAU_JIT': '0', 'CATMIO_ENGINE_TIMEOUT': '2', 'CATLOG_HTTP': 'off', **({'LD_LIBRARY_PATH': os.environ['LD_LIBRARY_PATH']} if os.environ.get('LD_LIBRARY_PATH') else {})})
        self.assertNotIn('DISCORD_TOKEN', captured['env'])
        self.assertNotIn('HOME', captured['env'])

    def test_inherited_lune_jit_setting_is_not_leaked(self):
        """A stray LUNE_LUAU_JIT in the bot's own environment never reaches
        the child: the engine always runs with the JIT decision we made
        (off — the native codegen traps on some aarch64 hosts), not one
        inherited from wherever the bot was started."""
        with patch.dict(os.environ, {'LUNE_LUAU_JIT': '1'}):
            captured = self._spy_job()
        self.assertEqual(captured['env']['LUNE_LUAU_JIT'], '0')

    def test_attachment_name_never_becomes_a_path(self):
        """`"; rm -rf ~"` as an upload name stays `input.lua` on disk and in argv."""
        captured = self._spy_job_with_name('"; rm -rf ~.lua')
        self.assertEqual(captured['cmd'][3], 'input.lua')

    def _spy_job_with_name(self, name):
        captured = {}

        async def spy_exec(*cmd, **kwargs):
            captured['cmd'] = list(cmd)
            return _FakeProc()

        with patch('asyncio.create_subprocess_exec', spy_exec):
            asyncio.run(runner.run_job(b'print("hi")', timeout=5, name=name))
        return captured

    def test_resource_limits_are_applied(self):
        """The preexec_fn sets the hard rlimits the engine relies on.

        The limits are verified inside a child process: applying them in this
        test process would poison every later test (hard limits cannot be
        raised again without privileges).
        """
        with tempfile.TemporaryDirectory() as tmp:
            sample = Path(tmp) / 'input.lua'
            sample.write_text('print("hi")')
            with patch('asyncio.create_subprocess_exec') as fake:
                fake.return_value = _FakeProc()
                asyncio.run(runner.run_job(b'input', timeout=5, name='sample.lua'))
                preexec = fake.call_args.kwargs.get('preexec_fn')
            self.assertTrue(callable(preexec))
            # The child imports the module itself and applies the same limits
            # (timeout=5 → cpu cap 5+2), then reports them: no cross-process
            # closure passing involved. On Android (Termux) the module skips
            # RLIMIT_AS and RLIMIT_NPROC — Bionic's allocator aborts under
            # the address-space cap and per-uid limits make NPROC moot — so
            # the child also reports which of the two variants it applied.
            child = ('import resource, sys; sys.path.insert(0, %r); '
                     'import importlib.util; '
                     'spec = importlib.util.spec_from_file_location("bot.runner", %r); '
                     'm = importlib.util.module_from_spec(spec); '
                     'sys.modules["bot.runner"] = m; '
                     'spec.loader.exec_module(m); '
                     'apply = m._apply_limits(7); '
                     'android = apply.__wrapped_android__; apply(); '
                     'print(resource.getrlimit(resource.RLIMIT_AS)[0], '
                     'resource.getrlimit(resource.RLIMIT_CPU)[0], '
                     'resource.getrlimit(resource.RLIMIT_FSIZE)[0], '
                     'resource.getrlimit(resource.RLIMIT_NPROC)[0], android)'
                     % (str(ROOT), str(ROOT / 'bot' / 'runner.py')))
            proc = subprocess.run([sys.executable, '-c', child], capture_output=True,
                                  text=True, timeout=30)
            self.assertEqual(proc.returncode, 0, proc.stderr)
            as_, cpu, fsize, nproc, android = proc.stdout.split()
            android = android == 'True'
            if android:
                # Termux: only CPU and FSIZE are capped; AS/NPROC keep the
                # inherited (soft) limits.
                self.assertEqual(int(cpu), 7)
                self.assertEqual(int(fsize), 20 * 1024 ** 2)
            else:
                self.assertEqual(int(as_), 4 * 1024 ** 3)
                self.assertEqual(int(cpu), 7)
                self.assertEqual(int(fsize), 20 * 1024 ** 2)
                self.assertEqual(int(nproc), 64)


class PreflightTests(unittest.TestCase):
    def test_missing_lune_is_reported(self):
        with patch.dict(os.environ, {'LUNE_BIN': '/nonexistent/lune'}):
            issues = lune_setup.problems()
        self.assertTrue(issues)
        self.assertIn('not installed', issues[0])

    def test_missing_engine_is_reported(self):
        with tempfile.TemporaryDirectory() as tmp:
            fake = Path(tmp) / 'lune'
            fake.write_text('#!/bin/sh\nexit 0\n')
            fake.chmod(0o755)
            with patch.dict(os.environ, {'LUNE_BIN': str(fake)}), \
                 patch.object(lune_setup, 'ENGINE', Path('/nonexistent/main.luau')):
                issues = lune_setup.problems()
            self.assertTrue(any('engine' in i for i in issues))

    def test_failure_reason_knows_legacy_and_aspect_formats(self):
        self.assertEqual(
            _failure_reason('', '[*] run status: script error: /tmp/private:1: attempt to compare nil < number\n'),
            'script error: attempt to compare nil < number')
        self.assertEqual(
            _failure_reason('', '[*] timed out after 30s\n'),
            'the engine stopped tracing after its time budget')

    def _fake_lune(self, tmp, blob):
        fake = Path(tmp) / 'lune'
        fake.write_bytes(blob)
        fake.chmod(0o755)
        return fake

    def test_missing_loader_is_reported_as_glibc_mismatch(self):
        # The exact shape of the official Lune linux-aarch64 release on
        # Termux: an ELF naming a glibc loader that Bionic does not have.
        # exec() would die with ENOENT/ENOEXEC; the preflight must say why
        # instead of the generic runtime-libraries sentence. The ELF claims
        # the host's own machine (0x3E = x86_64 here) so the arch check
        # passes and only the loader is wrong — isolating the diagnosis.
        head = (b'\x7fELF' + bytes([2, 1, 1, 0]) + b'\x00' * 8
                + b'\x02\x00' + b'\x3E\x00')
        interp = b'/lib/ld-linux-aarch64.so.1'
        elf = head.ljust(0x40, b'\x00') + interp
        with tempfile.TemporaryDirectory() as tmp:
            fake = self._fake_lune(tmp, elf)
            with patch.dict(os.environ, {'LUNE_BIN': str(fake)}):
                issues = lune_setup.problems()
        self.assertTrue(issues)
        self.assertIn('glibc', issues[0])
        self.assertIn('install_mobile.sh', issues[0])

    def test_missing_loader_exec_failure_is_specific(self):
        # A loader path the parser cannot spot up front (exec OSError errno
        # 2/8 without a detected PT_INTERP) still gets the loader/libc
        # message, not the generic one.
        head = (b'\x7fELF' + bytes([2, 1, 1, 0]) + b'\x00' * 8
                + b'\x02\x00' + b'\x3E\x00')
        elf = head.ljust(0x40, b'\x00') + b'/nonexistent/ld.so'
        with tempfile.TemporaryDirectory() as tmp:
            fake = self._fake_lune(tmp, elf)
            with patch.dict(os.environ, {'LUNE_BIN': str(fake)}):
                issues = lune_setup.problems()
        self.assertTrue(issues)
        self.assertTrue(any('could not be started' in i for i in issues))

    def test_crashing_lune_reported_with_its_own_reason(self):
        # The binary runs but exits nonzero with a message on stderr: the
        # preflight surfaces that first line instead of a generic sentence.
        with tempfile.TemporaryDirectory() as tmp:
            fake = self._fake_lune(tmp, b'#!/bin/sh\necho "librustls.so: cannot open" >&2\nexit 1\n')
            with patch.dict(os.environ, {'LUNE_BIN': str(fake)}):
                issues = lune_setup.problems()
        self.assertTrue(issues)
        self.assertIn('librustls.so: cannot open', issues[0])

    def test_signal_death_without_stderr_is_a_native_trap(self):
        # Exit by signal with NO stderr is not a Rust panic (those always
        # print) — it is native code hitting brk/ud2, and after --version
        # ran fine the "not built for this host" diagnosis is simply wrong.
        # The preflight must name the signal and point at the bisector.
        # The fake emulates the exact signature: rc=-5, stderr empty. A
        # shell cannot raise a signal on its own PID directly (traps), so
        # it execs into a subshell whose default disposition applies.
        with tempfile.TemporaryDirectory() as tmp:
            fake = self._fake_lune(
                tmp, b'#!/bin/sh\nexec sh -c \'kill -5 $$\'\n')
            with patch.dict(os.environ, {'LUNE_BIN': str(fake)}):
                issues = lune_setup.problems()
        self.assertTrue(issues)
        self.assertIn('signal 5', issues[0])
        self.assertIn('diagnose_lune.sh', issues[0])
        self.assertNotIn('not built for this host', issues[0])

    def test_signal_death_with_stderr_shows_the_panic(self):
        # A signal death WITH stderr is a Rust panic mid-abort: its own
        # text wins over the native-trap sentence.
        with tempfile.TemporaryDirectory() as tmp:
            fake = self._fake_lune(
                tmp, b'#!/bin/sh\necho "thread panicked at \'index out of bounds\'" >&2\nexec sh -c \'kill -5 $$\'\n')
            with patch.dict(os.environ, {'LUNE_BIN': str(fake)}):
                issues = lune_setup.problems()
        self.assertTrue(issues)
        self.assertIn('thread panicked', issues[0])
        self.assertNotIn('signal 5', issues[0])

    def test_timeout_is_reported_as_hung(self):
        with tempfile.TemporaryDirectory() as tmp:
            fake = self._fake_lune(tmp, b'#!/bin/sh\nsleep 300\n')
            with patch.dict(os.environ, {'LUNE_BIN': str(fake)}), \
                 patch.object(lune_setup.subprocess, 'run',
                              side_effect=subprocess.TimeoutExpired(cmd='lune', timeout=60)):
                issues = lune_setup.problems()
        self.assertTrue(issues)
        self.assertIn('hung', issues[0])


if __name__ == '__main__':
    unittest.main()
