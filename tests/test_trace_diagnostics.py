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

    async def run_fake_engine(self, output, stdout=''):
        with tempfile.TemporaryDirectory() as tmp:
            script = Path(tmp) / 'fake.py'
            script.write_text(
                'import pathlib,sys\n'
                'pathlib.Path(sys.argv[1]).write_bytes(bytes.fromhex(sys.argv[2]))\n'
                'print(sys.argv[3] if len(sys.argv) > 3 else "")\n')
            with patch.object(runner, '_engine_cmd',
                              side_effect=lambda input_name, out, timeout:
                              [sys.executable, str(script), str(out), output.hex(), stdout]):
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

    async def test_loadstr_crash_is_compilation_failure(self):
        # The dump is the script's own source now, so a failed load is
        # flagged on the engine's stdout (`CRASH IN LOADSTR: ...`), not
        # by the file's contents. A file that happens to contain the
        # marker as code is still a dump of real code.
        result = await self.run_fake_engine(
            b'--[[ banner ]]\nprint("CRASH IN LOADSTR: ", "syntax error")\n',
            stdout='CRASH IN LOADSTR:  <LuaError(\nsyntax error\n)>\n')
        self.assertFalse(result.ok)
        self.assertEqual(result.status, 'script compilation failed')
        self.assertIsNone(result.output)

    async def test_source_dump_with_clean_stdout_is_success(self):
        # Verbatim deliverable: code in the file, no crash on stdout —
        # a successful dump even when the source prints diagnostics.
        result = await self.run_fake_engine(
            b'local x = 1\nprint("hi")\n', stdout='saved to out.lua\n')
        self.assertTrue(result.ok)
        self.assertEqual(result.output, b'local x = 1\nprint("hi")\n')


if __name__ == '__main__':
    unittest.main()
