"""Network policy/delivery tests. No uploaded or remote Lua is executed."""
import asyncio
import importlib.util
import json
import os
from pathlib import Path
import time
import types
import unittest
from unittest.mock import AsyncMock, patch

import aiohttp
from catlog.script_http import ScriptHTTPBroker
from bot import fetch as fetcher
from catlog.output import failure_message
from catlog.process_policy import child_environment

ROOT=Path(__file__).resolve().parent.parent
spec=importlib.util.spec_from_file_location('https_helper',ROOT/'wispbyte.py')
helper=importlib.util.module_from_spec(spec);spec.loader.exec_module(helper)


class DeliveryTests(unittest.TestCase):
    def test_partial_is_concise_but_not_success(self):
        self.assertEqual(failure_message('failed'),'Resultado parcial adjunto.')
        self.assertEqual(failure_message('Generic static partial: extracted literals'),'Candidatos estáticos adjuntos.')

    def test_on_by_default_and_explicit_off_respected(self):
        self.assertEqual(helper.configure_environment({})['CATLOG_HTTP'],'on')
        self.assertEqual(helper.configure_environment({'CATLOG_HTTP':'off'})['CATLOG_HTTP'],'off')

    def test_private_file_can_enable_http(self):
        import tempfile
        with tempfile.TemporaryDirectory() as tmp,patch.object(helper,'ROOT',Path(tmp)),patch.dict(os.environ,{},clear=True):
            (Path(tmp)/'.env').write_text('CATLOG_HTTP=on\nCATLOG_FETCH_ALLOW=example.com\n')
            helper.load_file_settings()
            self.assertEqual(os.environ['CATLOG_HTTP'],'on')
            self.assertEqual(os.environ['CATLOG_FETCH_ALLOW'],'example.com')

    def test_fetch_controls_survive_bridge_without_credentials(self):
        with patch.dict(os.environ,{'CATLOG_HTTP':'on','CATLOG_FETCH_ALLOW':'example.com','CATLOG_FETCH':'on','DISCORD_TOKEN':'DUMMY_SECRET'},clear=True):
            env=child_environment(60)
        self.assertEqual(env['CATLOG_HTTP'],'on')
        self.assertEqual(env['CATLOG_FETCH_ALLOW'],'example.com')
        self.assertNotIn('DISCORD_TOKEN',env)

    def test_no_direct_script_url_network_branches(self):
        s=(ROOT/'main.luau').read_text()
        self.assertNotIn('return net.request(',s)
        self.assertEqual(s.count('_require("@lune/net").request('),1)
        self.assertIn('request({url=broker, method="POST"',s)
        self.assertIn('HTTPS broker unavailable',s)


class BrokerTests(unittest.IsolatedAsyncioTestCase):
    async def test_download_uses_validating_fetcher(self):
        b=ScriptHTTPBroker(30)
        response=types.SimpleNamespace(ok=True,data=b'print("fixture")',status=200)
        with patch('catlog.script_http.fetch',new=AsyncMock(return_value=response)) as fetch:
            result=await b.perform({'Url':'https://example.com/script.lua','Headers':{'Authorization':'DUMMY_NOT_FORWARDED'}})
            self.assertTrue(result['Success']);self.assertEqual(result['Body'],'print("fixture")')
            self.assertEqual(fetch.call_args.kwargs['https_only'],True)
            self.assertNotIn('headers',fetch.call_args.kwargs)
            self.assertEqual(b.total,len(response.data))

    async def test_non_https_and_nonstandard_port_blocked(self):
        with patch('catlog.script_http.fetch',new=AsyncMock()) as fetch:
            for url in ['http://example.com/a','https://example.com:8443/a','file:///etc/passwd','https://example.com:bad/a']:
                with self.subTest(url=url):self.assertFalse((await ScriptHTTPBroker().perform({'Url':url}))['Success'])
            fetch.assert_not_called()

    async def test_post_and_body_blocked(self):
        with patch('catlog.script_http.fetch',new=AsyncMock()) as fetch:
            for opts in [{'Method':'POST'},{'Method':'DELETE'},{'Body':'DUMMY'}]:
                opts['Url']='https://example.com/a'
                self.assertFalse((await ScriptHTTPBroker().perform(opts))['Success'])
            fetch.assert_not_called()

    async def test_invalid_inputs(self):
        for opts in [None,[],{}, {'Url':17},{'Url':'https://example.com','Method':False},{'Url':'https://'+('x'*5000)}]:
            self.assertFalse((await ScriptHTTPBroker().perform(opts))['Success'])

    async def test_private_addresses_blocked_before_dns_or_socket(self):
        with patch.dict(os.environ,{},clear=True),patch.object(fetcher,'_resolve',new=AsyncMock()) as resolve:
            for url in ['https://127.0.0.1/','https://169.254.169.254/','https://[::1]/','https://localhost/']:
                result=await ScriptHTTPBroker().perform({'Url':url})
                self.assertFalse(result['Success'])
            resolve.assert_not_called()

    async def test_allowlist_enforced(self):
        with patch.dict(os.environ,{'CATLOG_FETCH_ALLOW':'example.com'},clear=True),patch.object(fetcher,'_resolve',new=AsyncMock()) as resolve:
            result=await ScriptHTTPBroker().perform({'Url':'https://not-allowed.example/a'})
            self.assertFalse(result['Success']);resolve.assert_not_called()

    async def test_request_budget(self):
        b=ScriptHTTPBroker();b.requests=b.MAX_REQUESTS
        with patch('catlog.script_http.fetch',new=AsyncMock()) as fetch:
            self.assertFalse((await b.perform({'Url':'https://example.com/a'}))['Success']);fetch.assert_not_called()

    async def test_total_byte_budget(self):
        b=ScriptHTTPBroker();b.total=b.MAX_TOTAL
        with patch('catlog.script_http.fetch',new=AsyncMock()) as fetch:
            self.assertFalse((await b.perform({'Url':'https://example.com/a'}))['Success']);fetch.assert_not_called()

    async def test_time_budget(self):
        b=ScriptHTTPBroker();b.deadline=time.monotonic()-1
        with patch('catlog.script_http.fetch',new=AsyncMock()) as fetch:
            self.assertFalse((await b.perform({'Url':'https://example.com/a'}))['Success']);fetch.assert_not_called()

    async def test_timeout_fails_closed(self):
        with patch('catlog.script_http.fetch',new=AsyncMock(side_effect=asyncio.TimeoutError)):
            self.assertFalse((await ScriptHTTPBroker().perform({'Url':'https://example.com/a'}))['Success'])

    async def test_non_text_payload_not_returned(self):
        with patch('catlog.script_http.fetch',new=AsyncMock(return_value=types.SimpleNamespace(ok=True,data=b'\xff\xfe',status=200))):
            self.assertFalse((await ScriptHTTPBroker().perform({'Url':'https://example.com/a'}))['Success'])

    async def test_loopback_broker_auth_lifecycle(self):
        b=await ScriptHTTPBroker().start()
        try:
            async with aiohttp.ClientSession(trust_env=False) as session:
                async with session.post(b.url,json={'Url':'https://example.com/a'}) as r:
                    self.assertEqual(r.status,403)
                with patch.object(b,'perform',new=AsyncMock(return_value=b.response(body='fixed fixture',status=200,success=True))):
                    async with session.post(b.url,json={'Url':'https://example.com/a'},headers={'X-Catlog-Job':b.token}) as r:
                        self.assertEqual(r.status,200);self.assertTrue((await r.json())['Success'])
        finally:await b.close()
        self.assertIsNone(b.runner)


class RunnerBrokerTests(unittest.IsolatedAsyncioTestCase):
    async def test_runner_supplies_and_closes_job_broker(self):
        from bot import runner
        captured={}
        instances=[]
        class TrackingBroker(ScriptHTTPBroker):
            def __init__(self,*args,**kwargs):
                super().__init__(*args,**kwargs);instances.append(self)
        async def fake_exec(*args,**kwargs):
            captured.update(kwargs)
            (Path(kwargs['cwd'])/'result.lua').write_bytes(b'print("fixed mock output")')
            return types.SimpleNamespace(returncode=0)
        with patch.dict(os.environ,{'CATLOG_HTTP':'on','DISCORD_TOKEN':'DUMMY_SECRET'}),patch('catlog.script_http.ScriptHTTPBroker',TrackingBroker),patch.object(runner.asyncio,'create_subprocess_exec',new=AsyncMock(side_effect=fake_exec)),patch.object(runner,'_communicate_bounded',new=AsyncMock(return_value=(b'',b''))):
            result=await runner._run_job(b'print("fixture")',timeout=5)
        self.assertTrue(result.ok,result.status)
        self.assertIn('CATLOG_HTTP_BROKER',captured['env'])
        self.assertIn('CATLOG_HTTP_JOB_TOKEN',captured['env'])
        self.assertNotIn('DISCORD_TOKEN',captured['env'])
        self.assertEqual(len(instances),1);self.assertIsNone(instances[0].runner)
        self.assertFalse(Path(captured['cwd']).exists())

    async def test_spawn_failure_still_closes_broker(self):
        from bot import runner
        instances=[]
        class TrackingBroker(ScriptHTTPBroker):
            def __init__(self,*args,**kwargs):
                super().__init__(*args,**kwargs);instances.append(self)
        with patch.dict(os.environ,{'CATLOG_HTTP':'on'}),patch('catlog.script_http.ScriptHTTPBroker',TrackingBroker),patch.object(runner.asyncio,'create_subprocess_exec',new=AsyncMock(side_effect=OSError('simulated spawn failure'))):
            with self.assertRaises(OSError):await runner._run_job(b'print("fixture")',timeout=5)
        self.assertEqual(len(instances),1);self.assertIsNone(instances[0].runner)


class FetchTests(unittest.IsolatedAsyncioTestCase):
    async def test_https_only_rejects_downgrade_before_connection(self):
        with patch.object(fetcher,'_resolve',new=AsyncMock()) as resolve:
            r=await fetcher.fetch('http://example.com/script.lua',https_only=True)
            self.assertFalse(r.ok);resolve.assert_not_called()

    async def test_redirect_downgrade_is_rejected(self):
        class Response:
            status=302
            headers={'Location':'http://example.com/script.lua'}
            async def __aenter__(self):return self
            async def __aexit__(self,*args):pass
        class Session:
            def __init__(self,*args,**kwargs):pass
            async def __aenter__(self):return self
            async def __aexit__(self,*args):pass
            def get(self,*args,**kwargs):return Response()
        with patch.dict(os.environ,{},clear=True),patch.object(fetcher,'_resolve',new=AsyncMock(return_value=([],''))) as resolve,patch.object(fetcher.aiohttp,'TCPConnector',return_value=None),patch.object(fetcher.aiohttp,'ClientSession',Session):
            r=await fetcher.fetch('https://example.com/start',https_only=True)
            self.assertFalse(r.ok);self.assertEqual(resolve.await_count,1)


if __name__=='__main__':unittest.main(verbosity=2)
