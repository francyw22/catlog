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
    async def test_incomplete_trace_is_sent_in_compact_format(self):
        msg = SimpleNamespace(author=SimpleNamespace(mention='<@1>'))
        attachment = SimpleNamespace(read=AsyncMock(return_value=b'print(1)'))
        job = {'message': msg, 'name': 'script.lua.txt', 'att': attachment,
               'url': None, 'engine': 'envlog'}
        q = asyncio.Queue()
        await q.put(job)
        async def ready(): pass
        def fail_with_trace(inp, out, engine):
            out.write_text('-- Catmio: INCOMPLETE TRACE; execution stopped.\n' + 'print(1)\n' * 30)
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
        self.assertRegex(sent[0][2], r"^catmio'\d{7}\.lua$")
        self.assertTrue(sent[0][3].startswith(legacy.brand_lua(b'').rstrip() + b'\n'))
        self.assertNotIn(b'INCOMPLETE TRACE', sent[0][3])
        kwargs = sent[0][1]
        self.assertNotIn('embed', kwargs)
        self.assertEqual(kwargs['content'],
                         f"**`{sent[0][2]}`**\n\nPartial output attached; recovery is not verified.")

    async def test_orvyn_attachment_is_labelled_unverified(self):
        msg = SimpleNamespace(author=SimpleNamespace(mention='<@1>'))
        job = {'message': msg, 'name': 'pasted.lua', 'att': None,
               'url': None, 'engine': 'envlog', 'code': 'print(1)'}
        q = asyncio.Queue()
        await q.put(job)
        async def ready(): pass
        def incomplete(inp, out, engine):
            out.write_bytes(b'print(1)\nprint(1)\n')
            return False, 'Packed source: trace completeness could not be verified.', 0.2, engine
        sent = []
        async def capture(*args, **kwargs):
            sent.append((kwargs['content'], kwargs['file'].fp.read()))
        with patch.object(legacy, 'queue', q), patch.object(legacy.bot, 'wait_until_ready', ready), \
             patch.object(legacy, 'react', AsyncMock()), patch.object(legacy, 'unreact', AsyncMock()), \
             patch.object(legacy, 'safe_reply', capture), patch.object(legacy, '_dump_blocking', incomplete):
            task = asyncio.create_task(legacy.worker())
            await asyncio.wait_for(q.join(), 10)
            task.cancel()
            with self.assertRaises(asyncio.CancelledError):
                await task
        self.assertIn('unverified', sent[0][0])
        self.assertEqual(sent[0][1].count(b'print(1)'), 2)

    async def test_success_uses_requested_format_and_filename(self):
        msg = SimpleNamespace(author=SimpleNamespace(mention='<@1>'))
        job = {'message': msg, 'name': 'pasted.lua', 'att': None,
               'url': None, 'engine': 'envlog', 'code': 'print(1)'}
        q = asyncio.Queue()
        await q.put(job)
        async def ready(): pass
        def succeed(inp, out, engine):
            out.write_bytes(b'print(1)\nprint(2)\n')
            return True, None, 0.76, engine
        sent = []
        async def capture(*args, **kwargs):
            sent.append((kwargs['content'], kwargs['file'].filename, kwargs['file'].fp.read(), kwargs))
        with patch.object(legacy, 'queue', q), patch.object(legacy.bot, 'wait_until_ready', ready), \
             patch.object(legacy, 'react', AsyncMock()), patch.object(legacy, 'unreact', AsyncMock()), \
             patch.object(legacy, 'safe_reply', capture), patch.object(legacy, '_dump_blocking', succeed):
            task = asyncio.create_task(legacy.worker())
            await asyncio.wait_for(q.join(), 10)
            task.cancel()
            with self.assertRaises(asyncio.CancelledError):
                await task
        self.assertEqual(len(sent), 1)
        self.assertEqual(sent[0][0], f'**`{sent[0][1]}`**\n\n`env logger` · `3 lines` · `0.1 KB` · `0.76s`')
        self.assertRegex(sent[0][1], r"^catmio'\d{7}\.lua$")
        self.assertEqual(sent[0][2], legacy.brand_lua(b'print(1)\nprint(2)\n'))
        self.assertNotIn('embed', sent[0][3])

    async def test_small_partial_file_is_still_attached(self):
        msg = SimpleNamespace(author=SimpleNamespace(mention='<@1>'))
        job = {'message': msg, 'name': 'pasted.lua', 'att': None,
               'url': None, 'engine': 'envlog', 'code': 'print(1)'}
        q = asyncio.Queue()
        await q.put(job)
        async def ready(): pass
        def incomplete(inp, out, engine):
            out.write_text('print(1)')
            return False, 'engine failed', 0.2, engine
        sent = []
        async def capture(*args, **kwargs):
            sent.append((kwargs['content'], kwargs['file'].filename, kwargs['file'].fp.read()))
        with patch.object(legacy, 'queue', q), patch.object(legacy.bot, 'wait_until_ready', ready), \
             patch.object(legacy, 'react', AsyncMock()), patch.object(legacy, 'unreact', AsyncMock()), \
             patch.object(legacy, 'safe_reply', capture), patch.object(legacy, '_dump_blocking', incomplete):
            task = asyncio.create_task(legacy.worker())
            await asyncio.wait_for(q.join(), 10)
            task.cancel()
            with self.assertRaises(asyncio.CancelledError):
                await task
        self.assertRegex(sent[0][1], r"^catmio'\d{7}\.lua$")
        self.assertNotIn(b'INCOMPLETE TRACE', sent[0][2])
        self.assertEqual(sent[0][2], legacy.brand_lua(b'print(1)'))
        self.assertEqual(sent[0][0], f'**`{sent[0][1]}`**\n\nPartial output attached; recovery is not verified.')

    async def test_prom_and_d_selection_also_use_random_name_and_banner(self):
        for engine in ('prom', 'envlog'):
            with self.subTest(engine=engine):
                msg = SimpleNamespace(author=SimpleNamespace(mention='<@1>'))
                attachment = SimpleNamespace(read=AsyncMock(return_value=b'print(1)'))
                job = {'message': msg, 'name': 'other.luau', 'att': attachment,
                       'url': None, 'engine': engine}
                q = asyncio.Queue()
                await q.put(job)
                async def ready(): pass
                def succeed(inp, out, selected):
                    self.assertEqual(selected, engine)
                    out.write_text('print(42)\n')
                    return True, None, 0.5, selected
                sent = []
                async def capture(*args, **kwargs):
                    sent.append((kwargs['content'], kwargs['file'].filename, kwargs['file'].fp.read()))
                with patch.object(legacy, 'queue', q), patch.object(legacy.bot, 'wait_until_ready', ready), \
                     patch.object(legacy, 'react', AsyncMock()), patch.object(legacy, 'unreact', AsyncMock()), \
                     patch.object(legacy, 'safe_reply', capture), patch.object(legacy, '_dump_blocking', succeed):
                    task = asyncio.create_task(legacy.worker())
                    await asyncio.wait_for(q.join(), 10)
                    task.cancel()
                    with self.assertRaises(asyncio.CancelledError):
                        await task
                self.assertRegex(sent[0][1], r"^catmio'\d{7}\.lua$")
                self.assertTrue(sent[0][2].startswith(b'-- this file was generated by catmio | https://discord.gg/2aDSEyhcq\n'))
                self.assertIn(f'`{legacy.ENGINE_LABEL[engine]}`', sent[0][0])

    async def test_no_output_does_not_claim_a_file_was_generated(self):
        msg = SimpleNamespace(author=SimpleNamespace(mention='<@1>'))
        job = {'message': msg, 'name': 'pasted.lua', 'att': None,
               'url': None, 'engine': 'envlog', 'code': 'print(1)'}
        q = asyncio.Queue()
        await q.put(job)
        async def ready(): pass
        def no_output(inp, out, engine):
            return False, 'compilation failed', 0.2, engine
        sent = []
        async def capture(*args, **kwargs):
            sent.append(kwargs)
        with patch.object(legacy, 'queue', q), patch.object(legacy.bot, 'wait_until_ready', ready), \
             patch.object(legacy, 'react', AsyncMock()), patch.object(legacy, 'unreact', AsyncMock()), \
             patch.object(legacy, 'safe_reply', capture), patch.object(legacy, '_dump_blocking', no_output):
            task = asyncio.create_task(legacy.worker())
            await asyncio.wait_for(q.join(), 10)
            task.cancel()
            with self.assertRaises(asyncio.CancelledError):
                await task
        self.assertNotIn('file', sent[0])
        self.assertIn('compilation failed', sent[0]['embed'].description)

    async def test_banner_only_output_is_not_attached(self):
        msg = SimpleNamespace(author=SimpleNamespace(mention='<@1>'))
        job = {'message': msg, 'name': 'empty.lua', 'att': None,
               'url': None, 'engine': 'envlog', 'code': 'return function() end'}
        q = asyncio.Queue()
        await q.put(job)
        async def ready(): pass
        def no_code(inp, out, engine):
            out.write_bytes(legacy.brand_lua(b''))
            return False, 'no executable script code was observed; no dump produced', 0.2, engine
        sent = []
        async def capture(*args, **kwargs):
            sent.append(kwargs)
        with patch.object(legacy, 'queue', q), patch.object(legacy.bot, 'wait_until_ready', ready), \
             patch.object(legacy, 'react', AsyncMock()), patch.object(legacy, 'unreact', AsyncMock()), \
             patch.object(legacy, 'safe_reply', capture), patch.object(legacy, '_dump_blocking', no_code):
            task = asyncio.create_task(legacy.worker())
            await asyncio.wait_for(q.join(), 10)
            task.cancel()
            with self.assertRaises(asyncio.CancelledError):
                await task
        self.assertEqual(len(sent), 1)
        self.assertNotIn('file', sent[0])
        self.assertIn('no executable script code', sent[0]['embed'].description)

    async def test_l_accepts_large_txt_attachment(self):
        data = b'x' * (1701040)
        att = SimpleNamespace(filename='script-v4.lua.txt', id=4, read=AsyncMock(return_value=data))
        msg = SimpleNamespace(content='.l', attachments=[att], reference=None)
        jobs = await legacy.gather_jobs(msg)
        self.assertEqual(len(jobs), 1)
        self.assertEqual(len(await legacy.fetch_source(jobs[0])), len(data))
