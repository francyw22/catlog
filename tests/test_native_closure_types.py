"""Native C and user-Luau closures must not be mixed up by debug helpers."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]

class NativeClosureTypesTests(unittest.TestCase):
    def test_iscclosure_and_islclosure_on_real_c_and_luau_functions(self):
        lune = Path(os.environ.get('CATLOG_TEST_LUNE', ROOT/'lune'))
        if not lune.is_file() or not os.access(lune, os.X_OK):
            self.skipTest('Lune unavailable')
        source = '''local function userfn() return 17 end
assert(debug.info(string.len, "s") == "[C]")
assert(iscclosure(string.len) == true)
assert(islclosure(string.len) == false)
assert(iscclosure(userfn) == false)
assert(islclosure(userfn) == true)
local fn = newlclosure(userfn)
assert(iscclosure(fn) == false)
assert(islclosure(fn) == true)
print("CLOSURE_CLASSIFICATION_OK")'''
        with tempfile.TemporaryDirectory() as tmp:
            inp, out = Path(tmp)/'input.luau', Path(tmp)/'out.lua'
            inp.write_text(source)
            run = subprocess.run([str(lune),'run','main.luau',str(inp),str(out)], cwd=ROOT,
                                 env={**os.environ,'CATLOG_HTTP':'off'}, capture_output=True, text=True, timeout=30)
        log = run.stdout+run.stderr
        self.assertEqual(run.returncode, 0, log)
        self.assertNotIn('COROUTINE ERROR:', log)
        self.assertIn('CLOSURE_CLASSIFICATION_OK', log)
