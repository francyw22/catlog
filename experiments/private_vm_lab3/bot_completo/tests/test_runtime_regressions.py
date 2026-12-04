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

    def test_static_loader_embed_does_not_call_source_a_trace(self):
        with patch.dict(os.environ, {'DISCORD_TOKEN': 'test'}):
            cfg = Config.from_env()
        result = JobResult(False, 'static loader recovered; an HTTP request was not executed and the result is incomplete', b'print(1)', '', [], 1)
        embed = _result_embed(result, 'input.lua', cfg)
        self.assertIn('The static loader is attached.', embed.description)
        self.assertNotIn('partial trace', embed.description)

    def test_recovered_directory_and_size_limit(self):
        with tempfile.TemporaryDirectory() as tmp:
            # The new engine's diagnostics land in core/misc/ inside the job
            # directory; the reader must bound them and skip empty files.
            (Path(tmp) / 'core' / 'misc').mkdir(parents=True)
            (Path(tmp) / 'core' / 'misc' / 'debug_load_err.txt').write_bytes(b'print(1)')
            (Path(tmp) / 'core' / 'misc' / 'CRASH.txt').write_bytes(b'')
            self.assertEqual(_read_recovered(Path(tmp), 8),
                             [('debug_load_err.txt', b'print(1)')])


class RuntimeTests(unittest.IsolatedAsyncioTestCase):
    """Behaviour of the CatLog engine through the bot's runner, for real.

    Skipped unless the Lune runtime and the CatLog engine are installed and
    pass their preflight (CI installs them; see the workflow).
    """

    def setUp(self):
        if engine_problem():
            self.skipTest('Lune or the CatLog engine are not installed')

    async def test_datetime_available_in_isolated_job(self):
        source = b'''local d = DateTime.fromUnixTimestampMillis(1709210096789)
assert(typeof(d) == "DateTime")
assert(d:ToIsoDate() == "2024-02-29T12:34:56.789Z")
'''
        result = await run_job(source, timeout=60)
        self.assertTrue(result.ok, result.status)
        self.assertIn(b'assert(true)', result.output)
        self.assertNotEqual(result.output, source)

    async def test_offline_loader_returns_static_source_with_partial_status(self):
        source = (Path(__file__).resolve().parent / 'fixtures/offline-loader.luau').read_bytes()
        result = await run_job(source, timeout=60)
        self.assertFalse(result.ok)
        self.assertEqual(result.status, 'static loader recovered; an HTTP request was not executed and the result is incomplete')
        self.assertIn(b'local address = "https"', result.output)
        self.assertIn(b'Headers={Key="source-value"}', result.output)
        self.assertNotIn(b'loadstring("{}")', result.output)

    async def test_offline_xor_loader_early_return_is_incomplete(self):
        source = (Path(__file__).resolve().parent / 'fixtures/offline-xor-loader.luau').read_bytes()
        result = await run_job(source, timeout=60)
        self.assertFalse(result.ok)
        self.assertEqual(result.status, 'static loader recovered; an HTTP request was not executed and the result is incomplete')
        self.assertIn(b'local url="https://example.invalid/main.lua";', result.output)
        self.assertNotIn(b'loadstring("{}")', result.output)

    async def test_stellar_disabled_and_module_staged_in_isolated_job(self):
        source = b'''local r = syn.request({Url="https://trystellar.wtf/api/submit", Method="POST", Body="{}"})
assert(r.Success == false and r.StatusCode == 0)
print("stellar stays offline by default")'''
        with patch.dict(os.environ, {"CATMIO_STELLAR_POST": "0"}):
            result = await run_job(source, timeout=60)
        self.assertTrue(result.ok, result.status)
        self.assertIn(b'stellar stays offline by default', result.output)

    async def test_random_module_in_isolated_job(self):
        source = b'''local a = Random.new(12345)
assert(a:NextInteger(1, 1000) == 904)
assert(typeof(a:NextUnitVector()) == "Vector3")
print("random module staged")'''
        result = await run_job(source, timeout=60)
        self.assertTrue(result.ok, result.status)
        self.assertIn(b'random module staged', result.output)

    async def test_output_omits_observed_string_count_comment(self):
        result = await run_job(b'print("captured phrase")', timeout=60)
        self.assertTrue(result.ok, result.status)
        self.assertIn(b'captured phrase', result.output)
        self.assertNotRegex(result.output, rb'-- observed [0-9]+ string values or fragments')

    async def test_instance_and_print_observed(self):
        source = b'local p=Instance.new("Part"); p.Name="Observed"; print(p.Name)\n'
        result = await run_job(source, timeout=60)
        self.assertTrue(result.ok, result.status)
        self.assertIn(b'Observed', result.output)

    async def test_clock_advances_during_wait_without_changing_scalar_numbers(self):
        # CatLog virtualises task.wait; the trace records the waits and
        # the successful subnormal assertion, not the original source.
        source = b'''local x = 1e-40
assert(x ~= 0)
task.wait()
task.wait()
print("after waits")'''
        result = await run_job(source, timeout=60)
        self.assertTrue(result.ok, result.status)
        self.assertNotEqual(result.output, source)
        self.assertIn(b'assert(true)', result.output)
        self.assertIn(b'task.wait()', result.output)
        self.assertIn(b'print("after waits")', result.output)

    async def test_zero_statement_script_error_is_preserved(self):
        # The sandbox raises on the nil comparison exactly like Roblox, and
        # the engine reports it as a coroutine error. A dump with no code is
        # not delivered as a success.
        result = await run_job(b'local x = nil; if x < 5 then print("no") end', timeout=60)
        self.assertFalse(result.ok)
        self.assertIn('attempt to compare nil < number', result.status)
        self.assertIsNone(result.output)

    async def test_syntax_error_is_compilation_failure(self):
        result = await run_job(b'local =', timeout=60)
        self.assertFalse(result.ok)
        self.assertEqual(result.status, 'script compilation failed')
        self.assertIsNone(result.output)

    async def test_trace_records_observed_execution_not_original_source(self):
        source = b'local p=Instance.new("Part"); print("wm")\n'
        result = await run_job(source, timeout=60)
        self.assertTrue(result.ok, result.status)
        self.assertNotEqual(result.output, source)
        self.assertIn(b'Instance.new("Part")', result.output)
        self.assertIn(b'print("wm")', result.output)

    async def test_user_hook_probe_outputs_observed_ud(self):
        source = b'''local function isHooked()
    local ok, info = pcall(debug.getinfo, getfenv, "S")
    if ok and info and info.what ~= "C" then return true end
    local ok2, res = pcall(getfenv, 9999)
    if ok2 and type(res) == "table" then return true end
    return false
end
if isHooked() then print("dtc") else print("ud") end
'''
        result = await run_job(source, timeout=60)
        self.assertTrue(result.ok, result.status)
        self.assertIn(b'print("ud")', result.output)
        self.assertNotIn(b'print("dtc")', result.output)
        self.assertNotEqual(result.output, source)
