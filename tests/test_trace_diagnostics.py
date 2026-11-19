import os
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch
from bot import runner


class TraceDiagnosticTests(unittest.IsolatedAsyncioTestCase):
    async def run_fake_engine(self, output):
        with tempfile.TemporaryDirectory() as tmp:
            script = Path(tmp) / 'fake.py'
            script.write_text('import pathlib,sys\npathlib.Path(sys.argv[1]).write_bytes(bytes.fromhex(sys.argv[2]))\nprint("[*] finished")\n')
            with patch.object(runner, '_engine_cmd', side_effect=lambda inp, out, timeout, recover:
                              [sys.executable, str(script), str(out), output.hex()]):
                return await runner.run_job(b'input', timeout=1)

    async def test_comment_only_error_is_not_success(self):
        result = await self.run_fake_engine(b'-- [ERROR] Stopped due to: incomplete trace.\n')
        self.assertFalse(result.ok)
        self.assertIsNone(result.output)
        self.assertIn('no executable', result.status)

    async def test_trace_with_code_is_not_discarded(self):
        result = await self.run_fake_engine(b'-- diagnostic\nprint("observed")\n')
        self.assertTrue(result.ok)
        self.assertIn(b'print', result.output)
