"""Only the redundant observed guard is omitted, not source text or checks."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

from catlog.output import BANNER, prepare_output

ROOT = Path(__file__).resolve().parents[1]


class EnvGuardTraceTests(unittest.TestCase):
    def test_assert_evaluation_and_other_assertions_are_preserved(self):
        lune = Path(os.environ.get('CATLOG_TEST_LUNE', ROOT/'lune'))
        if not lune.is_file() or not os.access(lune, os.X_OK):
            self.skipTest('Lune unavailable')
        source = '''local counter = 0
local function check() counter += 1; print("CHECK_SIDE_EFFECT"); return true end
local passed, message = assert(check(), "env")
assert(passed == true and message == "env", "assert returns changed")
assert(counter == 1, "check executed incorrectly")
assert(true, "fail")
local ok = pcall(assert, false, "env")
assert(not ok, "failed assert did not throw")
print('assert(true, "env")')
print("ENV_GUARD_DONE")
'''
        with tempfile.TemporaryDirectory() as tmp:
            inp, out = Path(tmp)/'sample.luau', Path(tmp)/'out.lua'
            inp.write_text(source)
            p = subprocess.run([str(lune), 'run', 'main.luau', str(inp), str(out)], cwd=ROOT,
                               env={**os.environ, 'CATLOG_HTTP':'off'}, capture_output=True, text=True, timeout=30)
            self.assertEqual(p.returncode, 0, p.stdout+p.stderr)
            self.assertNotIn('COROUTINE ERROR', p.stdout+p.stderr)
            self.assertIn('ENV_GUARD_DONE', p.stdout)
            trace = out.read_text()
        self.assertNotIn('assert(true, "env")\n', trace)
        self.assertIn('assert(true, "fail")', trace)
        self.assertIn('assert(false, "env")', trace)
        self.assertIn('CHECK_SIDE_EFFECT', trace)
        self.assertIn('print("assert(true, \\"env\\")")', trace)

    def test_static_source_is_not_filtered(self):
        raw = b'assert(true, "env")\nprint("env")\n'
        output = prepare_output(raw, 'Static loader recovered; incomplete')
        self.assertEqual(output, BANNER.encode()+b'\n'+raw)
