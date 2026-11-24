"""Regression tests executed through the actual CatLog/Lune sandbox.

These are compatibility checks, not proof that a mock is Roblox or secure.
"""
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
LUNE = ROOT / "lune"


class EnvironmentCompatibilityTests(unittest.TestCase):
    def run_script(self, script: str) -> None:
        if not LUNE.is_file():
            self.skipTest("bundled Lune runtime is unavailable")
        with tempfile.TemporaryDirectory() as tmp:
            source = Path(tmp) / "input.luau"
            output = Path(tmp) / "output.luau"
            source.write_text(script, encoding="utf-8")
            run = subprocess.run(
                [str(LUNE), "run", str(ROOT / "main.luau"), str(source), str(output)],
                cwd=ROOT, capture_output=True, text=True, timeout=30,
            )
            log = run.stdout + run.stderr
            self.assertEqual(run.returncode, 0, log)
            # The engine can catch a coroutine failure yet still exit 0.
            self.assertNotIn("COROUTINE ERROR", log, log)
            self.assertNotIn("run status: script compilation failed", log, log)
            self.assertTrue(output.is_file(), log)

    def test_getfenv_levels_identity_and_isolation(self):
        self.run_script('''
local env = getfenv()
assert(type(env) == "table")
assert(env == getfenv(0) and env == getfenv(1))
local ok, fromPcall = pcall(getfenv, 1)
assert(ok and fromPcall == env)
local function nested()
    assert(getfenv(1) == env and getfenv(2) == env)
end
nested()
assert(getfenv(function() end) == env)
assert(getfenv(print) == env)
assert(not pcall(getfenv, 9999))
assert(not pcall(getfenv, -1))
assert(not pcall(getfenv, 0 / 0))
assert(not pcall(getfenv, {}))
assert(env.lune == nil and env["@lune/fs"] == nil)
''')

    def test_setfenv_function_round_trip(self):
        self.run_script('''
local function f() return test_value end
local custom = { test_value = 42 }
setfenv(f, custom)
assert(getfenv(f) == custom)
assert(f() == 42)
''')

    def test_user_reported_probe(self):
        # debug.getinfo is an executor extension, not the Roblox debug.info API.
        # CatLog models this extension; its reported C category is synthetic.
        self.run_script('''
local function isHooked()
    local ok, info = pcall(debug.getinfo, getfenv, "S")
    if ok and info and info.what ~= "C" then return true end
    local ok2, res = pcall(getfenv, 9999)
    if ok2 and type(res) == "table" then return true end
    return false
end
assert(not isHooked(), "probe reported dtc")
''')


if __name__ == "__main__":
    unittest.main()
