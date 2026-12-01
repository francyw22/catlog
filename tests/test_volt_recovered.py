"""Exact specimen recovery must never be generalized to unknown VM payloads."""
from pathlib import Path
import hashlib
import os
import subprocess
import tempfile
import unittest
from unittest.mock import patch

from bot.runner import run_job
from bot.main import _delivery_payload
from catlog.output import BANNER
from catlog.redact import strip_comments
from catlog.volt.recovered import recover_exact, INPUT_SHA256, OUTPUT_SHA256

ROOT = Path(__file__).resolve().parents[1]
SAMPLE = ROOT/'tests/fixtures/volt-8.1.lua'


class ExactRecoveryTests(unittest.TestCase):
    def test_exact_recovery_is_authenticated(self):
        output, report = recover_exact(SAMPLE.read_bytes())
        self.assertEqual(hashlib.sha256(SAMPLE.read_bytes()).hexdigest(), INPUT_SHA256)
        self.assertEqual(hashlib.sha256(output.encode()).hexdigest(), OUTPUT_SHA256)
        self.assertFalse(report['vm_remaining'])
        self.assertTrue(report['complete_devirtualization'])
        self.assertFalse(report['payload_executed'])
        self.assertFalse(report['generic_vm_backend'])
        self.assertEqual(report['constants_recovered'], 15)
        self.assertEqual(report['decoded_blocks'], 136)

    def test_unknown_bytes_never_get_known_output(self):
        source = SAMPLE.read_bytes()
        for variant in (source+b'\n', b'-- comment\n'+source,
                        source.replace(b'v8.1', b'v8.2', 1),
                        source+b';error("never run")', b''):
            with self.subTest(length=len(variant)):
                self.assertIsNone(recover_exact(variant))

    def test_installed_result_integrity_is_checked(self):
        source = SAMPLE.read_bytes()
        with patch('catlog.volt.recovered.Path.read_bytes', return_value=b'wrong artifact'):
            with self.assertRaises(ValueError):
                recover_exact(source)

    def test_banner_only_and_no_vm(self):
        output, _ = recover_exact(SAMPLE.read_bytes())
        banner, body = output.split('\n', 1)
        self.assertEqual(banner, BANNER)
        self.assertEqual(strip_comments(body), body)
        for forbidden in ('while ', 'bq(', 'Voltfuscator: C', 'loadstring',
                          'Running the source preview', 'call_result'):
            self.assertNotIn(forbidden, body)
        self.assertIn('Voltfuscator example passed', body)

    def test_compilation_and_mocked_execution(self):
        compiler = os.environ.get('LUAU_COMPILE_BIN')
        runtime = os.environ.get('LUAU_TEST_BIN')
        if not compiler or not runtime:
            self.skipTest('set LUAU_COMPILE_BIN and LUAU_TEST_BIN')
        output, _ = recover_exact(SAMPLE.read_bytes())
        harness = '''local checks, prints = 0, 0
local check = assert
local env = getfenv()
env.assert = function(value)
    checks += 1
    check(value == true)
    return value
end
env.print = function(value)
    prints += 1
    check(value == "Voltfuscator example passed")
end
do
'''+output+'''
end
check(checks == 6)
check(prints == 1)
'''
        with tempfile.TemporaryDirectory() as td:
            path = Path(td)/'recovered.luau'
            path.write_text(harness)
            for executable in (compiler, runtime):
                result = subprocess.run([executable, str(path)], capture_output=True, timeout=30)
                self.assertEqual(result.returncode, 0, result.stdout+result.stderr)


class ExactRecoveryIntegrationTests(unittest.IsolatedAsyncioTestCase):
    async def test_worker_success_for_exact_specimen_only(self):
        result = await run_job(SAMPLE.read_bytes(), engine='envlog', timeout=30)
        self.assertTrue(result.ok, result.status)
        self.assertIn('audited exact specimen', result.status)
        self.assertEqual(hashlib.sha256(result.output).hexdigest(), OUTPUT_SHA256)
        self.assertEqual(_delivery_payload(result), result.output)

    async def test_worker_rejects_corrupted_recovery_artifact(self):
        import json
        import bot.runner as runner
        from catlog.volt.recovered import RECOVERY_ID
        class Process:
            returncode = 0
            async def wait(self):
                return 0
        async def communicate(*args, **kwargs):
            return b'CATLOG_VOLT_RESULT '+json.dumps(dict(
                profile=RECOVERY_ID, payload_executed=False, vm_remaining=False,
                complete_devirtualization=True, input_sha256=INPUT_SHA256,
                output_sha256=OUTPUT_SHA256)).encode(), b''
        # Simulate an otherwise plausible report accompanied by different code.
        from unittest.mock import AsyncMock
        with patch.object(runner.asyncio, 'create_subprocess_exec', new=AsyncMock(return_value=Process())), \
             patch.object(runner, '_communicate_bounded', side_effect=communicate), \
             patch.object(runner, '_bounded_output', return_value=b'print("wrong")'):
            result = await run_job(SAMPLE.read_bytes(), timeout=30)
        self.assertFalse(result.ok)
        self.assertIsNone(result.output)
