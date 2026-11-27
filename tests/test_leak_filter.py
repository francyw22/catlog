import unittest
from catlog.leak_filter import filter_output

class LeakFilterTests(unittest.TestCase):
    def test_lines_with_keywords_are_removed_case_insensitively(self):
        data = b'print(1)\nlocal a = getenv("DISCORD_TOKEN")\nprint(2)\nlocal x = "WEBHOOK"\n'
        out, changed = filter_output(data)
        self.assertTrue(changed)
        self.assertEqual(out, b'print(1)\n\nprint(2)\n\n')

    def test_exact_token_redacted_without_identifier(self):
        out, changed = filter_output(b'print("abcdefghijkl")\nprint(1)', secrets=('abcdefghijkl',))
        self.assertEqual(out, b'\nprint(1)')
        self.assertTrue(changed)

    def test_short_token_does_not_remove_everything(self):
        self.assertEqual(filter_output(b'print(123)\n', secrets=('1',)), (b'print(123)\n', False))

    def test_binary_is_not_forwarded(self):
        self.assertEqual(filter_output(b'abc\x00def'), (None, True))
        self.assertEqual(filter_output(b'\xff'), (None, True))

    def test_loader_and_stellar_link_are_not_removed(self):
        data = b'loadstring(game:HttpGet("https://example.org/x"))()\nprint("Stellar result: https://trystellar.wtf/results/x.lua")\n'
        self.assertEqual(filter_output(data), (data, False))

    def test_crlf_preserved(self):
        self.assertEqual(filter_output(b'password=abc\r\nprint(1)\r\n'), (b'\r\nprint(1)\r\n', True))

import asyncio
import importlib.util
import os
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import AsyncMock, patch
from bot.config import Config
from bot.main import CatLogBot, register
from bot.runner import JobResult

class DeliveryFilterTests(unittest.IsolatedAsyncioTestCase):
    async def asyncSetUp(self):
        with patch.dict(os.environ, {'DISCORD_TOKEN': 'canarySecretValue'}):
            self.bot = CatLogBot(Config.from_env())
        register(self.bot)
        self.thinking = SimpleNamespace(delete=AsyncMock(), edit=AsyncMock())
        self.ctx = SimpleNamespace(
            author=SimpleNamespace(id=12345),
            message=SimpleNamespace(content='.l ```print(1)```', attachments=[], reference=None),
            reply=AsyncMock(return_value=self.thinking))

    async def asyncTearDown(self):
        await self.bot.close()

    async def test_modern_job_filters_sent_output_not_input(self):
        result = JobResult(True, 'finished', b'print(1)\nprint("canarySecretValue")\n', 'out.lua', [], 0.2)
        runner = AsyncMock(return_value=result)
        with patch('bot.main.engine_problem', return_value=''), patch('bot.main.run_job', runner):
            await self.bot.get_command('l').callback(self.ctx)
        self.assertEqual(runner.await_args.args[0], b'print(1)')
        msg = self.ctx.reply.await_args.kwargs
        self.assertIn('removed', msg['content'])
        self.assertNotIn(b'canarySecretValue', msg['files'][0].fp.read())

    async def test_zip_extra_and_recovered_are_filtered(self):
        main = SimpleNamespace(text='print(1)', name='main.lua')
        archive = SimpleNamespace(skipped=[], pick_main=lambda: main,
                                  extras=lambda entry: [('extra.lua', b'print("canarySecretValue")\nprint(2)')])
        result = JobResult(True, 'finished', b'print(1)', 'out.lua', [], 0.1)
        with patch('bot.main.engine_problem', return_value=''), \
             patch('bot.main._source_of', AsyncMock(return_value=(b'PKfake', 'archive.zip', ''))), \
             patch('bot.main.read_zip', return_value=archive), \
             patch('bot.main.run_job', AsyncMock(return_value=result)):
            await self.bot.get_command('l').callback(self.ctx)
        files = self.ctx.reply.await_args.kwargs['files']
        self.assertEqual(len(files), 2)
        self.assertNotIn(b'canarySecretValue', files[1].fp.read())

        self.ctx.reply.reset_mock()
        self.bot.cooldown.clear()
        result = JobResult(False, 'failed', None, '', [('x.txt', b'print("canarySecretValue")\nprint(3)'), ('x.bin', b'\xff')], 0.1)
        with patch('bot.main.engine_problem', return_value=''), patch('bot.main.run_job', AsyncMock(return_value=result)):
            await self.bot.get_command('l').callback(self.ctx)
        files = self.ctx.reply.await_args.kwargs['files']
        self.assertEqual(len(files), 1)
        self.assertNotIn(b'canarySecretValue', files[0].fp.read())

    async def test_get_filters_before_sending(self):
        self.ctx.message.content = '.get https://example.org/a.lua'
        fetched = SimpleNamespace(ok=True, data=b'print(1)\nprint("canarySecretValue")\n', url='https://example.org/a.lua')
        with patch('bot.main.fetch', AsyncMock(return_value=fetched)):
            await self.bot.get_command('get').callback(self.ctx)
        msg = self.ctx.reply.await_args.kwargs
        self.assertNotIn(b'canarySecretValue', msg['file'].fp.read())
        self.assertIn('removed', msg['embed'].footer.text)

    async def test_get_binary_not_forwarded(self):
        self.ctx.message.content = '.get https://example.org/a.lua'
        fetched = SimpleNamespace(ok=True, data=b'\xffabc', url='https://example.org/a.lua')
        with patch('bot.main.fetch', AsyncMock(return_value=fetched)):
            await self.bot.get_command('get').callback(self.ctx)
        msg = self.ctx.reply.await_args.kwargs
        self.assertNotIn('file', msg)
        self.assertIn('binary', msg['embed'].description)

    async def test_legacy_worker_filters_output(self):
        root = Path(__file__).resolve().parents[1]
        spec = importlib.util.spec_from_file_location('legacy_filter_test', root/'bot.py')
        legacy = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(legacy)
        msg = SimpleNamespace(author=SimpleNamespace(mention='<@1>'))
        job = {'message': msg, 'name': 'pasted.lua', 'att': None, 'url': None, 'engine': 'envlog', 'code': 'print(1)'}
        q = asyncio.Queue()
        await q.put(job)
        sent = []
        async def capture(*args, **kwargs):
            sent.append((kwargs.get('content'), kwargs['file'].fp.read()))
        def run(inp, out, engine):
            out.write_bytes(b'print(1)\nprint("canarySecretValue")\n')
            return True, None, 0.1, engine
        with patch.object(legacy, 'queue', q), patch.object(legacy, 'TOKEN', 'canarySecretValue'), \
             patch.object(legacy.bot, 'wait_until_ready', AsyncMock()), \
             patch.object(legacy, 'react', AsyncMock()), patch.object(legacy, 'unreact', AsyncMock()), \
             patch.object(legacy, 'safe_reply', capture), patch.object(legacy, '_dump_blocking', run):
            task = asyncio.create_task(legacy.worker())
            await asyncio.wait_for(q.join(), 10)
            task.cancel()
            with self.assertRaises(asyncio.CancelledError):
                await task
        self.assertEqual(len(sent), 1)
        self.assertIn('removed', sent[0][0])
        self.assertNotIn(b'canarySecretValue', sent[0][1])
