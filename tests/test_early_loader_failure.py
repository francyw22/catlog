"""A possible loader that errors early is attached as original source, not a recovered payload."""
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import router
from bot.main import _delivery_payload
from bot.runner import run_job
from catlog.output import BANNER, failure_message, prepare_output

SOURCE = (b'-- preserve loader comment\r\n'
          b'print("before")\r\nerror("halt")\r\n'
          b'local text = game:HttpGet("https://example.invalid/stage")\r\n'
          b'return loadstring(text)()\r\n')

class EarlyLoaderFailureTests(unittest.TestCase):
    def test_legacy_router_preserves_possible_loader_verbatim(self):
        with tempfile.TemporaryDirectory() as tmp, patch.dict(os.environ, {'CATLOG_HTTP':'off'}):
            src, out = Path(tmp)/'in.luau', Path(tmp)/'out.lua'
            src.write_bytes(SOURCE)
            ok, reason, _, _ = router.run(src, out, engine='envlog', timeout=30)
            self.assertFalse(ok)
            self.assertEqual(reason, router.STATIC_LOADER_EARLY_FAILURE)
            self.assertEqual(out.read_bytes(), BANNER.encode()+b'\n'+SOURCE)
            self.assertEqual(prepare_output(out.read_bytes(), reason), out.read_bytes())
            self.assertIn('final code was not recovered', failure_message(reason))
            self.assertNotIn('HTTP request was not executed', failure_message(reason))

    def test_after_a_local_dynamic_load_the_fallback_does_not_override_trace(self):
        source = (b'local f=loadstring("return 123")\nprint("stage",f())\n'
                  b'error("stop")\nlocal response=game:HttpGet("https://example.invalid")\n')
        with tempfile.TemporaryDirectory() as tmp, patch.dict(os.environ, {'CATLOG_HTTP':'off'}):
            src, out = Path(tmp)/'in.luau', Path(tmp)/'out.lua'
            src.write_bytes(source)
            ok, reason, _, _ = router.run(src, out, engine='envlog', timeout=30)
            self.assertFalse(ok)
            self.assertEqual(reason, router.INCOMPLETE_TRACE)
            self.assertNotEqual(out.read_bytes(), BANNER.encode()+b'\n'+source)

class AlternateRunnerEarlyLoaderTests(unittest.IsolatedAsyncioTestCase):
    async def test_alternate_runner_retains_source_and_explicit_incomplete_status(self):
        with patch.dict(os.environ, {'CATLOG_HTTP':'off'}):
            result = await run_job(SOURCE, timeout=30)
        self.assertFalse(result.ok)
        self.assertTrue(result.status.startswith('static loader recovered;'))
        self.assertIn('before dynamic loading', result.status)
        self.assertEqual(result.output, BANNER.encode()+b'\n'+SOURCE)
        self.assertEqual(_delivery_payload(result), result.output)
