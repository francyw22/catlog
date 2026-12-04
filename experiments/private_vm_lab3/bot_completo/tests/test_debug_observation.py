"""Tests for non-invasive debug argument tracing and builtin origins."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
LUNE = Path(os.environ.get("CATLOG_TEST_LUNE", ROOT / "lune"))

class DebugObservationTests(unittest.TestCase):
    def run_script(self, text):
        with tempfile.TemporaryDirectory() as td:
            src, out = Path(td)/"input.luau", Path(td)/"result.lua"
            src.write_text(text)
            p = subprocess.run([str(LUNE), "run", str(ROOT/"main.luau"), str(src), str(out)],
                cwd=ROOT, env={**os.environ, "CATLOG_HTTP":"off"}, capture_output=True, text=True, timeout=30)
            log = p.stdout + p.stderr
            self.assertEqual(p.returncode, 0, log)
            self.assertNotIn("COROUTINE ERROR", log, log)
            return log, out.read_text()

    def test_debug_info_does_not_invoke_inspected_functions(self):
        log, trace = self.run_script('''local calls=0
local function f() calls += 1; print("MUST_NOT_RUN") end
assert(type(debug.info(f,"s")) == "string")
assert(calls == 0)
assert(not pcall(debug.info, f, "invalid"))
assert(calls == 0)
print("NO_INVOCATION_OK")''')
        self.assertIn('NO_INVOCATION_OK', log)
        self.assertNotIn('MUST_NOT_RUN', log)
        self.assertNotIn('MUST_NOT_RUN', trace)
        self.assertIn('FUNCTION BODY NOT OBSERVED:', log)

    def test_known_wrapped_standard_functions_have_c_origin(self):
        log, trace = self.run_script('''for _,f in ipairs({table.concat, table.insert, table.remove, table.find,
   table.clone, string.char, string.format, string.lower, string.upper}) do
   assert(debug.info(f,"s") == "[C]")
end
assert(table.concat({"a", "b"}, "-") == "a-b")
print("NATIVE_SOURCE_OK")''')
        self.assertIn('NATIVE_SOURCE_OK', log)
        self.assertNotIn('FUNCTION BODY NOT OBSERVED', log)
        self.assertIn('debug.info(table.concat, "s")', trace)

    def test_builtin_metadata_and_user_source_names(self):
        log, _ = self.run_script('''for _,entry in ipairs({{"concat",table.concat},{"insert",table.insert},
 {"char",string.char},{"format",string.format},{"lower",string.lower},
 {"type",type},{"pcall",pcall},{"info",debug.info}}) do
 local source,nargs,vararg,name,line=debug.info(entry[2],"sanl")
 assert(source=="[C]" and nargs==0 and vararg==true and name==entry[1] and line==-1,
   entry[1]..":"..tostring(name)..":"..tostring(nargs))
end
for _,name in ipairs({"catlog-user", "lune-user"}) do
 local f=assert(loadstring("return function() end",name))()
 assert(debug.info(f,"s")=="[string \\\""..name.."\\\"]")
end
print("METADATA_OK")''')
        self.assertIn('METADATA_OK', log)

    def test_getinfo_function_source_agrees_with_info(self):
        log, _ = self.run_script('''local function original(a,b) return a+b end
local u=debug.getinfo(original,"S")
assert(u.what=="Lua" and u.source==debug.info(original,"s") and u.source~="[C]")
assert(u.numparams==2 and u.is_vararg==0)
local c=debug.getinfo(table.concat,"S")
assert(c.what=="C" and c.source=="[C]" and c.name=="concat")
assert(c.numparams==0 and c.is_vararg==1)
print("GETINFO_SOURCE_OK")''')
        self.assertIn('GETINFO_SOURCE_OK', log)
