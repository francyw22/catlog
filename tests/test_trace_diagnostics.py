import os
import sys
import tempfile
from pathlib import Path
import unittest
from unittest.mock import patch
from bot import runner


class TraceDiagnosticTests(unittest.IsolatedAsyncioTestCase):
    """The runner's judgement of an engine run, using a fake engine process.

    The fake writes the given bytes to the job's result path (the runner
    passes the output path as argv; the fake takes it from there), so these
    tests exercise the classification: comment-only output is not a success,
    code in the output is.
    """

    async def run_fake_engine(self, output, diagnostic=""):
        with tempfile.TemporaryDirectory() as tmp:
            script = Path(tmp) / 'fake.py'
            script.write_text(
                'import pathlib,sys\n'
                'pathlib.Path(sys.argv[1]).write_bytes(bytes.fromhex(sys.argv[2]))\n'
                'print(sys.argv[3])\n')
            with patch.object(runner, '_engine_cmd',
                              side_effect=lambda input_name, out, timeout:
                              [sys.executable, str(script), str(out), output.hex(), diagnostic]):
                return await runner.run_job(b'input', timeout=5)

    async def test_comment_only_error_is_not_success(self):
        result = await self.run_fake_engine(b'--[ERROR] Stopped due to: incomplete trace.\n')
        self.assertFalse(result.ok)
        self.assertIsNone(result.output)
        self.assertIn('no executable', result.status)

    async def test_trace_with_code_is_not_discarded(self):
        result = await self.run_fake_engine(b'-- diagnostic\nprint("observed")\n')
        self.assertTrue(result.ok)
        self.assertIn(b'print', result.output)

    async def test_task_failures_and_limits_are_not_success(self):
        for diagnostic in ('TASK COROUTINE ERROR: arbitrary private content',
                           'TASK LIMIT REACHED: trace is incomplete',
                           'FUNCTION BODY NOT OBSERVED: trace is incomplete',
                           'COROUTINE ERROR: arbitrary private content'):
            with self.subTest(diagnostic=diagnostic):
                result = await self.run_fake_engine(b'print("partial")', diagnostic)
                self.assertFalse(result.ok)
                self.assertEqual(result.output, b'print(\"partial\")')
                self.assertNotIn('private content', result.status)

    async def test_loadstr_crash_is_compilation_failure(self):
        # Aspect writes a failed load into the dump itself as a
        # `CRASH IN LOADSTR` line; that is not a dump of real code.
        result = await self.run_fake_engine(
            b'--[[ banner ]]\nprint("CRASH IN LOADSTR: ", "syntax error")\n')
        self.assertFalse(result.ok)
        self.assertEqual(result.status, 'script compilation failed')
        self.assertIsNone(result.output)


if __name__ == '__main__':
    unittest.main()
