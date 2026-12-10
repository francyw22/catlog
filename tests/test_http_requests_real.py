"""Opt-in native integration with fixed fixtures, not arbitrary remote scripts.

The former direct localhost/POST tests contradict the public-HTTPS-GET policy.
The broker's validation and lifecycle run without Lune in deployment_tests.
Set CATLOG_RUN_NATIVE_HTTP_TESTS=1 only to run these fixed engine fixtures.
"""
import asyncio
import os
from pathlib import Path
import subprocess
import tempfile
import types
import unittest
from unittest.mock import AsyncMock, patch
from bot import runner

ROOT=Path(__file__).resolve().parents[1]

@unittest.skipUnless(os.environ.get('CATLOG_RUN_NATIVE_HTTP_TESTS')=='1', 'fixed native integration is opt-in')
class HTTPIntegrationTests(unittest.TestCase):
    def test_get_helpers_use_broker(self):
        code=b'''local u="https://example.com/fixed-test.lua"
local a=request({Url=u}); assert(a.Success and a.Body=="return 123")
assert(game:HttpGet(u)=="return 123")
assert(game:GetService("HttpService"):GetAsync(u)=="return 123")
local r=game:GetService("HttpService"):RequestAsync({Url=u})
assert(r.Success and r.Body=="return 123")
print("FIXED_HTTPS_OK")'''
        response=types.SimpleNamespace(ok=True,data=b'return 123',status=200)
        with patch.dict(os.environ,{'CATLOG_HTTP':'on'}),patch('catlog.script_http.fetch',new=AsyncMock(return_value=response)) as fetch:
            result=asyncio.run(runner.run_job(code,timeout=30))
        self.assertTrue(result.ok,result.status)
        self.assertIn(b'FIXED_HTTPS_OK',result.output)
        self.assertGreaterEqual(fetch.await_count,4)

    def test_forbidden_methods_fail_without_remote_request(self):
        code=b'''local r=request({Url="https://example.com/fixed-test",Method="POST",Body="fixture"})
assert(not r.Success and r.StatusCode==0)
print("POST_BLOCKED_OK")'''
        with patch.dict(os.environ,{'CATLOG_HTTP':'on'}),patch('catlog.script_http.fetch',new=AsyncMock()) as fetch:
            result=asyncio.run(runner.run_job(code,timeout=30))
        self.assertTrue(result.ok,result.status);fetch.assert_not_called()

    def test_direct_engine_without_broker_fails_closed(self):
        code='local r=request({Url="https://example.com/fixed-test"}); assert(not r.Success); print("NO_BROKER_OK")'
        with tempfile.TemporaryDirectory() as tmp:
            src,out=Path(tmp)/'fixture.lua',Path(tmp)/'out.lua';src.write_text(code)
            env={k:v for k,v in os.environ.items()if k not in {'CATLOG_HTTP_BROKER','CATLOG_HTTP_JOB_TOKEN'}}
            env['CATLOG_HTTP']='on'
            result=subprocess.run([str(ROOT/'lune'),'run','main.luau',str(src),str(out)],cwd=ROOT,env=env,capture_output=True,text=True,timeout=30)
            self.assertEqual(result.returncode,0,result.stdout+result.stderr)
            self.assertIn('NO_BROKER_OK',result.stdout)
