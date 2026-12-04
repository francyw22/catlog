"""Host checks for the native Termux launcher; no Android emulation claimed."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
INSTALL = ROOT / 'scripts' / 'install_termux_native.sh'
LAUNCH = ROOT / 'scripts' / 'start_termux_bot.sh'


class NativeTermuxTests(unittest.TestCase):
    def test_shell_syntax(self):
        for path in (INSTALL, LAUNCH):
            subprocess.run(['sh', '-n', str(path)], check=True)

    def test_installer_demands_explicit_consent_before_downloading(self):
        result = subprocess.run(['sh', str(INSTALL)], capture_output=True, text=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('third-party', result.stdout)
        self.assertIn('--accept-third-party-lune', result.stdout)

    def test_launcher_uses_native_lune_not_inherited_mobile_path(self):
        with tempfile.TemporaryDirectory() as tmp:
            prefix = Path(tmp)
            (prefix / 'bin').mkdir()
            fake_lune = prefix/'bin'/'catlog-lune'
            fake_lune.write_text('#!/bin/sh\nexit 0\n')
            fake_lune.chmod(0o755)
            fake_python = prefix/'bin'/'python'
            fake_python.write_text('#!/bin/sh\nprintf "LUNE=%s\\nJIT=%s\\nARGS=%s %s\\n" "$LUNE_BIN" "$LUNE_LUAU_JIT" "$1" "$2"\n')
            fake_python.chmod(0o755)
            env = os.environ.copy()
            env.update({'PREFIX': str(prefix), 'PATH': str(prefix/'bin') + ':' + env['PATH'],
                        'LUNE_BIN': '/opt/crock-bin/lune'})
            result = subprocess.run(['sh', str(LAUNCH)], env=env, capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn('LUNE=' + str(fake_lune), result.stdout)
            self.assertIn('JIT=0', result.stdout)
            self.assertIn('ARGS=bot.py bot', result.stdout)
            self.assertNotIn('/opt/crock-bin', result.stdout)

    def test_compatible_host_build_runs_sandbox_probe(self):
        lune = os.environ.get('CATLOG_TEST_LUNE')
        if not lune:
            self.skipTest('set CATLOG_TEST_LUNE to a compatible host build for this test')
        with tempfile.TemporaryDirectory() as tmp:
            inp, out = Path(tmp)/'probe.lua', Path(tmp)/'out.lua'
            inp.write_text('local d=DateTime.fromUnixTimestampMillis(-1)\n'
                           'assert(d:ToIsoDate()=="1969-12-31T23:59:59.999Z")\n')
            env = os.environ.copy()
            env['LUNE_LUAU_JIT'] = '0'
            result = subprocess.run([lune, 'run', str(ROOT/'main.luau'), str(inp), str(out)],
                                    cwd=ROOT, env=env, capture_output=True, text=True, timeout=30)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertNotIn('COROUTINE ERROR', result.stdout)
            self.assertTrue(out.is_file(), result.stdout + result.stderr)
            self.assertIn(b'assert(true)', out.read_bytes())
            self.assertNotEqual(inp.read_bytes(), out.read_bytes())


if __name__ == '__main__': unittest.main()
