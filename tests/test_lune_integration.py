import asyncio
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

from bot.runner import engine_problem, run_job

ROOT = Path(__file__).resolve().parents[1]


class LuneIntegrationTests(unittest.IsolatedAsyncioTestCase):
    def setUp(self):
        if engine_problem():
            self.skipTest('Lune isolated runner prerequisites are unavailable')

    async def test_cli_and_bot_use_lune_datatypes(self):
        source = b'local p=Instance.new("Part"); p.Name="Integrated"; print(p.Name)'
        with tempfile.TemporaryDirectory() as tmp:
            path, out = Path(tmp) / 'input.luau', Path(tmp) / 'out.luau'
            path.write_bytes(source)
            proc = subprocess.run([sys.executable, str(ROOT / 'catlog/deob.py'), str(path), '-o', str(out), '--timeout', '10'], capture_output=True, timeout=20)
            self.assertEqual(proc.returncode, 0, proc.stderr)
            self.assertIn(b'Integrated', out.read_bytes())
        result = await run_job(source, timeout=10)
        self.assertTrue(result.ok, result.status)
        self.assertIn(b'Integrated', result.output)

    async def test_compile_error_is_not_success(self):
        result = await run_job(b'local =', timeout=10)
        self.assertFalse(result.ok)
        self.assertEqual(result.status, 'script compilation failed')
        self.assertIsNone(result.output)

    async def test_infinite_loop_is_bounded(self):
        result = await run_job(b'while true do end', timeout=1)
        self.assertFalse(result.ok)
        self.assertIn('timed out', result.status)

    async def test_no_fallback_when_lune_missing(self):
        with patch.dict(os.environ, {'LUNE_BIN': '/nonexistent/lune'}):
            result = await run_job(b'print("should not run")', timeout=5)
        self.assertFalse(result.ok)
        self.assertIsNone(result.output)
        self.assertIn('did not return', result.status)

    async def test_pending_task_reported_incomplete(self):
        result = await run_job(b'task.delay(10, function() print("later") end); print("now")', timeout=10)
        self.assertFalse(result.ok)
        self.assertIn('incomplete', result.status)
        self.assertIn(b'print("now")', result.output)


class UnsupportedOptionsTests(unittest.TestCase):
    def test_legacy_options_fail_explicitly(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / 'input.lua'
            path.write_text('print(1)')
            proc = subprocess.run([sys.executable, str(ROOT / 'catlog/deob.py'), str(path), '--http'], capture_output=True, timeout=5)
            self.assertNotEqual(proc.returncode, 0)
            self.assertIn(b'does not support', proc.stderr)

class ProtocolTests(unittest.TestCase):
    def setUp(self):
        sys.path.insert(0, str(ROOT / 'catlog'))
        import lune_engine
        self.bridge = lune_engine

    def test_protocol_and_incomplete_callback(self):
        import argparse
        import contextlib
        import io
        import json
        args = argparse.Namespace(timeout=2, budget=2, no_tidy=True, no_fold=True,
                                  keep_preamble=False, recover=True, chunks=None, raw=None)
        data = {'version': 1, 'events_hex': [b'print("seen")'.hex()],
                'chunks_hex': [b'not necessarily source'.hex()], 'status': 'finished',
                'error_hex': '', 'callback_errors': 1, 'pending_tasks': 0}
        def fake_run(cmd, **kwargs):
            kwargs['stdout'].write(json.dumps(data).encode())
            return subprocess.CompletedProcess(cmd, 0)
        with tempfile.TemporaryDirectory() as tmp, patch.object(self.bridge.subprocess, 'run', side_effect=fake_run):
            output = Path(tmp) / 'result.lua'
            stderr = io.StringIO()
            with contextlib.redirect_stderr(stderr):
                self.bridge.deobfuscate('input.lua', '', str(output), args)
            self.assertIn('aborted', stderr.getvalue())
            self.assertIn('print("seen")', output.read_text())
            self.assertEqual((Path(tmp) / 'result.recovered/01_loadstring.bin').read_bytes(), b'not necessarily source')

    def test_bad_protocol_fails_closed(self):
        import argparse
        import contextlib
        import io
        args = argparse.Namespace(timeout=2, budget=2, raw=None)
        def fake_run(cmd, **kwargs):
            kwargs['stdout'].write(b'{bad json')
            return subprocess.CompletedProcess(cmd, 0)
        with tempfile.TemporaryDirectory() as tmp, patch.object(self.bridge.subprocess, 'run', side_effect=fake_run):
            output = Path(tmp) / 'result.lua'
            stderr = io.StringIO()
            with contextlib.redirect_stderr(stderr):
                self.bridge.deobfuscate('input.lua', '', str(output), args)
            self.assertEqual(output.read_bytes(), b'')
            self.assertIn('did not return a complete trace', stderr.getvalue())
