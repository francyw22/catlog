"""Bounded delivery overlap and lexical fast paths. No Discord or Lua execution."""
import ast
import asyncio
import io
import logging
from pathlib import Path
import tempfile
import types
import unittest
from unittest.mock import AsyncMock, Mock, patch
import os
import time

from catlog.delivery import prepare_delivery
from catlog.output import BANNER, prepare_output
from catlog.redact import strip_comments
from catlog.safe_io import read_regular

ROOT = Path(__file__).resolve().parents[1]


class CleaningTests(unittest.TestCase):
    def test_normal_output_is_comment_lexed_once(self):
        import catlog.redact as redact
        raw = b'local x="-- literal" -- comment\nprint(x)\n'
        with patch('catlog.redact.strip_comments', wraps=redact.strip_comments) as scan:
            result = prepare_output(raw)
        self.assertEqual(scan.call_count, 1)
        self.assertEqual(result, BANNER.encode()+b'\nlocal x="-- literal" \nprint(x)\n')

    def test_static_output_is_comment_lexed_once(self):
        import catlog.redact as redact
        with patch('catlog.redact.strip_comments', wraps=redact.strip_comments) as scan:
            result = prepare_output(b'print("x") -- c', 'static source recovered; unverified')
        self.assertEqual(scan.call_count, 1)
        self.assertIn(b'print("x")', result)

    def test_cleaning_failure_keeps_original_recovery_path(self):
        with patch('catlog.redact.clean_output', side_effect=ValueError()):
            self.assertEqual(prepare_output(b'print(1) -- c'), BANNER.encode()+b'\nprint(1) ')

    def test_quoted_escape_and_comment_markers(self):
        src = r'''local a="a\"--still literal";local b='b\'--still literal' -- removed'''
        self.assertEqual(strip_comments(src), src[:src.rindex(' -- removed')]+ ' ')

    def test_long_string_and_template_unchanged(self):
        for text in ('[==[-- not a comment]==]', '`text -- {"quoted"}`', '`{`nested {1}`} -- literal`'):
            with self.subTest(text=text):
                self.assertEqual(strip_comments('print('+text+') -- remove'), 'print('+text+') ')

    def test_token_separator_and_newlines_preserved(self):
        self.assertEqual(strip_comments('local--[==[hello\nworld]==]x=1\r\n-- final'), 'local \nx=1\r\n')

    def test_unterminated_quote_and_trailing_escape_preserved(self):
        for src in ('print("unfinished -- literal', 'print("trailing\\', "'unfinished\\'"):
            self.assertEqual(strip_comments(src), src)

    def test_plain_output_has_code_is_not_scanned_twice(self):
        from catlog import delivery
        with patch('catlog.delivery.payload_has_code', wraps=delivery.payload_has_code) as check:
            result = prepare_delivery(b'print(1)', ok=True)
        self.assertEqual(check.call_count, 1)
        self.assertIn(b'print(1)', result)


class PipelineTests(unittest.IsolatedAsyncioTestCase):
    def worker_namespace(self, root, queue, send, dump, fetch=None):
        tree = ast.parse((ROOT/'bot.py').read_text())
        worker = next(n for n in tree.body if isinstance(n, ast.AsyncFunctionDef) and n.name=='worker')
        ns = {'asyncio':asyncio, 'bot':types.SimpleNamespace(wait_until_ready=AsyncMock()),
              'queue':queue, 'time':time, 'os':os, 'ROOT':root,
              'fetch_source':fetch or AsyncMock(return_value='print(1)'), '_dump_blocking':dump,
              'prepare_delivery':prepare_delivery, 'read_regular':read_regular,
              'safe_reply':send, 'random_name':lambda _: 'result.lua', 'io':io,
              'discord':types.SimpleNamespace(File=lambda fh,filename:types.SimpleNamespace(data=fh.getvalue(),filename=filename)),
              'LOG':logging.getLogger('pipeline-test'),
              'react':AsyncMock(side_effect=AssertionError('reaction requested')),
              'unreact':AsyncMock(side_effect=AssertionError('reaction requested'))}
        exec(compile(ast.Module(body=[worker], type_ignores=[]),'worker-test','exec'),ns)
        return ns

    def jobs(self, count):
        queue = asyncio.Queue()
        for i in range(count):
            queue.put_nowait({'message':i, 'name':'input.lua'})
        return queue

    async def stop(self, task):
        task.cancel()
        await asyncio.gather(task, return_exceptions=True)

    async def test_next_compute_overlaps_upload_with_bounded_backpressure(self):
        loop=asyncio.get_running_loop()
        started,second_computed,release = asyncio.Event(),asyncio.Event(),asyncio.Event()
        computed=[]; uploads=[]; active=0; max_active=0
        def dump(inp,out,engine):
            computed.append(1)
            out.write_bytes(b'print(1)')
            if len(computed)==2: loop.call_soon_threadsafe(second_computed.set)
            return True,None,0,'envlog'
        async def send(message, **kwargs):
            nonlocal active,max_active
            active+=1;max_active=max(max_active,active)
            uploads.append(message)
            if message==0:
                started.set()
                await release.wait()
            active-=1
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);(root/'bot_tmp').mkdir();queue=self.jobs(3)
            ns=self.worker_namespace(root,queue,send,dump)
            task=asyncio.create_task(ns['worker']())
            try:
                await asyncio.wait_for(started.wait(),3)
                await asyncio.wait_for(second_computed.wait(),3)
                self.assertEqual(len(computed),2)
                self.assertEqual(uploads,[0])
                release.set()
                await asyncio.wait_for(queue.join(),3)
                self.assertEqual(uploads,[0,1,2])
                self.assertEqual(max_active,1)
                self.assertEqual(len(computed),3)
                self.assertEqual(list((root/'bot_tmp').iterdir()),[])
                ns['react'].assert_not_awaited();ns['unreact'].assert_not_awaited()
            finally:
                await self.stop(task)

    async def test_failed_upload_not_duplicated_and_next_job_delivered(self):
        def dump(inp,out,engine):
            out.write_bytes(b'print(1)');return True,None,0,'envlog'
        send=AsyncMock(side_effect=[RuntimeError('private error must not be sent'),None])
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);(root/'bot_tmp').mkdir();queue=self.jobs(2)
            ns=self.worker_namespace(root,queue,send,dump)
            task=asyncio.create_task(ns['worker']())
            try:
                await asyncio.wait_for(queue.join(),3)
                self.assertEqual(send.await_count,2)
                self.assertEqual([c.args[0] for c in send.await_args_list],[0,1])
            finally:
                await self.stop(task)

    async def test_bad_input_yields_one_safe_diagnostic_file(self):
        fetch=AsyncMock(side_effect=ValueError('/home/private secret'))
        send=AsyncMock()
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);(root/'bot_tmp').mkdir();queue=self.jobs(1)
            dump=Mock(side_effect=AssertionError('engine should not run'))
            ns=self.worker_namespace(root,queue,send,dump,fetch)
            task=asyncio.create_task(ns['worker']())
            try:
                await asyncio.wait_for(queue.join(),3)
                send.assert_awaited_once()
                result=send.call_args.kwargs['files'][0].data
                self.assertIn(b'-- catmio couldnt dump it fully by reason:',result)
                self.assertNotIn(b'private',result)
                dump.assert_not_called()
            finally:
                await self.stop(task)

    async def test_shutdown_cancels_upload_and_balances_queue(self):
        started=asyncio.Event()
        async def send(*args,**kwargs):
            started.set();await asyncio.Event().wait()
        def dump(inp,out,engine):
            out.write_bytes(b'print(1)');return True,None,0,'envlog'
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);(root/'bot_tmp').mkdir();queue=self.jobs(1)
            ns=self.worker_namespace(root,queue,send,dump)
            task=asyncio.create_task(ns['worker']())
            try:
                await asyncio.wait_for(started.wait(),3)
            finally:
                await self.stop(task)
            await asyncio.wait_for(queue.join(),1)
            self.assertEqual(list((root/'bot_tmp').iterdir()),[])

    async def test_enqueue_does_not_make_discord_status_requests(self):
        tree=ast.parse((ROOT/'bot.py').read_text())
        enqueue=next(n for n in tree.body if isinstance(n,ast.AsyncFunctionDef) and n.name=='enqueue')
        code=ast.get_source_segment((ROOT/'bot.py').read_text(),enqueue)
        self.assertNotIn('await react(',code)
        self.assertNotIn('delete_after',code)


if __name__=='__main__':
    unittest.main()
