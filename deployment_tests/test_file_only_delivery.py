"""Delivery-only regressions; no Discord login or Lua/native runtime execution."""
import ast
import asyncio
import io
import logging
import os
from pathlib import Path
import tempfile
import time
import types
import unittest
from unittest.mock import AsyncMock, Mock

ROOT=Path(__file__).resolve().parent.parent


class DeliveryTests(unittest.IsolatedAsyncioTestCase):
    async def exercise_worker(self, ok):
        source=ast.parse((ROOT/'bot.py').read_text())
        worker=next(n for n in source.body if isinstance(n,ast.AsyncFunctionDef)and n.name=='worker')
        class Finished(Exception):pass
        message=types.SimpleNamespace(author=types.SimpleNamespace(mention='unused'))
        queue=types.SimpleNamespace(get=AsyncMock(side_effect=[{'message':message,'name':'pasted.lua'},Finished()]),task_done=Mock())
        send=AsyncMock()
        def dump(_input,output,_engine):
            output.write_bytes(b'print("retained fixture")')
            return ok,'test failure'if not ok else None,0.1,'envlog'
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);(root/'bot_tmp').mkdir()
            ns={'asyncio':asyncio,'bot':types.SimpleNamespace(wait_until_ready=AsyncMock()),'queue':queue,'time':time,'os':os,'ROOT':root,'fetch_source':AsyncMock(return_value='print("fixture")'),'_dump_blocking':dump,'payload_has_code':lambda data:True,'prepare_output':lambda data,status:data,'brand_lua':lambda data:data,'format_trace':lambda data:data,'random_name':lambda name:'result.lua','io':io,'discord':types.SimpleNamespace(File=lambda fh,filename:types.SimpleNamespace(data=fh.getvalue(),filename=filename)),'safe_reply':send,'unreact':AsyncMock(),'react':AsyncMock(),'LOG':logging.getLogger('delivery-test')}
            exec(compile(ast.Module(body=[worker],type_ignores=[]),'worker-only','exec'),ns)
            with self.assertRaises(Finished):await ns['worker']()
            send.assert_awaited_once()
            self.assertIsNone(send.call_args.kwargs['content'])
            self.assertEqual(send.call_args.kwargs['file'].data,b'print("retained fixture")')
            self.assertEqual(list((root/'bot_tmp').iterdir()),[])

    async def test_partial_output_is_file_only(self):
        await self.exercise_worker(False)

    async def test_success_output_is_file_only(self):
        await self.exercise_worker(True)

    async def test_static_artifacts_are_file_only(self):
        source=ast.parse((ROOT/'bot/main.py').read_text())
        helper=next(n for n in source.body if isinstance(n,ast.AsyncFunctionDef)and n.name=='_send_static_artifacts')
        send=AsyncMock();ctx=types.SimpleNamespace(reply=send)
        ns={'io':io,'Path':Path,'protected_name':lambda name:False,'random_name':lambda name:name,'discord':types.SimpleNamespace(File=lambda fh,filename:types.SimpleNamespace(data=fh.getvalue(),filename=filename))}
        exec(compile(ast.Module(body=[helper],type_ignores=[]),'static-delivery-only','exec'),ns)
        await ns['_send_static_artifacts'](ctx,[('fixture.lua',b'return 1')])
        send.assert_awaited_once();self.assertIsNone(send.call_args.kwargs['content'])
        self.assertTrue(send.call_args.kwargs['file'].data.startswith(b'PK'))

    async def test_both_entrypoints_do_not_call_failure_message(self):
        for name in ['bot.py','bot/main.py']:
            tree=ast.parse((ROOT/name).read_text())
            calls=[n for n in ast.walk(tree)if isinstance(n,ast.Call)and isinstance(n.func,ast.Name)and n.func.id=='failure_message']
            self.assertEqual(calls,[])


if __name__=='__main__':unittest.main()
