"""Exercise the actual Discord worker plus Lune 0.8 and, when supplied, 0.10."""
import asyncio
import importlib.util
import os
from pathlib import Path
from types import SimpleNamespace
import unittest
from unittest.mock import AsyncMock, patch

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('catmio_runtime_worker', ROOT / 'bot.py')
legacy = importlib.util.module_from_spec(spec)
spec.loader.exec_module(legacy)


class DiscordRuntimeTests(unittest.IsolatedAsyncioTestCase):
    async def _worker_dump(self, lune, fixture, failed=False):
        source = (ROOT / 'tests/fixtures' / fixture).read_text()
        msg = SimpleNamespace(content='.l ```lua\n' + source + '\n```',
                              attachments=[], reference=None,
                              author=SimpleNamespace(mention='<@1>', bot=False),
                              channel=SimpleNamespace(id=123))
        jobs = await legacy.gather_jobs(msg)
        self.assertEqual(len(jobs), 1)
        jobs[0].update(message=msg, engine='envlog')
        q = asyncio.Queue()
        await q.put(jobs[0])
        sent = []
        async def ready(): pass
        async def capture(*args, **kwargs):
            if 'file' in kwargs:
                sent.append((kwargs['content'], kwargs['file'].filename, kwargs['file'].fp.read()))
            else:
                sent.append((None, None, kwargs))
        with patch.object(legacy, 'queue', q), patch.object(legacy.bot, 'wait_until_ready', ready), \
             patch.object(legacy, 'react', AsyncMock()), patch.object(legacy, 'unreact', AsyncMock()), \
             patch.object(legacy, 'safe_reply', capture), patch.object(legacy.router, 'LUNE', lune):
            task = asyncio.create_task(legacy.worker())
            await asyncio.wait_for(q.join(), 30)
            task.cancel()
            with self.assertRaises(asyncio.CancelledError):
                await task
        self.assertEqual(len(sent), 1, sent)
        text, name, payload = sent[0]
        self.assertIsNotNone(name, sent)
        self.assertRegex(name, r"^catmio'\d{7}\.lua$")
        if failed:
            self.assertIn('Partial output attached; recovery is not verified.', text)
        else:
            self.assertIn('`env logger`', text)
        return payload

    async def test_actual_discord_worker_with_bundled_lune(self):
        payload = await self._worker_dump(ROOT/'lune', 'compound-user-probe.luau')
        self.assertIn(b'print("pass")', payload)
        self.assertNotIn(b'print("dtc")', payload)

    async def test_user_anti_env_check_through_discord_worker(self):
        payload = await self._worker_dump(ROOT/'lune', 'anti-env-user-check.luau')
        self.assertIn(b'print("ud")', payload)
        self.assertIn(b'pcall(debug.traceback, "m", "bad")', payload)
        import tempfile
        import subprocess
        with tempfile.TemporaryDirectory() as tmp:
            trace = Path(tmp)/'trace.luau'
            trace.write_bytes(payload)
            result = subprocess.run([str(ROOT/'lune'), 'run', str(trace)], cwd=ROOT,
                                    capture_output=True, text=True, timeout=20)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertIn('ud', result.stdout.splitlines())

    async def test_user_terminal_error_trace_stops_before_bypass(self):
        payload = await self._worker_dump(ROOT/'lune', 'terminal-error-user.luau', failed=True)
        self.assertIn(b'print("lol")', payload)
        self.assertIn(b'error(', payload)
        self.assertNotIn(b'error bypass', payload)
        import tempfile
        import subprocess
        with tempfile.TemporaryDirectory() as tmp:
            trace = Path(tmp)/'trace.luau'
            trace.write_bytes(payload)
            result = subprocess.run([str(ROOT/'lune'), 'run', str(trace)], cwd=ROOT,
                                    capture_output=True, text=True, timeout=20)
            self.assertNotEqual(result.returncode, 0)
            self.assertEqual(result.stdout.splitlines(), ['lol'])
            self.assertIn('ok', result.stdout + result.stderr)

    async def test_worker_attaches_trace_after_error(self):
        payload = await self._worker_dump(ROOT/'lune', 'discord-error-check.luau', failed=True)
        self.assertIn(b'print("before error")', payload)
        self.assertNotIn(b'INCOMPLETE TRACE', payload)
        self.assertNotIn(b'partial', payload.lower())

    async def test_discord_worker_with_lune_0109(self):
        path = os.environ.get('CATMIO_LUNE_0109')
        if not path:
            self.skipTest('set CATMIO_LUNE_0109 to a Lune 0.10.9 host binary')
        for fixture, marker in [('compound-user-probe.luau', b'print("pass")'),
                                ('lune-env-version-check.luau', b'print("sandbox works")')]:
            with self.subTest(fixture=fixture):
                payload = await self._worker_dump(Path(path), fixture)
                self.assertIn(marker, payload)
                self.assertNotIn(b'print("dtc")', payload)
