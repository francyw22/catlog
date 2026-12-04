import asyncio
import hashlib
import json
import os
import unittest
from unittest.mock import AsyncMock,patch

from catlog import remote_obf as remote
from bot.runner import run_obfuscation

SOURCE=b'print("hello")';OUTPUT=b'--[[ catmio ]] return 1'

class Content:
    def __init__(self,data):self.data=data
    async def read(self,n):return self.data[:n]
    async def iter_chunked(self,n):
        for i in range(0,len(self.data),n):yield self.data[i:i+n]
class Response:
    def __init__(self,status=200,data=OUTPUT,headers=None):
        self.status=status;self.content=Content(data)
        self.headers={'X-Catmio-Version':'7','X-Catmio-Executed':'false','X-Catmio-Syntax-Validated':'true',
                      'X-Catmio-Input-SHA256':hashlib.sha256(SOURCE).hexdigest(),
                      'X-Catmio-Output-SHA256':hashlib.sha256(data).hexdigest(),**(headers or {})}
    async def __aenter__(self):return self
    async def __aexit__(self,*a):pass
class Session:
    def __init__(self,response):self.response=response;self.calls=[]
    async def __aenter__(self):return self
    async def __aexit__(self,*a):pass
    def post(self,*args,**kw):self.calls.append((args,kw));return self.response

class RemoteTests(unittest.IsolatedAsyncioTestCase):
    async def request(self,response= None,source=SOURCE,**kw):
        session=Session(response if response is not None else Response())
        with patch.object(remote.aiohttp,'ClientSession',return_value=session):
            result=await remote.request_obfuscation(source,'https://example.vercel.app','test-secret-key-0123456789012345',**kw)
        return result,session
    async def test_validated_download_and_no_redirects(self):
        (payload,status),session=await self.request()
        self.assertEqual(payload,OUTPUT);self.assertIn('authenticated remote',status)
        self.assertFalse(session.calls[0][1]['allow_redirects']);self.assertEqual(session.calls[0][1]['json'],{'source':SOURCE.decode()})
    async def test_bad_configuration_and_incomplete_credentials_fail_closed(self):
        for url in ['http://example.com','https://user:secret@example.com','https://example.com/path','https://example.com?q=1','https://example.com#secret','https://example.com:8000','']:
            with self.subTest(url=url):
                payload,status=await remote.request_obfuscation(SOURCE,url,'x'*40)
                self.assertIsNone(payload);self.assertIn('HTTPS',status)
        self.assertIsNone((await remote.request_obfuscation(SOURCE,'https://example.com',''))[0])
    async def test_limit_checked_before_connecting(self):
        with patch.object(remote.aiohttp,'ClientSession') as client:
            p,s=await remote.request_obfuscation(b'x'*(128*1024+1),'https://example.com','x'*40)
        self.assertIsNone(p);client.assert_not_called()
    async def test_every_integrity_header_is_required(self):
        for key in ['X-Catmio-Version','X-Catmio-Executed','X-Catmio-Syntax-Validated','X-Catmio-Input-SHA256','X-Catmio-Output-SHA256']:
            with self.subTest(key=key):
                (p,s),_=await self.request(Response(headers={key:'wrong'}));self.assertIsNone(p);self.assertIn('verification failed',s)
    async def test_response_size_and_empty_success(self):
        (p,s),_=await self.request(max_output=1);self.assertIsNone(p);self.assertIn('exceeds',s)
        (p,s),_=await self.request(Response(data=b''));self.assertIsNone(p)
    async def test_untrusted_errors_are_not_echoed(self):
        for status,data in [(500,b'/private/path secret'),(422,b'{"error":"/private/path secret"}'),(302,b'redirect')]:
            with self.subTest(status=status):
                (p,s),_=await self.request(Response(status,data));self.assertIsNone(p);self.assertNotIn('secret',s);self.assertNotIn('/private',s)
    async def test_safe_errors_auth_and_rate_status(self):
        (p,s),_=await self.request(Response(422,b'{"error":"VM subset unsupported at line 3"}'));self.assertIsNone(p);self.assertEqual(s,'VM subset unsupported at line 3')
        for code,text in [(401,'access denied'),(403,'access denied'),(429,'rate limited')]:
            with self.subTest(code=code):
                (p,s),_=await self.request(Response(code));self.assertIsNone(p);self.assertIn(text,s)
    async def test_timeout_and_cancellation(self):
        with patch.object(remote.aiohttp,'ClientSession',side_effect=asyncio.TimeoutError):
            p,s=await remote.request_obfuscation(SOURCE,'https://example.com','x'*40)
        self.assertIsNone(p);self.assertIn('timed out',s)
        with patch.object(remote.aiohttp,'ClientSession',side_effect=asyncio.CancelledError),self.assertRaises(asyncio.CancelledError):
            await remote.request_obfuscation(SOURCE,'https://example.com','x'*40)
    async def test_runner_routes_remote_before_local_runtime_and_never_falls_back(self):
        with patch.dict(os.environ,{'CATMIO_OBF_API_URL':'https://example.com','CATMIO_OBF_API_KEY':'x'*40}), \
             patch.object(remote,'request_obfuscation',AsyncMock(return_value=(OUTPUT,'remote ok'))) as request, \
             patch('bot.runner._lune_bin') as local:
            result=await run_obfuscation(SOURCE)
        self.assertTrue(result.ok);self.assertEqual(result.output,OUTPUT);request.assert_awaited_once();local.assert_not_called()
        with patch.dict(os.environ,{'CATMIO_OBF_API_URL':'https://example.com','CATMIO_OBF_API_KEY':'x'*40}), \
             patch.object(remote,'request_obfuscation',AsyncMock(return_value=(None,'remote failed'))), \
             patch('bot.runner._lune_bin') as local:
            result=await run_obfuscation(SOURCE)
        self.assertFalse(result.ok);self.assertIsNone(result.output);local.assert_not_called()
