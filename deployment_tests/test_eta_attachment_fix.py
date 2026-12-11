"""Same-message output, numeric ETA and honest dispatcher diagnosis."""
import asyncio
import os
from pathlib import Path
import tempfile
import types
import unittest
from unittest.mock import AsyncMock, Mock, patch

from bot import timing
from catlog.delivery import prepare_delivery
from catlog.public_chain import resolve
from catlog.script_http import ScriptHTTPBroker


class Message:
    def __init__(self):
        self.attachments=[]
        self.edits=[]
        self.error=None

    async def edit(self, **kw):
        self.edits.append(kw)
        if self.error is not None:
            raise self.error
        if 'attachments' in kw:
            self.attachments=list(kw['attachments'])
        return self


class AttachmentCounterTests(unittest.IsolatedAsyncioTestCase):
    async def asyncSetUp(self):
        timing._SAMPLES.clear()

    async def asyncTearDown(self):
        tasks=list(timing._TASKS)
        for task in tasks:task.cancel()
        await asyncio.gather(*tasks,return_exceptions=True)
        timing._TASKS.clear()

    async def counter(self, message=None):
        message=message or Message()
        send=AsyncMock(return_value=message)
        counter=timing.DeliveryTimer(send,interval=0.05).start()
        await asyncio.wait_for(counter._ready.wait(),1)
        return counter,message,send

    async def test_file_edits_original_message_no_new_reply(self):
        timer,message,send=await self.counter()
        timer.activate()
        self.assertTrue(await timer.attach([b'print(1)']))
        timer.finish_one()
        await asyncio.wait_for(asyncio.gather(*list(timing._TASKS)),1)
        send.assert_awaited_once()
        self.assertEqual(message.attachments,[b'print(1)'])
        self.assertTrue(message.edits[-1]['content'].endswith('00:00'))
        self.assertTrue(any('attachments' in edit for edit in message.edits))

    async def test_previous_attachments_are_retained(self):
        timer,message,_=await self.counter()
        await timer.attach([b'first'])
        await timer.attach([b'second'])
        self.assertEqual(message.attachments,[b'first',b'second'])

    async def test_counter_send_failure_allows_file_fallback(self):
        send=AsyncMock(side_effect=RuntimeError('no permission'))
        timer=timing.DeliveryTimer(send).start()
        self.assertFalse(await timer.attach([b'output']))
        send.assert_awaited_once()

    async def test_deleted_counter_does_not_repeat_attachment_upload(self):
        timer,message,_=await self.counter()
        class Missing(Exception):code=10008
        message.error=Missing()
        with self.assertRaises(Missing):
            await timer.attach([b'output'])

    async def test_uncertain_upload_not_retried(self):
        timer,message,_=await self.counter()
        message.error=RuntimeError('response lost')
        with self.assertRaises(RuntimeError):
            await timer.attach([b'output'])
        self.assertEqual(len(message.edits),1)

    async def test_attachment_limit_is_bounded(self):
        timer,message,_=await self.counter()
        self.assertTrue(await timer.attach([b'file']*10))
        self.assertFalse(await timer.attach([b'overflow']))
        self.assertEqual(len(message.attachments),10)

    async def test_legacy_worker_edits_counter_not_new_result_reply(self):
        from test_discord_latency import PipelineTests
        helper=PipelineTests()
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);(root/'bot_tmp').mkdir()
            queue=helper.jobs(1)
            timer,message,send=await self.counter()
            queue._queue[0]['timer']=timer
            def dump(inp,out,engine):
                out.write_bytes(b'print("retained")');return True,None,0,'envlog'
            extra_reply=AsyncMock()
            ns=helper.worker_namespace(root,queue,extra_reply,dump)
            task=asyncio.create_task(ns['worker']())
            try:
                await asyncio.wait_for(queue.join(),2)
                await asyncio.wait_for(asyncio.gather(*list(timing._TASKS)),1)
                extra_reply.assert_not_awaited()
                send.assert_awaited_once()
                self.assertEqual(len(message.attachments),1)
                self.assertIn(b'print("retained")',message.attachments[0].data)
            finally:
                await helper.stop(task)

    async def test_engine_exception_is_not_mislabeled_download_failure(self):
        from test_discord_latency import PipelineTests
        helper=PipelineTests()
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);(root/'bot_tmp').mkdir()
            queue=helper.jobs(1);send=AsyncMock()
            dump=Mock(side_effect=RuntimeError('/private/secret must not leak'))
            ns=helper.worker_namespace(root,queue,send,dump)
            task=asyncio.create_task(ns['worker']())
            try:
                await asyncio.wait_for(queue.join(),2)
                output=send.call_args.kwargs['files'][0].data
                self.assertIn(b'job processing failed before an engine result',output)
                self.assertNotIn(b'could not be read or downloaded',output)
                self.assertNotIn(b'private',output)
            finally:
                await helper.stop(task)

    async def test_static_dispatcher_reason_is_preserved(self):
        root=Path(__file__).resolve().parents[1]
        body=(root/'catlog/recovery/payloads/brnl-dispatcher.lua').read_text()
        with patch.object(ScriptHTTPBroker,'perform',AsyncMock(return_value={'Success':True,'Body':body})):
            result=await resolve(b'loadstring(game:HttpGet("https://example.com/a"))()',
                                 timeout=5,max_output=4194304,http_enabled=True)
        self.assertFalse(result.ok)
        self.assertIn('dispatcher only',result.status)
        delivered=prepare_delivery(result.output,result.status,ok=result.ok)
        self.assertIn(b'local scripts',delivered)
        self.assertTrue(delivered.rstrip().endswith(b'only the dispatcher was recovered; the final game payload was not recovered'))


class NumericEtaTests(unittest.TestCase):
    def setUp(self):timing._SAMPLES.clear()

    def test_configured_cold_start_estimate_is_numeric(self):
        with patch.dict(os.environ,{'CATLOG_ETA_SECONDS':'45'}),patch.object(timing.time,'monotonic',return_value=0):
            counter=timing.DeliveryTimer(None)
        with patch.object(timing.time,'monotonic',return_value=10):
            self.assertIn('~00:35',counter.text())

    def test_invalid_estimate_configuration_falls_back(self):
        for value in ('bad','nan','inf','-100','999999'):
            with self.subTest(value=value),patch.dict(os.environ,{'CATLOG_ETA_SECONDS':value}):
                counter=timing.DeliveryTimer(None)
                self.assertGreaterEqual(counter.estimate,5)
                self.assertLessEqual(counter.estimate,1800)

    def test_overrun_stays_numeric_and_never_announces_delivery(self):
        with patch.object(timing.time,'monotonic',return_value=0):
            counter=timing.DeliveryTimer(None)
        with patch.object(timing.time,'monotonic',return_value=120):
            text=counter.text()
        self.assertIn('Estimated remaining: ~',text)
        self.assertNotIn('Calculating',text)
        self.assertNotIn('~00:00',text)
        self.assertIsNone(counter.ended)


if __name__=='__main__':unittest.main()
