import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from bot.code import extract_code
from bot.config import Config
from bot.main import _result_embed
from bot.runner import JobResult, _failure_reason, _read_recovered, engine_problem, run_job


class DiagnosticsTests(unittest.TestCase):
    def test_inline_fence_preserves_first_lua_keyword(self):
        self.assertEqual(extract_code('.l ```local a = 1; print(a)```'), 'local a = 1; print(a)')
        self.assertEqual(extract_code('.l ```lua print(1)```'), 'print(1)')

    def test_comparison_reason_and_host_redaction(self):
        reason = _failure_reason('[*] run status: script error: /tmp/private:1: attempt to compare nil < number\n')
        self.assertEqual(reason, 'script error: attempt to compare nil < number')
        self.assertNotIn('/tmp', reason)
        self.assertNotIn('secret', _failure_reason('[*] run status: script error: secret-token-123\n'))

    def test_argument_type_error(self):
        reason = _failure_reason("[*] run status: script error: Script:1: invalid argument #2 to 'format' (string expected, got userdata)\n")
        self.assertIn("invalid argument #2 to 'format' (string expected, got userdata)", reason)

    def test_failure_embed_reason_is_in_code_fence(self):
        with patch.dict(os.environ, {'DISCORD_TOKEN': 'test'}):
            cfg = Config.from_env()
        result = JobResult(False, 'script error: attempt to compare nil < number', None, '', [], 1)
        embed = _result_embed(result, 'input.lua', cfg)
        self.assertTrue(embed.description.startswith('```\n-- CatLog could not finish:'))
        self.assertIn('attempt to compare nil < number', embed.description)

    def test_recovered_directory_and_size_limit(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp) / 'result.recovered'
            folder.mkdir()
            (folder / '01_source.lua').write_bytes(b'print(1)')
            (folder / '01_text.bin').write_bytes(b'0123456789')
            self.assertEqual(_read_recovered(Path(tmp), 8), [('01_source.lua', b'print(1)')])


class RuntimeTests(unittest.IsolatedAsyncioTestCase):
    def setUp(self):
        if engine_problem():
            self.skipTest('Luau binaries are not installed')

    @unittest.expectedFailure  # Lune Vector3 currently preserves subnormals; not Roblox-equivalent.
    async def test_vector_denormal_check(self):
        source = b'''local a,b = pcall(function() return Vector3.new(1e-40,0,0)*2 end)
if not a or typeof(b) ~= "Vector3" or b.X ~= 0 or b.Y ~= 0 or b.Z ~= 0 then error("dtc") end
print("ud")'''
        result = await run_job(source, timeout=10, recover=False)
        self.assertTrue(result.ok, result.status)
        self.assertIn(b'print("ud")', result.output)

    async def test_clock_advances_during_wait_without_changing_scalar_numbers(self):
        source = b'''local x = 1e-40
assert(x ~= 0)
local start = os.clock()
while os.clock() < start + 0.5 do task.wait() end
print("after waits")'''
        result = await run_job(source, timeout=10, recover=False)
        self.assertTrue(result.ok, result.status)
        self.assertIn(b'print("after waits")', result.output)

    async def test_zero_statement_script_error_is_preserved(self):
        result = await run_job(b'local x = nil; if x < 5 then print("no") end', timeout=10, recover=False)
        self.assertFalse(result.ok)
        self.assertIn('attempt to compare nil < number', result.status)
        self.assertIsNone(result.output)

    async def test_partial_trace_is_not_reported_as_finished(self):
        source = b'local s=string.rep("abc",40); print("before"); local x = nil; if x < 5 then print(s) end'
        result = await run_job(source, timeout=10, recover=True)
        self.assertFalse(result.ok)
        self.assertIn('attempt to compare nil < number', result.status)
        self.assertIn(b'print("before")', result.output)
        # General string construction is not recovered by the Lune logger.
        self.assertFalse(result.recovered)

    async def test_loadstring_chunk_is_captured_as_raw_data(self):
        result = await run_job(b'loadstring("print(123)")(); print("done")', timeout=10, recover=True)
        self.assertTrue(result.ok, result.status)
        self.assertIn(b'print(123)', result.output)
        self.assertEqual(result.recovered, [('01_loadstring.bin', b'print(123)')])
