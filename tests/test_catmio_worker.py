import asyncio
import importlib.util
from pathlib import Path
from types import SimpleNamespace
import unittest
from unittest.mock import AsyncMock, patch

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('legacy_worker_test', ROOT / 'bot.py')
legacy = importlib.util.module_from_spec(spec)
spec.loader.exec_module(legacy)


class WorkerTests(unittest.IsolatedAsyncioTestCase):
    async def test_incomplete_trace_is_sent_with_warning(self):
        msg = SimpleNamespace(author=SimpleNamespace(mention='<@1>'))
        attachment = SimpleNamespace(read=AsyncMock(return_value=b'print(1)'))
        job = {'message': msg, 'name': 'script.lua.txt', 'att': attachment,
               'url': None, 'engine': 'envlog'}
        q = asyncio.Queue()
        await q.put(job)
        async def ready(): pass
        def fail_with_trace(inp, out, engine):
            out.write_text('-- partial\n' + 'print(1)\n' * 30)
            return False, legacy.router.INCOMPLETE_TRACE, 1.0, engine
        sent = []
        async def capture(*args, **kwargs):
            if 'file' in kwargs:
                content = kwargs['file'].fp.read()
                kwargs['file'].fp.seek(0)
                name = kwargs['file'].filename
            else:
                name, content = None, b''
            sent.append((args, kwargs, name, content))
        with patch.object(legacy, 'queue', q), patch.object(legacy.bot, 'wait_until_ready', ready), \
             patch.object(legacy, 'react', AsyncMock()), patch.object(legacy, 'unreact', AsyncMock()), \
             patch.object(legacy, 'safe_reply', capture), patch.object(legacy, '_dump_blocking', fail_with_trace):
            task = asyncio.create_task(legacy.worker())
            await asyncio.wait_for(q.join(), 10)
            task.cancel()
            with self.assertRaises(asyncio.CancelledError):
                await task
        self.assertEqual(len(sent), 1)
        self.assertEqual(sent[0][2], 'script.lua.partial.lua')
        self.assertIn(b'INCOMPLETE TRACE', sent[0][3])
        embed = sent[0][1]['embed']
        self.assertIn('incomplete', embed.description.lower())
        self.assertEqual(embed.footer.text, 'Catmio')

    async def test_l_accepts_large_txt_attachment(self):
        data = b'x' * (1701040)
        att = SimpleNamespace(filename='script-v4.lua.txt', id=4, read=AsyncMock(return_value=data))
        msg = SimpleNamespace(content='.l', attachments=[att], reference=None)
        jobs = await legacy.gather_jobs(msg)
        self.assertEqual(len(jobs), 1)
        self.assertEqual(len(await legacy.fetch_source(jobs[0])), len(data))
