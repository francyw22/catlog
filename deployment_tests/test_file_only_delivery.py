"""Delivery-only regressions; no Discord login or Lua/native runtime execution."""
import ast
from datetime import datetime
import asyncio
import io
import logging
import os
from pathlib import Path
import tempfile
import time
import types
import unittest
import zipfile
from unittest.mock import AsyncMock, Mock, patch
from catlog.delivery import prepare_delivery, FOOTER
from catlog.safe_io import read_regular

ROOT=Path(__file__).resolve().parent.parent


class DeliveryTests(unittest.IsolatedAsyncioTestCase):
    async def exercise_worker(self, ok, artifacts=False, trace=True):
        source=ast.parse((ROOT/'bot.py').read_text())
        worker=next(n for n in source.body if isinstance(n,ast.AsyncFunctionDef)and n.name=='worker')
        class Finished(Exception):pass
        message=types.SimpleNamespace(author=types.SimpleNamespace(mention='unused'))
        queue=types.SimpleNamespace(get=AsyncMock(side_effect=[{'message':message,'name':'pasted.lua'},Finished()]),task_done=Mock())
        send=AsyncMock()
        def dump(_input,output,_engine):
            if trace:
                output.write_bytes(b'print("retained fixture")')
            if artifacts:
                with zipfile.ZipFile(output.with_suffix('.artifacts.zip'),'w')as archive:
                    archive.writestr('stage_001.lua','return 1')
            return ok,'test failure'if not ok else None,0.1,'envlog'
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);(root/'bot_tmp').mkdir()
            ns={'asyncio':asyncio,'bot':types.SimpleNamespace(wait_until_ready=AsyncMock()),'queue':queue,'time':time,'os':os,'ROOT':root,'fetch_source':AsyncMock(return_value='print("fixture")'),'_dump_blocking':dump,'payload_has_code':lambda data:True,'prepare_delivery':prepare_delivery,'read_regular':read_regular,'prepare_output':lambda data,status:data,'brand_lua':lambda data:data,'format_trace':lambda data:data,'random_name':lambda name:name,'io':io,'discord':types.SimpleNamespace(File=lambda fh,filename:types.SimpleNamespace(data=fh.getvalue(),filename=filename),Embed=lambda **kw:types.SimpleNamespace(set_footer=lambda **kw:None),HTTPException=RuntimeError),'datetime':datetime,'TIMEOUT':300,'WARN':0,'BAD':0,'safe_reply':send,'unreact':AsyncMock(),'react':AsyncMock(),'LOG':logging.getLogger('delivery-test')}
            exec(compile(ast.Module(body=[worker],type_ignores=[]),'worker-only','exec'),ns)
            with patch('catlog.delivery.prepare_output',side_effect=lambda data,status:data):
                with self.assertRaises(Finished):await ns['worker']()
            send.assert_awaited_once()
            self.assertIsNone(send.call_args.kwargs['content'])
            self.assertNotIn('embed',send.call_args.kwargs)
            files=send.call_args.kwargs['files']
            self.assertEqual(len(files),1)
            self.assertTrue(files[0].filename.endswith('.lua'))
            if trace:
                self.assertTrue(files[0].data.startswith(b'print("retained fixture")'))
            if not ok or not trace:
                self.assertIn(FOOTER.encode(),files[0].data)
            else:
                self.assertEqual(files[0].data,b'print("retained fixture")')
            self.assertFalse(files[0].data.startswith(b'PK'))
            self.assertEqual(list((root/'bot_tmp').iterdir()),[])

    async def test_partial_output_is_file_only(self):
        await self.exercise_worker(False)

    async def test_success_output_is_file_only(self):
        await self.exercise_worker(True)

    async def test_partial_trace_and_stages_are_file_only(self):
        await self.exercise_worker(False, artifacts=True)

    async def test_stage_only_delivery_and_archive_cleanup(self):
        await self.exercise_worker(False, artifacts=True, trace=False)

    async def exercise_alternate(self, output=True, generic=False, same_message=False):
        tree=ast.parse((ROOT/'bot/main.py').read_text())
        register=next(n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name=='register')
        dump=next(n for n in register.body if isinstance(n,ast.AsyncFunctionDef) and n.name=='dump')
        dump.decorator_list=[]
        dump.args.args[0].annotation=None
        dump.returns=None
        thinking=types.SimpleNamespace(delete=AsyncMock(),edit=AsyncMock())
        send=AsyncMock(return_value=thinking)
        ctx=types.SimpleNamespace(message=types.SimpleNamespace(content='.l print(1)'),
                                  author=types.SimpleNamespace(id=123),reply=send)
        cfg=types.SimpleNamespace(job_timeout=5,max_output_bytes=1024)
        bot=types.SimpleNamespace(check_user=lambda _:None,busy=set(),sem=asyncio.Semaphore(1),
                                  cfg=cfg,cooldown={})
        payload=b'print("unchanged Lua result")' if output else None
        result=types.SimpleNamespace(output=payload,output_name='result.lua',recovered=[
            ('stage_001.lua',b'return 1'),('static_report.json',b'{}')],
            status='Generic static partial: test' if generic else 'fixture',ok=bool(output and not generic))
        def result_files(blob,name):
            return [types.SimpleNamespace(data=blob,filename=name)]
        ns={'DeliveryTimer':Mock(),'asyncio':asyncio,'time':time,'b':bot,'has_code':lambda _:True,
            '_attachment_of':lambda _:None,'find_url':lambda _:None,
            '_reserve_job':AsyncMock(return_value=True),
            '_source_of':AsyncMock(return_value=(b'print(1)','input.lua','')),
            'is_zip':lambda _:False,'select_engine':lambda _:'envlog',
            'engine_problem':lambda:None,'known_input':lambda _:False,'can_recover_without_runtime':lambda _:False,'run_job':AsyncMock(return_value=result),
            '_delivery_payload':lambda r:prepare_delivery(r.output,r.status,ok=r.ok),'protected_name':lambda _:False,
            '_result_embed':lambda *args:object(),'_result_files':result_files,
            '_send_archive_extras':AsyncMock(),
            'ui':types.SimpleNamespace(embed=lambda *args,**kw:object(),human_bytes=str)}
        ns['DeliveryTimer'].return_value.start.return_value.attach=AsyncMock(return_value=same_message)
        exec(compile(ast.Module(body=[dump],type_ignores=[]),'alternate-only','exec'),ns)
        with patch('catlog.delivery.prepare_output',side_effect=lambda data,status:data):
            await ns['dump'](ctx)
        attachments=[c.kwargs for c in send.await_args_list if 'files' in c.kwargs or 'file' in c.kwargs]
        if same_message:
            self.assertEqual(attachments, [])
            routed=ns['DeliveryTimer'].return_value.start.return_value.attach
            routed.assert_awaited_once()
            attachments=[{'content':None,'files':routed.call_args.args[0]}]
        self.assertEqual(len(attachments),1)
        self.assertIsNone(attachments[0]['content'])
        self.assertEqual(len(attachments[0]['files']),1)
        data=attachments[0]['files'][0].data
        if output and not generic:
            self.assertEqual(data,payload)
            self.assertNotIn(FOOTER.encode(),data)
        else:
            self.assertIn(FOOTER.encode(),data)
            self.assertNotIn(b'unchanged Lua result',data)
        self.assertEqual(attachments[0]['files'][0].filename,'result.lua')
        if same_message:
            send.assert_not_awaited()
        else:
            send.assert_awaited_once()
        thinking.delete.assert_not_awaited()
        thinking.edit.assert_not_awaited()
        self.assertEqual(bot.busy,set())
        ns['DeliveryTimer'].return_value.start.return_value.activate.assert_called_once()
        ns['DeliveryTimer'].return_value.start.return_value.finish_one.assert_called_once_with(True)

    async def test_alternate_routes_file_to_existing_counter(self):
        await self.exercise_alternate(same_message=True)

    async def test_alternate_keeps_lua_drops_additional_artifacts(self):
        await self.exercise_alternate()

    async def test_alternate_generic_keeps_lua_drops_zip(self):
        await self.exercise_alternate(generic=True)

    async def test_alternate_no_lua_does_not_substitute_other_files(self):
        await self.exercise_alternate(output=False)

    async def test_alternate_generic_no_lua_does_not_send_zip(self):
        await self.exercise_alternate(output=False,generic=True)

    async def test_output_archive_sender_removed(self):
        source=(ROOT/'bot/main.py').read_text()
        self.assertNotIn('_send_static_artifacts',source)
        self.assertNotIn('recovered_artifacts.zip',source)

    async def test_both_entrypoints_do_not_call_failure_message(self):
        for name in ['bot.py','bot/main.py']:
            tree=ast.parse((ROOT/name).read_text())
            calls=[n for n in ast.walk(tree)if isinstance(n,ast.Call)and isinstance(n.func,ast.Name)and n.func.id=='failure_message']
            self.assertEqual(calls,[])


if __name__=='__main__':unittest.main()
