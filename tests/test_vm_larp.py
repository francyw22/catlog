"""Custom register VM with anti-environment checks (the "larp" sample).

The sample only runs its payload, print("larp"), when the engine cannot be
told apart from Roblox: unknown Instance members must raise the Roblox error,
and every native function must be reported as a C closure by debug.info,
islclosure and iscclosure. A failed check prints "larp > skid" forever.
"""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import router

ROOT = Path(__file__).resolve().parents[1]
LUNE = Path(os.environ.get('CATLOG_TEST_LUNE', ROOT/'lune'))
FIXTURE = ROOT/'tests/fixtures/vm-larp-anti-env.luau'

SEMANTICS = r'''local function case(label, ...)
 local parts = {}
 for i = 1, select("#", ...) do parts[i] = tostring((select(i, ...))) end
 print("CASE|" .. label .. "|" .. table.concat(parts, "|"))
end
local part = Instance.new("Part")
case("read-unknown", pcall(function() return part.NotARealMember end))
case("write-unknown", pcall(function() part.NotARealMember = 1 end))
case("read-known", pcall(function() return part.Transparency end))
case("read-anchored", pcall(function() return part.Anchored end))
for _, f in ipairs({debug.info, rawequal, string.char, string.byte, string.sub,
                    table.concat, print, warn, loadstring, islclosure, math.floor, task.spawn}) do
 case("native", debug.info(f, "s"), debug.info(f, "l"), tostring(islclosure(f)),
      tostring(iscclosure(f)), tostring(f))
end
local function user() end
case("user", debug.info(user, "s") == "[C]", tostring(islclosure(user)), tostring(iscclosure(user)))
case("random", math.random(1, 2^30) ~= math.random(1, 2^30))
'''


class VmLarpTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        if not LUNE.is_file() or not os.access(LUNE, os.X_OK):
            raise unittest.SkipTest('Lune executable unavailable')

    def run_engine(self, source, trace):
        p = subprocess.run([str(LUNE), 'run', str(ROOT/'main.luau'), str(source), str(trace)],
                           cwd=ROOT, env={**os.environ, 'CATLOG_HTTP': 'off', 'LUNE_LUAU_JIT': '0'},
                           capture_output=True, text=True, timeout=90)
        return p.returncode, p.stdout + p.stderr

    def test_vm_reaches_payload_and_trace_is_complete(self):
        with tempfile.TemporaryDirectory() as tmp:
            trace = Path(tmp)/'trace.lua'
            code, log = self.run_engine(FIXTURE, trace)
            self.assertEqual(code, 0, log)
            self.assertIn('larp', log.splitlines())
            self.assertNotIn('larp > skid', log)
            self.assertNotIn('COROUTINE ERROR', log)
            # Natives are serialized by name, so no body counts as unobserved.
            self.assertNotIn('FUNCTION BODY NOT OBSERVED', log)
            data = trace.read_text()
            self.assertTrue(data.rstrip().endswith('print("larp")'), data[-300:])
            self.assertNotIn('larp > skid', data)
            self.assertNotIn('body not observed', data)
            for observed in ('char = string.char', 'info = debug.info', 'sub = string.sub',
                             'debug.info(string.byte, "snl")', 'islclosure(debug.info) -- false (native)',
                             'islclosure(table.concat) -- false (native)'):
                self.assertIn(observed, data)
            # The trace itself is valid sandbox code and reaches the payload.
            code, log = self.run_engine(trace, Path(tmp)/'replay.lua')
            self.assertEqual(code, 0, log)
            self.assertIn('larp', log.splitlines())
            self.assertNotIn('COROUTINE ERROR', log)

    def test_router_reports_the_job_as_complete(self):
        with tempfile.TemporaryDirectory() as tmp:
            out = Path(tmp)/'out.lua'
            with patch.dict(os.environ, {'CATLOG_HTTP': 'off', 'LUNE_LUAU_JIT': '0'}):
                ok, reason, _, engine = router.run(FIXTURE, out, engine='envlog', timeout=60)
            self.assertTrue(ok, reason)
            self.assertIn('print("larp")', out.read_text())

    def test_unknown_member_error_and_native_closure_reports(self):
        with tempfile.TemporaryDirectory() as tmp:
            source, trace = Path(tmp)/'input.luau', Path(tmp)/'trace.lua'
            source.write_text(SEMANTICS)
            code, log = self.run_engine(source, trace)
            self.assertEqual(code, 0, log)
            self.assertNotIn('COROUTINE ERROR', log)
            cases = [line for line in log.splitlines() if line.startswith('CASE|')]
            self.assertEqual(cases[:4], [
                'CASE|read-unknown|false|NotARealMember is not a valid member of Part "Part"',
                'CASE|write-unknown|false|NotARealMember is not a valid member of Part "Part"',
                'CASE|read-known|true|0',
                'CASE|read-anchored|true|false',
            ])
            natives = [c for c in cases if c.startswith('CASE|native|')]
            self.assertEqual(len(natives), 12)
            for c in natives:
                self.assertEqual(c, 'CASE|native|[C]|-1|false|true|function: builtin')
            self.assertEqual(cases[-2], 'CASE|user|false|true|false')
            self.assertEqual(cases[-1], 'CASE|random|true')
            # The trace observes the same values when it runs again.
            code, replay_log = self.run_engine(trace, Path(tmp)/'replay.lua')
            self.assertEqual(code, 0, replay_log)
            self.assertEqual([line for line in replay_log.splitlines() if line.startswith('CASE|')],
                             cases)


if __name__ == '__main__':
    unittest.main()
