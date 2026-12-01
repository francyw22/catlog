"""Real HTTP integration against a local test server; no outside service."""
import asyncio
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import os
from pathlib import Path
import subprocess
import tempfile
import threading
import unittest
from urllib.parse import urlsplit
from unittest.mock import patch

from bot import runner
import router

ROOT = Path(__file__).resolve().parents[1]

class Handler(BaseHTTPRequestHandler):
    calls = []
    def do_GET(self):
        path = urlsplit(self.path).path
        self.__class__.calls.append(('GET', path, b''))
        data = b'return 123' if path == '/code' else b'GET_OK'
        self.send_response(404 if path == '/missing' else 200)
        self.end_headers()
        self.wfile.write(data)
    def do_POST(self):
        path = urlsplit(self.path).path
        body = self.rfile.read(int(self.headers.get('content-length', 0)))
        self.__class__.calls.append(('POST', path, body))
        self.send_response(201)
        self.end_headers()
        self.wfile.write(b'POST_' + body)
    def log_message(self, *args): pass

class HTTPIntegrationTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.server = ThreadingHTTPServer(('127.0.0.1', 0), Handler)
        cls.thread = threading.Thread(target=cls.server.serve_forever, daemon=True)
        cls.thread.start()
        cls.url = 'http://127.0.0.1:%d' % cls.server.server_port
    @classmethod
    def tearDownClass(cls):
        cls.server.shutdown(); cls.server.server_close(); cls.thread.join(5)
    def setUp(self): Handler.calls = []
    def source(self):
        u = self.url
        return '''local a=request({Url="%s/one",Method="GET"})
assert(a.Success and a.StatusCode==200 and a.Body=="GET_OK")
local b=syn.request({Url="%s/two",Method="POST",Body="abc",Headers={['X-Test']='yes'}})
assert(b.Success and b.StatusCode==201 and b.Body=="POST_abc")
assert(game:HttpGet("%s/code")=="return 123")
assert(game:HttpPost("%s/post", "xyz")=="POST_xyz")
local co=coroutine.create(function() return http.request({Url="%s/coro"}).Body end)
local ok, value=coroutine.resume(co); assert(ok and value=="GET_OK")
local wrapped=coroutine.wrap(function() return request({Url="%s/wrapped"}).Body end)
assert(wrapped()=="GET_OK")
task.spawn(function() local r=request({Url="%s/spawn"}); assert(r.Body=="GET_OK"); print("SPAWN_OK") end)
task.defer(function() local r=request({Url="%s/defer"}); assert(r.Body=="GET_OK"); print("DEFER_OK") end)
task.delay(0.1, function() local r=request({Url="%s/delayed"}); assert(r.Body=="GET_OK"); print("DELAY_OK") end)
local f=request({Url="%s/missing"}); assert(not f.Success and f.StatusCode==404)
local blocked=request({Url="%s/%%2eenv"}); assert(not blocked.Success and blocked.StatusCode==0)
local allowed=request({Url="%s/main.luau"}); assert(allowed.Success)
print("ALL_HTTP_OK")''' % ((u,) * 12)
    def run_engine(self, lune):
        with tempfile.TemporaryDirectory() as td:
            source, output=Path(td)/'in.luau',Path(td)/'out.luau'
            source.write_text(self.source())
            env={k:v for k,v in os.environ.items() if k not in {'CATLOG_HTTP','HTTP_PROXY','HTTPS_PROXY','ALL_PROXY','http_proxy','https_proxy','all_proxy'}}
            env['CATLOG_HTTP'] = 'on'
            result=subprocess.run([str(lune),'run','main.luau',str(source),str(output)], cwd=ROOT,
                env=env,capture_output=True,text=True,timeout=40)
            self.assertEqual(result.returncode, 0, result.stdout+result.stderr)
            self.assertNotIn('COROUTINE ERROR',result.stdout)
            self.assertNotIn('TASK COROUTINE ERROR',result.stdout)
            for label in ('SPAWN_OK','DEFER_OK','DELAY_OK','ALL_HTTP_OK'):
                self.assertIn(label,result.stdout)
            self.assertIn(b'print("ALL_HTTP_OK")', output.read_bytes())
    def test_lune_089(self):
        self.run_engine(ROOT/'lune')
        self.assertIn(('POST','/two',b'abc'),Handler.calls)
        self.assertIn(('POST','/post',b'xyz'),Handler.calls)
        self.assertNotIn(('GET','/.env',b''),Handler.calls)
    def test_lune_0109_if_available(self):
        binary=os.environ.get('CATMIO_LUNE_0109')
        if not binary or not Path(binary).exists(): self.skipTest('Lune 0.10.9 unavailable')
        self.run_engine(Path(binary))
    def test_real_requests_through_bot_runner(self):
        with patch.dict(os.environ, {'CATLOG_HTTP':'on'}):
            result=asyncio.run(runner.run_job(self.source().encode(),timeout=30))
        self.assertTrue(result.ok,result.status)
        self.assertIn(b'ALL_HTTP_OK',result.output)
        self.assertIn(('POST','/two',b'abc'),Handler.calls)
    def test_real_requests_runner_0109_if_available(self):
        binary=os.environ.get('CATMIO_LUNE_0109')
        if not binary or not Path(binary).exists(): self.skipTest('Lune 0.10.9 unavailable')
        with patch.dict(os.environ, {'LUNE_BIN':binary, 'CATLOG_HTTP':'on'}):
            result=asyncio.run(runner.run_job(self.source().encode(),timeout=30))
        self.assertTrue(result.ok,result.status)
        self.assertIn(b'ALL_HTTP_OK',result.output)

    def test_real_requests_through_legacy_router(self):
        with tempfile.TemporaryDirectory() as td:
            inp,out=Path(td)/'input.lua',Path(td)/'output.lua'
            inp.write_text(self.source())
            with patch.dict(os.environ, {'CATLOG_HTTP':'on'}):
                ok, reason, _, _ = router.run(inp,out,engine='envlog',timeout=30)
            self.assertTrue(ok,reason)
            self.assertIn('ALL_HTTP_OK',out.read_text())
    def test_operator_can_disable_http(self):
        code='local r=request({Url="%s/one"}); assert(not r.Success and r.StatusCode==0); print("OFF_OK")' % self.url
        with tempfile.TemporaryDirectory() as td:
            source,out=Path(td)/'in.lua',Path(td)/'out.lua';source.write_text(code)
            p=subprocess.run([str(ROOT/'lune'),'run','main.luau',str(source),str(out)],cwd=ROOT,
                env={**os.environ,'CATLOG_HTTP':'off'},capture_output=True,text=True,timeout=30)
            self.assertEqual(p.returncode,0,p.stdout+p.stderr)
            self.assertIn('OFF_OK',p.stdout)
            self.assertFalse(Handler.calls)
