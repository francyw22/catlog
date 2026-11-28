"""Uncaught script errors stop the real execution and its partial trace."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
LUNE = Path(os.environ.get('CATLOG_TEST_LUNE', ROOT/'lune'))

class TerminalErrorTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        if not LUNE.is_file() or not os.access(LUNE, os.X_OK):
            raise unittest.SkipTest('Lune executable unavailable')

    def test_unhandled_error_is_observed_and_replay_stops(self):
        with tempfile.TemporaryDirectory() as tmp:
            trace = Path(tmp)/'trace.luau'
            env = {**os.environ, 'CATLOG_HTTP':'off'}
            run = subprocess.run([str(LUNE),'run','main.luau','tests/fixtures/terminal-error-user.luau',str(trace)],
                                 cwd=ROOT, env=env, capture_output=True, text=True, timeout=30)
            log = run.stdout + run.stderr
            self.assertEqual(run.returncode, 0, log)
            self.assertIn('\nlol\n', '\n'+log)
            self.assertIn('COROUTINE ERROR:', log)
            self.assertNotIn('error bypass', log)
            data = trace.read_text()
            self.assertIn('print("lol")', data)
            self.assertIn('error(', data)
            self.assertIn('ok', data)
            self.assertNotIn('error bypass', data)
            replay = subprocess.run([str(LUNE),'run',str(trace)], cwd=ROOT, env=env,
                                    capture_output=True, text=True, timeout=30)
            self.assertNotEqual(replay.returncode, 0)
            self.assertEqual(replay.stdout.splitlines(), ['lol'])
            self.assertIn('ok', replay.stdout+replay.stderr)
            self.assertNotIn('error bypass', replay.stdout+replay.stderr)

    def test_caught_errors_keep_native_values_and_continue(self):
        source = '''local marker = {}
local a, b = pcall(error, marker)
assert(a == false and b == marker)
local c, d = pcall(error, nil)
assert(c == false and d == nil)
local e, f = pcall(error, "arithmetic", 0)
assert(e == false and f == "arithmetic")
print("AFTER_CAUGHT")'''
        with tempfile.TemporaryDirectory() as tmp:
            inp, out = Path(tmp)/'input.luau', Path(tmp)/'out.lua'
            inp.write_text(source)
            run = subprocess.run([str(LUNE),'run','main.luau',str(inp),str(out)], cwd=ROOT,
                                 env={**os.environ,'CATLOG_HTTP':'off'}, capture_output=True, text=True, timeout=30)
            log = run.stdout+run.stderr
            self.assertEqual(run.returncode, 0, log)
            self.assertNotIn('COROUTINE ERROR:', log)
            self.assertIn('AFTER_CAUGHT', log)
            self.assertIn('print("AFTER_CAUGHT")', out.read_text())

    def test_terminal_string_is_escaped_without_word_filtering(self):
        source = '''print("before")
error('arithmetic "quoted"\\nsecond line', 0)
print("after")'''
        with tempfile.TemporaryDirectory() as tmp:
            inp, out = Path(tmp)/'input.luau', Path(tmp)/'out.lua'
            inp.write_text(source)
            run = subprocess.run([str(LUNE),'run','main.luau',str(inp),str(out)], cwd=ROOT,
                                 env={**os.environ,'CATLOG_HTTP':'off'}, capture_output=True, text=True, timeout=30)
            self.assertIn('COROUTINE ERROR', run.stdout+run.stderr)
            trace = out.read_text()
            self.assertIn('arithmetic', trace)
            self.assertNotIn('print("after")', trace)
            replay = subprocess.run([str(LUNE),'run',str(out)], cwd=ROOT, capture_output=True, text=True, timeout=30)
            self.assertNotEqual(replay.returncode, 0)
            self.assertEqual(replay.stdout.splitlines(), ['before'])
            self.assertIn('arithmetic "quoted"\nsecond line', replay.stdout+replay.stderr)


class AlternateBotTerminalErrorTest(unittest.IsolatedAsyncioTestCase):
    async def test_runner_marks_trace_partial_and_keeps_terminal_error(self):
        from unittest.mock import patch
        from bot.runner import run_job
        source = (ROOT/'tests/fixtures/terminal-error-user.luau').read_bytes()
        with patch.dict(os.environ, {'CATLOG_HTTP':'off'}):
            result = await run_job(source, timeout=30)
        self.assertFalse(result.ok)
        self.assertIsNotNone(result.output)
        self.assertIn(b'print("lol")', result.output)
        self.assertIn(b'error(', result.output)
        self.assertNotIn(b'error bypass', result.output)
