"""Counter regressions. No network, Discord login, or Lua execution."""
import asyncio
import ast
from pathlib import Path
import types
import unittest
from unittest.mock import AsyncMock, Mock, patch

from bot import timing


class CounterTests(unittest.TestCase):
    def setUp(self):
        timing._SAMPLES.clear()

    def test_no_history_uses_labeled_initial_heuristic(self):
        with patch.object(timing.time, 'monotonic', return_value=100):
            counter=timing.DeliveryTimer(None)
        with patch.object(timing.time, 'monotonic', return_value=112):
            self.assertEqual(counter.text(), '⏱ Elapsed: 00:12 · Estimated remaining: ~00:18')

    def test_countdown_uses_duration_history(self):
        timing._SAMPLES.extend([10,20,30])
        with patch.object(timing.time, 'monotonic', return_value=100):
            counter=timing.DeliveryTimer(None, jobs=2, ahead=1)
        with patch.object(timing.time, 'monotonic', return_value=112):
            self.assertIn('~00:48',counter.text())
            counter.activate()
        with patch.object(timing.time, 'monotonic', return_value=122):
            self.assertIn('~00:30',counter.text())

    def test_overrun_keeps_numeric_approximation_not_false_zero(self):
        timing._SAMPLES.append(5)
        with patch.object(timing.time, 'monotonic', return_value=0):
            counter=timing.DeliveryTimer(None)
        with patch.object(timing.time, 'monotonic', return_value=20):
            self.assertIn('~00:05',counter.text())
            self.assertNotIn('~00:00',counter.text())

    def test_group_completes_only_after_all_files(self):
        with patch.object(timing.time, 'monotonic', return_value=10):
            counter=timing.DeliveryTimer(None,jobs=2)
            counter.activate()
        with patch.object(timing.time, 'monotonic', return_value=20):
            counter.finish_one()
            self.assertIsNone(counter.ended)
            counter.finish_one()
        with patch.object(timing.time, 'monotonic', return_value=30):
            self.assertEqual(counter.text(),'⏱ Elapsed: 00:10 · Estimated remaining: 00:00')
        self.assertEqual(list(timing._SAMPLES),[5])
        counter.finish_one()
        self.assertEqual(list(timing._SAMPLES),[5])

    def test_failed_upload_not_reported_as_delivery(self):
        counter=timing.DeliveryTimer(None)
        counter.activate()
        counter.finish_one(False)
        self.assertIn('Unavailable',counter.text())
        self.assertFalse(timing._SAMPLES)

    def test_samples_bounded_and_anonymous(self):
        for _ in range(40):
            counter=timing.DeliveryTimer(None)
            counter.activate();counter.finish_one()
        self.assertEqual(len(timing._SAMPLES),32)
        self.assertTrue(all(isinstance(x,float) for x in timing._SAMPLES))

    def test_counter_has_no_phase_field(self):
        counter=timing.DeliveryTimer(None)
        self.assertEqual(counter.text().count(' · '),1)
        self.assertNotIn('fase',counter.text().lower())


class AsyncCounterTests(unittest.IsolatedAsyncioTestCase):
    async def asyncSetUp(self):
        timing._SAMPLES.clear()

    async def asyncTearDown(self):
        tasks=list(timing._TASKS)
        for task in tasks:task.cancel()
        await asyncio.gather(*tasks,return_exceptions=True)
        timing._TASKS.clear()

    async def test_slow_status_request_never_blocks_caller(self):
        event=asyncio.Event()
        async def slow(text):
            await event.wait()
        counter=timing.DeliveryTimer(slow,request_timeout=0.05).start()
        counter.activate();counter.finish_one()
        self.assertIsNotNone(counter.ended)
        await asyncio.wait_for(asyncio.gather(*list(timing._TASKS)),1)

    async def test_final_edit_zero_only_after_delivery(self):
        called=asyncio.Event()
        message=types.SimpleNamespace(edit=AsyncMock())
        async def send(text):
            called.set();return message
        counter=timing.DeliveryTimer(send,interval=0.05).start()
        counter.activate()
        await asyncio.wait_for(called.wait(),1)
        counter.finish_one()
        await asyncio.wait_for(asyncio.gather(*list(timing._TASKS)),1)
        self.assertTrue(message.edit.call_args.kwargs['content'].endswith('00:00'))

    async def test_deleted_status_does_not_retry_dump_or_send(self):
        message=types.SimpleNamespace(edit=AsyncMock(side_effect=RuntimeError('deleted')))
        send=AsyncMock(return_value=message)
        counter=timing.DeliveryTimer(send,interval=0.05).start()
        await asyncio.wait_for(asyncio.gather(*list(timing._TASKS)),1)
        send.assert_awaited_once()
        counter.finish_one()

    async def test_finish_during_edit_gets_correct_final_text(self):
        editing,release=asyncio.Event(),asyncio.Event()
        calls=[]
        async def edit(**kw):
            calls.append(kw['content'])
            if len(calls)==1:
                editing.set();await release.wait()
        send=AsyncMock(return_value=types.SimpleNamespace(edit=edit))
        counter=timing.DeliveryTimer(send,interval=0.05).start()
        counter.activate()
        await asyncio.wait_for(editing.wait(),1)
        counter.finish_one();release.set()
        await asyncio.wait_for(asyncio.gather(*list(timing._TASKS)),1)
        self.assertEqual(len(calls),2)
        self.assertTrue(calls[-1].endswith('00:00'))

    async def test_worker_marks_delivery_only_after_upload_returns(self):
        import tempfile
        from test_discord_latency import PipelineTests
        helper=PipelineTests()
        for succeeds in (True,False):
            with self.subTest(succeeds=succeeds), tempfile.TemporaryDirectory() as tmp:
                root=Path(tmp);(root/'bot_tmp').mkdir()
                queue=helper.jobs(1)
                timer=Mock()
                timer.attach=AsyncMock(return_value=False)
                queue._queue[0]['timer']=timer
                started,release=asyncio.Event(),asyncio.Event()
                async def send(*args,**kwargs):
                    started.set();await release.wait()
                    if not succeeds:raise RuntimeError('upload failed')
                def dump(inp,out,engine):
                    out.write_bytes(b'print(1)');return True,None,0,'envlog'
                ns=helper.worker_namespace(root,queue,send,dump)
                task=asyncio.create_task(ns['worker']())
                try:
                    await asyncio.wait_for(started.wait(),2)
                    timer.activate.assert_called_once()
                    timer.finish_one.assert_not_called()
                    release.set()
                    await asyncio.wait_for(queue.join(),2)
                    timer.finish_one.assert_called_once_with(succeeds)
                finally:
                    await helper.stop(task)

    async def test_enqueue_schedules_counter_without_awaiting_network(self):
        root=Path(__file__).resolve().parents[1]
        tree=ast.parse((root/'bot.py').read_text())
        enqueue=next(x for x in tree.body if isinstance(x,ast.AsyncFunctionDef)and x.name=='enqueue')
        queue=asyncio.Queue(maxsize=128)
        send=AsyncMock()
        timer=Mock()
        timer.start.return_value=timer
        factory=Mock(return_value=timer)
        ns={'queue':queue,'DeliveryTimer':factory,'daylimit':types.SimpleNamespace(reserve=lambda *a:True),
            'safe_reply':send}
        exec(compile(ast.Module(body=[enqueue],type_ignores=[]),'enqueue-test','exec'),ns)
        msg=types.SimpleNamespace(author=types.SimpleNamespace(id=1))
        await ns['enqueue'](msg,[{'name':'x.lua'}],None)
        self.assertIs((await queue.get())['timer'],timer)
        send.assert_not_awaited()
        timer.start.assert_called_once()


if __name__=='__main__':
    unittest.main()
