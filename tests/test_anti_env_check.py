"""Compare debug argument validation and frame identity with native Luau."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
LUNE = Path(os.environ.get('CATLOG_TEST_LUNE', ROOT/'lune'))

DIFFERENTIAL = r'''local function probe(label, fn, ...)
 local a, b = pcall(fn, ...)
 if not a then
  print("CASE|" .. label .. "|" .. tostring(a) .. "|" .. tostring(b))
 else
  print("CASE|" .. label .. "|" .. tostring(a) .. "|" .. type(b))
 end
end
probe("tb-nil", debug.traceback, nil)
probe("tb-str", debug.traceback, "m")
probe("tb-number", debug.traceback, 12)
probe("tb-bool", debug.traceback, false)
probe("tb-bad-level", debug.traceback, "m", "bad")
probe("tb-string-level", debug.traceback, "m", "2")
probe("tb-negative", debug.traceback, "m", -1)
probe("tb-nan", debug.traceback, "m", 0/0)
probe("tb-float", debug.traceback, "m", 1.5)
local thread=coroutine.create(function() coroutine.yield() end)
coroutine.resume(thread)
probe("tb-thread", debug.traceback, thread, "hello", 0)
probe("tb-thread-bad", debug.traceback, thread, "hello", "bad")
probe("info-nil", debug.info, nil, "s")
probe("info-missing", debug.info)
probe("info-thread-negative", debug.info, thread, -1, "s")
probe("setfenv-negative", setfenv, -1, {})
probe("setfenv-nan", setfenv, 0/0, {})
local ap,ax,ah,ag
pcall(function() ap=debug.info(2,"f") end)
xpcall(function() ax=debug.info(2,"f");error("e") end,function() ah=debug.info(2,"f") end)
string.gsub("a", "a", function() ag=debug.info(2,"f");return "b" end)
print("CASE|identities|"..tostring(ap==pcall).."|"..tostring(ax==xpcall).."|"..tostring(ah==error).."|"..tostring(ag==string.gsub))
'''


class AntiEnvCheckTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        if not LUNE.is_file() or not os.access(LUNE, os.X_OK):
            raise unittest.SkipTest('Lune executable unavailable')

    def run_lune(self, *args):
        p = subprocess.run([str(LUNE), 'run', *map(str,args)], cwd=ROOT,
                           env={**os.environ, 'CATLOG_HTTP':'off'},
                           capture_output=True, text=True, timeout=30)
        log = p.stdout+p.stderr
        self.assertEqual(p.returncode, 0, log)
        self.assertNotIn('COROUTINE ERROR', log)
        return log

    def test_exact_check_and_emitted_trace_both_print_ud(self):
        with tempfile.TemporaryDirectory() as tmp:
            trace = Path(tmp)/'trace.luau'
            log = self.run_lune(ROOT/'main.luau', ROOT/'tests/fixtures/anti-env-user-check.luau', trace)
            self.assertIn('\nud\n', '\n'+log)
            data = trace.read_text()
            self.assertIn('print("ud")', data)
            self.assertIn('pcall(debug.traceback, "m", "bad")', data)
            self.assertIn('pcall(debug.info, nil, "s")', data)
            # Generated trace should not die on the intentionally-invalid calls.
            self.assertIn('ud', self.run_lune(trace).splitlines())

    def test_protected_missing_arguments_produces_valid_replay(self):
        with tempfile.TemporaryDirectory() as tmp:
            source, trace = Path(tmp)/'input.luau', Path(tmp)/'trace.luau'
            source.write_text('pcall(debug.info)\nprint("after")\n')
            self.run_lune(ROOT/'main.luau', source, trace)
            self.assertIn('pcall(debug.info)', trace.read_text())
            self.assertIn('after', self.run_lune(trace).splitlines())

    def test_differential_error_validation_and_function_identity(self):
        with tempfile.TemporaryDirectory() as tmp:
            source, output = Path(tmp)/'diff.luau', Path(tmp)/'trace.luau'
            source.write_text(DIFFERENTIAL)
            native = self.run_lune(source)
            sandbox = self.run_lune(ROOT/'main.luau', source, output)
            observed = lambda text: [line for line in text.splitlines() if line.startswith('CASE|')]
            self.assertEqual(len(observed(native)), 17)
            self.assertEqual(observed(sandbox), observed(native))
