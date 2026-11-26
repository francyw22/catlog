"""Adversarial regression checks. No production secrets or external calls."""
import asyncio
import os
from pathlib import Path
import socket
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import AsyncMock, patch

from bot import fetch
from catlog import sandbox, stellar_broker

ROOT = Path(__file__).resolve().parents[1]


class SandboxSecurityTests(unittest.TestCase):
    def test_kernel_blocks_host_files_env_network_and_process(self):
        if sys.platform != 'linux' or not (ROOT/'lune').is_file():
            self.skipTest('requires Linux and Lune')
        script = '''local fs=require('@lune/fs')
local net=require('@lune/net')
local proc=require('@lune/process')
local ok=pcall(fs.readFile, PROTECTED)
local ok2=pcall(fs.writeFile, TARGET, "evil")
local ok3=pcall(net.request,{url="http://127.0.0.1:9/",method="GET"})
local ok4=pcall(proc.exec,"/bin/sh",{"-c","exit 0"})
assert(not ok and not ok2 and not ok3 and not ok4)
assert(proc.env.DISCORD_TOKEN==nil)
print("isolation assertions passed")'''
        with tempfile.TemporaryDirectory() as parent:
            parent=Path(parent); secret=parent/'secret'; secret.write_text('canary')
            target=parent/'must_not_exist'; work=parent/'work'; work.mkdir()
            quoted=lambda p: '"'+str(p).replace('\\','\\\\').replace('"','\\"')+'"'
            (work/'test.luau').write_text(script.replace('PROTECTED',quoted(secret)).replace('TARGET',quoted(target)))
            cmd=sandbox.command(work, ROOT/'lune','test.luau','unused')[:-4]+['run','test.luau']
            with patch.dict(os.environ, {'DISCORD_TOKEN':'canary'}):
                p=subprocess.run(cmd,cwd=work,env=sandbox.environment(15),capture_output=True,text=True,timeout=20)
            self.assertEqual(p.returncode,0,p.stdout+p.stderr)
            self.assertIn('isolation assertions passed',p.stdout)
            self.assertFalse(target.exists())
            self.assertEqual(secret.read_text(),'canary')

    def test_fail_closed_for_invalid_work_directory(self):
        with tempfile.TemporaryDirectory() as td:
            cmd=[sys.executable,str(sandbox.LAUNCHER),'/no/such/workdir',str(ROOT/'lune'),'--','run','x']
            p=subprocess.run(cmd,cwd=td,env=sandbox.environment(5),capture_output=True,text=True,timeout=10)
            self.assertEqual(p.returncode,189)
            self.assertIn('SECURE SANDBOX UNAVAILABLE',p.stderr)

    def test_no_symlink_final_or_intermediate(self):
        with tempfile.TemporaryDirectory() as td:
            w=Path(td); (w/'secret').write_text('private')
            (w/'result').symlink_to(w/'secret')
            self.assertIsNone(sandbox.read_regular(w/'result'))
            (w/'external').mkdir(); (w/'external'/'secret').write_text('private')
            (w/'alias').symlink_to(w/'external',target_is_directory=True)
            self.assertIsNone(sandbox.read_regular_at(w,'alias/secret',100))

    def test_broker_rejects_bad_data_and_private_dns(self):
        self.assertIsNone(stellar_broker.prepare(b'{"content":1}'))
        self.assertIsNone(stellar_broker.prepare(b'X'*(stellar_broker.MAX_BODY+1)))
        ip=[(socket.AF_INET,socket.SOCK_STREAM,0,'',('127.0.0.1',443))]
        with patch('socket.getaddrinfo',return_value=ip), patch('socket.create_connection') as connect:
            self.assertIsNone(stellar_broker.submit(b'{"content":"hello"}'))
            connect.assert_not_called()

    def test_broker_payload_drops_extra_fields(self):
        self.assertEqual(stellar_broker.prepare(b'{"content":"ok","url":"http://localhost"}'),b'{"content":"ok"}')


class FetchSecurityTests(unittest.IsolatedAsyncioTestCase):
    async def test_fetcher_blocks_local_arbitrary_hosts_and_nonstandard_ports(self):
        with patch.dict(os.environ,{'CATLOG_FETCH':'on','CATLOG_FETCH_ALLOW':''}):
            for url in ['http://raw.githubusercontent.com/x', 'https://127.0.0.1/a',
                        'https://evil.example/a', 'https://raw.githubusercontent.com:444/a',
                        'https://raw.githubusercontent.com:invalid/a',
                        'https://raw.githubusercontent.com.evil.example/a']:
                with self.subTest(url=url):
                    self.assertTrue(fetch.validate_url(url))
            self.assertFalse(fetch.validate_url('https://raw.githubusercontent.com/a/b/main/x.lua'))

    async def test_default_allowlist_is_exact(self):
        with patch.dict(os.environ,{'CATLOG_FETCH':'on','CATLOG_FETCH_ALLOW':''}):
            self.assertTrue(fetch.validate_url('https://evil.github.com/file.lua'))

    async def test_blocked_fetch_never_resolves_or_contacts_host(self):
        with patch.dict(os.environ,{'CATLOG_FETCH':'on','CATLOG_FETCH_ALLOW':''}), \
             patch.object(fetch,'_resolve',new=AsyncMock()) as resolve:
            r=await fetch.fetch('https://evil.example/private')
            self.assertFalse(r.ok)
            resolve.assert_not_awaited()

    async def test_resolved_private_or_mixed_addresses_refused(self):
        infos=[(socket.AF_INET,socket.SOCK_STREAM,0,'',('1.1.1.1',443)),
               (socket.AF_INET,socket.SOCK_STREAM,0,'',('127.0.0.1',443))]
        self.assertTrue(fetch._check_addresses('raw.githubusercontent.com',infos))

class BrokerIntegrationTests(unittest.IsolatedAsyncioTestCase):
    async def test_optin_passes_only_fixed_validated_request_to_broker(self):
        from bot.runner import run_job
        script = b'''local body=game:GetService("HttpService"):JSONEncode({content="sample"})
local r=syn.request({Url="https://trystellar.wtf/api/submit",Method="POST",Body=body})
assert(not r.Success)
print("requested")'''
        with patch.dict(os.environ, {'CATMIO_STELLAR_POST':'1'}), \
             patch('catlog.stellar_broker.submit',return_value='https://trystellar.wtf/results/real-test.lua') as submit:
            result=await run_job(script,timeout=30)
        self.assertTrue(result.ok,result.status)
        self.assertEqual(submit.call_args.args,(b'{"content":"sample"}',))
        self.assertIn(b'https://trystellar.wtf/results/real-test.lua',result.output)

    async def test_default_stellar_does_not_contact_broker(self):
        from bot.runner import run_job
        script = b'''local body=game:GetService("HttpService"):JSONEncode({content="sample"})
local r=syn.request({Url="https://trystellar.wtf/api/submit",Method="POST",Body=body})
assert(not r.Success)'''
        with patch.dict(os.environ, {'CATMIO_STELLAR_POST':'0'}), \
             patch('catlog.stellar_broker.submit') as submit:
            result=await run_job(script,timeout=30)
        self.assertTrue(result.ok,result.status)
        submit.assert_not_called()
        self.assertNotIn(b'Stellar result: https://',result.output)

class RedirectSecurityTests(unittest.IsolatedAsyncioTestCase):
    async def test_redirect_to_localhost_is_rejected_before_connect(self):
        class Response:
            status=302
            headers={'Location':'http://127.0.0.1:1234/private'}
            async def __aenter__(self): return self
            async def __aexit__(self,*args): return False
        class Session:
            async def __aenter__(self): return self
            async def __aexit__(self,*args): return False
            def get(self,*args,**kwargs): return Response()
        infos=[(socket.AF_INET,socket.SOCK_STREAM,0,'',('1.1.1.1',443))]
        with patch.dict(os.environ,{'CATLOG_FETCH':'on','CATLOG_FETCH_ALLOW':''}), \
             patch.object(fetch,'_resolve',new=AsyncMock(return_value=(infos,''))) as resolve, \
             patch.object(fetch.aiohttp,'TCPConnector'), \
             patch.object(fetch.aiohttp,'ClientSession',return_value=Session()):
            result=await fetch.fetch('https://raw.githubusercontent.com/a/b/c')
        self.assertFalse(result.ok)
        self.assertEqual(resolve.await_count,1)

class StageSecurityTests(unittest.TestCase):
    def test_unrelated_core_files_are_not_staged(self):
        with tempfile.TemporaryDirectory() as td:
            root=Path(td)/'source'; work=Path(td)/'work'; work.mkdir()
            for name in ('main.luau','core/io/apidump.json','core/io/hash/init.luau',
                         'core/io/datetime/init.luau','core/io/graphemes/init.luau',
                         'core/io/graphemes/data.luau','core/io/random/init.luau',
                         'core/io/stellar/init.luau'):
                p=root/name; p.parent.mkdir(parents=True,exist_ok=True); p.write_text('fixture')
            (root/'core/io/.env').write_text('secret')
            with patch.object(sandbox,'ROOT',root): sandbox.stage(work)
            self.assertFalse((work/'core/io/.env').exists())
            self.assertTrue((work/'core/io/apidump.json').is_file())
