"""Linear-loader tests with mocked HTTPS; no network, uploads, or native code."""
import asyncio
import hashlib
import json
import os
from pathlib import Path
import tempfile
import router
from dataclasses import replace
import unittest
from unittest.mock import AsyncMock, patch

from catlog.public_chain import resolve
from catlog.script_http import ScriptHTTPBroker
from catlog.delivery import prepare_delivery
from catlog import recovery
from bot import runner

SOURCE=b'loadstring(game:HttpGet("https://example.com/a"))()'


def reply(body):
    return {'Success':True,'Body':body,'StatusCode':200}


class ChainTests(unittest.IsolatedAsyncioTestCase):
    async def resolve(self, replies, source=SOURCE, **kw):
        with patch.object(ScriptHTTPBroker,'perform',AsyncMock(side_effect=replies)) as fetch:
            result=await resolve(source,timeout=5,max_output=4096,http_enabled=True,**kw)
        return result,fetch

    async def test_plain_static_stage_not_claimed_complete(self):
        result,fetch=await self.resolve([reply('print("stage")')])
        self.assertEqual(result.output,b'print("stage")')
        self.assertFalse(result.ok)
        self.assertFalse(result.metadata['payload_executed'])
        self.assertEqual(result.metadata['requests'],1)
        fetch.assert_awaited_once_with({'Url':'https://example.com/a','Method':'GET'})

    async def test_two_http_stages(self):
        result,fetch=await self.resolve([reply('loadstring(game:HttpGet("https://example.com/b"))()'),reply('print("final")')])
        self.assertEqual(result.output,b'print("final")')
        self.assertEqual(fetch.await_count,2)

    async def test_literal_wrapper_before_http(self):
        wrapped=b'loadstring([=['+SOURCE+b']=])()'
        result,fetch=await self.resolve([reply('return 42')],source=wrapped)
        self.assertEqual(result.output,b'return 42')
        self.assertEqual(fetch.await_count,1)

    async def test_literal_encoded_stage_after_http(self):
        result,_=await self.resolve([reply('loadstring(table.concat({"print","(1)"}))()')])
        self.assertEqual(result.output,b'print(1)')

    async def test_cycle_detected_by_body(self):
        result,fetch=await self.resolve([reply(SOURCE.decode())])
        self.assertIn('cycle',result.status)
        self.assertIsNone(result.output)
        self.assertEqual(fetch.await_count,1)

    async def test_cycle_detected_by_url(self):
        result,fetch=await self.resolve([reply('return loadstring(game:HttpGet("https://example.com/a"))()')])
        self.assertIn('cycle',result.status)
        self.assertEqual(fetch.await_count,1)

    async def test_depth_budget(self):
        replies=[reply('loadstring(game:HttpGet("https://example.com/'+str(i)+'"))()')for i in range(4)]
        result,fetch=await self.resolve(replies)
        self.assertIn('depth limit',result.status)
        self.assertEqual(fetch.await_count,4)

    async def test_html_never_delivered_as_lua(self):
        result,_=await self.resolve([reply('<html>PRIVATE_RESPONSE</html>')])
        self.assertIsNone(result.output)
        self.assertIn('not Lua',result.status)

    async def test_public_config_is_processed_without_product_specific_filter(self):
        stub='local _LP_CONFIG={SCRIPT_ID="fixture",RUNNER_KEY_PROMPT="1",RUNNER_KEY="DUMMY_PUBLIC_CONFIG"};print("stub")'
        result,fetch=await self.resolve([reply(stub)],fallback=b'print("older source")')
        self.assertEqual(result.output,stub.encode())
        self.assertFalse(result.ok)
        self.assertIn('static source recovered;',result.status)
        self.assertNotIn('key verification',result.status)
        delivered=prepare_delivery(result.output,result.status,ok=False)
        self.assertIn(b'_LP_CONFIG',delivered)
        self.assertIn(b'completeness were not verified',delivered)
        self.assertEqual(fetch.await_count,1)

    async def test_key_flow_url_is_source_data_not_a_request_instruction(self):
        stub='local _LP_CONFIG={SCRIPT_ID="x",KEY_FLOW_URL="https://example.com/key"}'
        result,fetch=await self.resolve([reply(stub)])
        self.assertEqual(result.output,stub.encode())
        self.assertFalse(result.ok)
        self.assertEqual(fetch.await_count,1)

    async def test_comment_mentioning_keys_keeps_original_source(self):
        raw='-- key verification\nprint(1)'
        result,_=await self.resolve([reply(raw)])
        self.assertEqual(result.output,raw.encode())

    async def test_http_off_never_fetches(self):
        with patch.object(ScriptHTTPBroker,'perform',AsyncMock())as fetch:
            result=await resolve(SOURCE,timeout=5,max_output=4096,http_enabled=False)
        fetch.assert_not_awaited()
        self.assertIn('HTTP disabled',result.status)

    async def test_failed_fetch_retains_partial(self):
        result,_=await self.resolve([{'Success':False,'StatusMessage':'PRIVATE_DIAGNOSTIC'}],fallback=b'print(1)')
        self.assertEqual(result.output,b'print(1)')
        self.assertNotIn('PRIVATE_DIAGNOSTIC',result.status)

    async def test_obfuscated_stage_not_presented_as_source(self):
        result,_=await self.resolve([reply('-- protected using AntiLua Obfuscator\nreturn(function()end)()')])
        self.assertIsNone(result.output)
        self.assertIn('still obfuscated',result.status)

    async def test_output_budget_checked(self):
        result,_=await self.resolve([reply('print("'+'a'*5000+'")')])
        self.assertIsNone(result.output)
        self.assertIn('size limit',result.status)

    async def test_cancel_propagates(self):
        with patch.object(ScriptHTTPBroker,'perform',AsyncMock(side_effect=asyncio.CancelledError)):
            with self.assertRaises(asyncio.CancelledError):
                await resolve(SOURCE,timeout=5,max_output=4096,http_enabled=True)

    async def test_fetch_exception_does_not_lose_previous_code(self):
        with patch.object(ScriptHTTPBroker,'perform',AsyncMock(side_effect=OSError('PRIVATE_PATH'))):
            result=await resolve(SOURCE,timeout=5,max_output=4096,http_enabled=True,fallback=b'print(1)')
        self.assertEqual(result.output,b'print(1)')
        self.assertNotIn('PRIVATE_PATH',result.status)

    async def test_static_source_delivery_does_not_run_trace_rewriter(self):
        from catlog.output import prepare_output
        raw=b'local x=1; print(x)'
        with patch('catlog.redact.clean_output',side_effect=AssertionError('rewriting source')), \
                patch('catlog.output.brand_lua',side_effect=lambda value:value):
            self.assertEqual(prepare_output(raw,'static source recovered; unverified'),raw)

    async def test_unrelated_source_does_not_fetch(self):
        result,fetch=await self.resolve([],source=b'print("plain")')
        self.assertIsNone(result)
        fetch.assert_not_awaited()

    async def test_plain_json_not_presented_as_lua(self):
        result,_=await self.resolve([reply('{"ok":false,"message":"not a script"}')])
        self.assertIsNone(result.output)


class ChainRoutingTests(unittest.IsolatedAsyncioTestCase):
    async def test_public_path_never_starts_runtime(self):
        with patch.dict(os.environ,{'CATLOG_HTTP':'on'}), \
                patch.object(ScriptHTTPBroker,'perform',AsyncMock(return_value=reply('print(1)'))), \
                patch.object(runner,'_run_job',AsyncMock(side_effect=AssertionError('unexpected Lua execution')))as execute:
            result=await runner.run_job(SOURCE)
        execute.assert_not_awaited()
        self.assertEqual(result.output,b'print(1)')
        self.assertFalse(result.ok)

    async def test_sync_http_preflight_does_not_require_lune(self):
        with tempfile.TemporaryDirectory()as tmp:
            source,output=Path(tmp)/'input.lua',Path(tmp)/'result.lua'
            source.write_bytes(SOURCE)
            report={'ok':False,'status':'HTTP disabled; the next stage was not recovered','seconds':0.01,'has_output':False}
            with patch.object(router,'LUNE','/missing/runtime'), \
                    patch.object(router,'_spawn',return_value=(0,'CATLOG_JOB_RESULT '+json.dumps(report)))as spawn:
                ok,reason,_,_=router.run(source,output)
            self.assertFalse(ok)
            self.assertIn('HTTP disabled',reason)
            spawn.assert_called_once()

    async def test_sync_literal_wrapped_http_loader_reaches_shared_worker(self):
        with tempfile.TemporaryDirectory()as tmp:
            source,output=Path(tmp)/'input.lua',Path(tmp)/'result.lua'
            source.write_bytes(b'loadstring([=['+SOURCE+b']=])()')
            report={'ok':False,'status':'static source recovered; unverified','seconds':0.01,'has_output':True}
            with patch.dict(os.environ,{'CATLOG_HTTP':'on'}),patch.object(router,'LUNE','/missing/runtime'), \
                    patch.object(router,'_spawn',return_value=(0,'CATLOG_JOB_RESULT '+json.dumps(report)))as spawn:
                ok,reason,_,_=router.run(source,output)
            self.assertFalse(ok)
            self.assertIn('static source recovered;',reason)
            spawn.assert_called_once()

    async def test_generic_override_never_fetches(self):
        expected=runner.JobResult(False,'fixture',None,'',[],0)
        with patch.dict(os.environ,{'CATLOG_HTTP':'on'}),patch.object(ScriptHTTPBroker,'perform',AsyncMock())as fetch, \
                patch.object(runner,'_run_job',AsyncMock(return_value=expected)):
            result=await runner.run_job(SOURCE,engine='generic')
        fetch.assert_not_awaited()
        self.assertIs(result,expected)

    async def test_audited_dispatcher_refreshes_only_authenticated_public_url(self):
        source=b'-- synthetic original-loader fixture'
        profile=replace(recovery.PROFILES[2],inputs=frozenset({hashlib.sha256(source).hexdigest()}))
        # Match the real public-loader metadata without changing runtime profile hashes.
        original=recovery.recover_source
        def recover(data,**kw):
            result=original(data,**kw)
            if result and data==source:
                result.metadata['public_loader_url']='https://example.com/live-dispatcher'
            return result
        with patch.object(recovery,'PROFILES',(profile,)),patch.object(recovery,'recover_source',side_effect=recover), \
                patch.dict(os.environ,{'CATLOG_HTTP':'on'}), \
                patch.object(ScriptHTTPBroker,'perform',AsyncMock(return_value=reply('print("CURRENT")')))as fetch, \
                patch.object(runner,'_run_job',AsyncMock(side_effect=AssertionError('unexpected native runtime'))):
            result=await runner.run_job(source)
        self.assertEqual(result.output,b'print("CURRENT")')
        fetch.assert_awaited_once_with({'Url':'https://example.com/live-dispatcher','Method':'GET'})


if __name__=='__main__':
    unittest.main()
