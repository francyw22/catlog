"""Catmio Obf's honest contract: reversible, bounded, no generation-time execution."""
import asyncio
import copy
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import AsyncMock, patch

from catlog import obfuscator as obf
from catlog.output import BANNER
from catlog.redact import strip_comments
from bot.runner import JobResult, run_obfuscation
from bot.main import CatLogBot, register
from bot.config import Config

ROOT=Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('obf_legacy_bot',ROOT/'bot.py')
legacy=importlib.util.module_from_spec(spec);spec.loader.exec_module(legacy)


class CodecTests(unittest.TestCase):
    def test_roundtrip_multiple_lengths_unicode_and_chunk_boundaries(self):
        for size in [1,2,3,7,511,512,1535,1536,1537,8192,100000]:
            # Choose an ASCII arbitrary-length body for byte boundaries; UTF-8
            # gets its own complete, non-truncated case below.
            source=b'--'+b'x'*size
            with self.subTest(size=size):
                self.assertEqual(obf.unpack_manifest(obf.make_manifest(source)),source)
        source='local s="ñ😀--payload"\r\nreturn s\n'.encode()
        self.assertEqual(obf.unpack_manifest(obf.make_manifest(source)),source)

    def test_builds_are_randomized_and_source_is_not_plaintext(self):
        source=b'print("CATMIO_TEST_PLAINTEXT_SENTINEL_123456789")'
        a,b=obf.obfuscate(source),obf.obfuscate(source)
        self.assertNotEqual(a,b)
        self.assertNotIn(source,a)
        self.assertNotIn(b'CATMIO_TEST_PLAINTEXT_SENTINEL_123456789',a)

    def test_manifest_corruption_is_not_silently_accepted(self):
        original=obf.make_manifest(b'--'+b'abcd'*3000)
        for mutation in ['checksum','duplicate','missing','alphabet','size']:
            data=copy.deepcopy(original)
            if mutation=='checksum':data['h']^=1
            elif mutation=='duplicate':data['d'].append(data['d'][0])
            elif mutation=='missing':data['d'].pop()
            elif mutation=='alphabet':data['a']='a'*64
            elif mutation=='size':data['n']+=1
            with self.subTest(mutation=mutation),self.assertRaises(obf.ObfuscationError):
                obf.unpack_manifest(data)

    def test_invalid_input_and_output_limits(self):
        for source in [b'',b' \r\n',b'return "\x00"',b'\xff',b'x'*(obf.MAX_INPUT+1)]:
            with self.subTest(length=len(source)),self.assertRaises(obf.ObfuscationError):
                obf.obfuscate(source)
        with self.assertRaisesRegex(obf.ObfuscationError,'output exceeds'):
            obf.obfuscate(b'print(1)',max_output=10)

    def test_only_catmio_banner_is_a_comment(self):
        result=obf.obfuscate(b'-- private comment\nprint("--string")').decode()
        self.assertTrue(result.startswith(BANNER+'\n'))
        body=result.split('\n',1)[1]
        self.assertEqual(strip_comments(body),body)
        self.assertEqual(sum(x.startswith('--') for x in result.splitlines()),1)

    def test_four_mib_boundary_fits_default_delivery_budget(self):
        source=b'--'+b'a'*(obf.MAX_INPUT-2)
        result=obf.obfuscate(source)
        self.assertLessEqual(len(result),obf.MAX_OUTPUT)
        self.assertLess(len(result),6*1024*1024)


# A small, explicit adapter, not a live Delta compatibility claim. Its ability
# to run the output also proves environment exclusivity cannot be guaranteed.
_ADAPTER='''local fs=require("@lune/fs")
local luau=require("@lune/luau")
local serde=require("@lune/serde")
local proc=require("@lune/process")
local env=setmetatable({_G={}}, {__index=getfenv()})
env.game={GetService=function(_,name)
 assert(name=="HttpService")
 return {JSONDecode=function(_,value) return serde.decode("json",value) end}
end}
env.loadstring=function(source,name)
 local ok,fn=pcall(luau.load,source,{debugName=name})
 if ok then return fn else return nil,tostring(fn) end
end
local f=luau.load(fs.readFile(proc.args[1]),{environment=env})
'''


class LoaderTests(unittest.TestCase):
    def execute(self,source,tail,*,payload=None):
        with tempfile.TemporaryDirectory() as td:
            program,driver=Path(td)/'wrapped.lua',Path(td)/'driver.luau'
            program.write_bytes(payload if payload is not None else obf.obfuscate(source))
            driver.write_text(_ADAPTER+tail)
            result=subprocess.run([str(ROOT/'lune'),'run',str(driver),str(program)],cwd=td,
                                  capture_output=True,text=True,timeout=15)
            return result

    def test_varargs_nil_false_and_multiple_returns_are_preserved(self):
        r=self.execute(b'local a,b,c,d=...; return a,b,c,d',
                       'local r=table.pack(f(17,nil,false,"z"));assert(r.n==4 and r[1]==17 and r[2]==nil and r[3]==false and r[4]=="z");print("RETURNS_OK")')
        self.assertEqual(r.returncode,0,r.stdout+r.stderr);self.assertIn('RETURNS_OK',r.stdout)

    def test_luau_syntax_closures_continue_interpolation_and_unicode(self):
        source='''type Item={name:string}
local v:Item={name="ñ😀--data"}
local total=0
for i=1,5 do if i==2 then continue end total+=i end
local function make(x:number) return function(y:number) return x+y end end
return `{v.name}:{total}`,make(10)(3)
'''.encode()
        r=self.execute(source,'local a,b=f();assert(a=="ñ😀--data:13" and b==13);print("LUAU_OK")')
        self.assertEqual(r.returncode,0,r.stdout+r.stderr);self.assertIn('LUAU_OK',r.stdout)

    def test_executor_environment_and_global_writes_are_preserved(self):
        r=self.execute(b'executor_value=41; _G.saved="yes"; return executor_value+1',
                       'assert(f()==42);local e=getfenv(f);assert(e.executor_value==41 and e._G.saved=="yes");print("ENV_OK")')
        self.assertEqual(r.returncode,0,r.stdout+r.stderr);self.assertIn('ENV_OK',r.stdout)

    def test_payload_is_invoked_once_and_errors_propagate(self):
        r=self.execute(b'_G.count=(_G.count or 0)+1; error("ORIGINAL_ERROR")',
                       'local ok,why=pcall(f);assert(not ok and tostring(why):find("ORIGINAL_ERROR",1,true));assert(getfenv(f)._G.count==1);print("ONCE_OK")')
        self.assertEqual(r.returncode,0,r.stdout+r.stderr);self.assertIn('ONCE_OK',r.stdout)

    def test_coroutine_yield_and_resume_are_preserved(self):
        r=self.execute(b'local x=coroutine.yield("pause"); return x+2',
                       'local c=coroutine.create(f);local ok,v=coroutine.resume(c);assert(ok and v=="pause");ok,v=coroutine.resume(c,40);assert(ok and v==42);print("YIELD_OK")')
        self.assertEqual(r.returncode,0,r.stdout+r.stderr);self.assertIn('YIELD_OK',r.stdout)

    def test_checksum_failure_stops_before_payload_execution(self):
        source=b'_G.bad=true;return 42';manifest=obf.make_manifest(source);manifest['h']^=1
        with patch.object(obf,'make_manifest',return_value=manifest):payload=obf.obfuscate(source)
        r=self.execute(source,'local ok,why=pcall(f);assert(not ok and tostring(why):find("damaged payload",1,true));assert(getfenv(f)._G.bad==nil);print("CORRUPTION_OK")',payload=payload)
        self.assertEqual(r.returncode,0,r.stdout+r.stderr);self.assertIn('CORRUPTION_OK',r.stdout)

    def test_without_game_api_plain_luau_cannot_run_output(self):
        with tempfile.TemporaryDirectory() as td:
            script=Path(td)/'out.lua';script.write_bytes(obf.obfuscate(b'print("MUST_NOT_RUN")'))
            r=subprocess.run([str(ROOT/'lune'),'run',str(script)],capture_output=True,text=True,timeout=10)
        self.assertNotEqual(r.returncode,0)
        self.assertNotIn('MUST_NOT_RUN',r.stdout)


class ObfuscationWorkerTests(unittest.IsolatedAsyncioTestCase):
    async def test_valid_source_is_compile_checked_but_not_executed(self):
        with tempfile.TemporaryDirectory() as td:
            marker=Path(td)/'EXECUTED'
            source=('require("@lune/fs").writeFile('+json.dumps(str(marker))+',"bad");error("DO_NOT_RUN")').encode()
            result=await run_obfuscation(source,timeout=15)
            self.assertTrue(result.ok,result.status)
            self.assertFalse(marker.exists())
            self.assertTrue(result.output.startswith(b'--[[ '+BANNER.removeprefix('-- ').encode()))

    async def test_endless_source_does_not_make_generation_execute_it(self):
        result=await run_obfuscation(b'while true do end',timeout=10)
        self.assertTrue(result.ok,result.status)

    async def test_syntax_error_returns_no_output(self):
        result=await run_obfuscation(b'local = invalid',timeout=10)
        self.assertFalse(result.ok)
        self.assertEqual(result.status,'Luau syntax validation failed')
        self.assertIsNone(result.output)

    async def test_small_output_budget_is_an_error_not_truncated_success(self):
        result=await run_obfuscation(b'print(1)',timeout=10,max_output=50)
        self.assertFalse(result.ok)
        self.assertIsNone(result.output)
        self.assertIn('output exceeds',result.status)

    async def test_bad_input_is_rejected_before_spawning(self):
        with patch('bot.runner.asyncio.create_subprocess_exec',AsyncMock()) as spawn:
            result=await run_obfuscation(b'\0')
        self.assertFalse(result.ok);spawn.assert_not_awaited()

    async def test_v2_report_is_rejected_even_with_matching_hashes(self):
        import hashlib
        source=b'return 42';payload=b'return 42'
        report={'ok':True,'executed':False,'syntax_validated':True,'version':2,
                'target':'roblox-executor','input_sha256':hashlib.sha256(source).hexdigest(),
                'output_sha256':hashlib.sha256(payload).hexdigest()}
        async def spawn(*cmd,**kwargs):
            (Path(kwargs['cwd'])/'obfuscated.lua').write_bytes(payload)
            return SimpleNamespace(returncode=0,stdout=None,stderr=None,
                communicate=AsyncMock(return_value=(('CATMIO_OBF_RESULT '+json.dumps(report)).encode(),b'')))
        with patch('bot.runner.asyncio.create_subprocess_exec',spawn):
            result=await run_obfuscation(source)
        self.assertFalse(result.ok);self.assertIsNone(result.output)
        self.assertEqual(result.status,'obfuscation verification failed; no output was sent')

    async def test_child_env_has_no_secret_and_workdir_is_cleaned(self):
        captured={}
        async def spawn(*cmd,**kwargs):
            captured.update(kwargs)
            return SimpleNamespace(returncode=1,stdout=None,stderr=None,
                communicate=AsyncMock(return_value=(b'CATMIO_OBF_RESULT {"ok":false,"error":"Luau syntax validation failed"}\n',b'')))
        with patch.dict(os.environ,{'DISCORD_TOKEN':'MUST_NOT_LEAK'}),patch('bot.runner.asyncio.create_subprocess_exec',spawn):
            result=await run_obfuscation(b'print(1)')
        self.assertFalse(result.ok)
        self.assertNotIn('DISCORD_TOKEN',captured['env'])
        self.assertTrue(captured['start_new_session'])
        self.assertTrue(callable(captured['preexec_fn']))
        self.assertFalse(Path(captured['cwd']).exists())


    async def test_timeout_kills_process_group_and_sends_no_partial_obfuscation(self):
        proc=SimpleNamespace(pid=12345678,returncode=None,wait=AsyncMock(return_value=0))
        with patch('bot.runner.asyncio.create_subprocess_exec',AsyncMock(return_value=proc)), \
             patch('bot.runner._communicate_bounded',AsyncMock(side_effect=asyncio.TimeoutError)), \
             patch('bot.runner.os.killpg') as kill:
            result=await run_obfuscation(b'print(1)',timeout=1)
        self.assertFalse(result.ok);self.assertIsNone(result.output)
        self.assertIn('time limit',result.status);kill.assert_called_once()

    async def test_cancellation_kills_worker_and_is_not_reported_as_success(self):
        proc=SimpleNamespace(pid=12345678,returncode=None,wait=AsyncMock(return_value=0))
        with patch('bot.runner.asyncio.create_subprocess_exec',AsyncMock(return_value=proc)), \
             patch('bot.runner._communicate_bounded',AsyncMock(side_effect=asyncio.CancelledError)), \
             patch('bot.runner.os.killpg') as kill:
            with self.assertRaises(asyncio.CancelledError):
                await run_obfuscation(b'print(1)',timeout=1)
        kill.assert_called_once()

    async def test_forged_or_malformed_worker_report_cannot_publish_a_file(self):
        reports=[[],{'ok':False,'error':'/private/host/path'},
                 {'ok':True,'executed':False,'syntax_validated':True,'version':7,
                  'target':'roblox-executor','input_sha256':'wrong','output_sha256':'wrong'}]
        for report in reports:
            async def spawn(*cmd,**kwargs):
                (Path(kwargs['cwd'])/'obfuscated.lua').write_bytes(b'return 42')
                data=('CATMIO_OBF_RESULT '+json.dumps(report)).encode()
                return SimpleNamespace(returncode=0,stdout=None,stderr=None,
                    communicate=AsyncMock(return_value=(data,b'')))
            with self.subTest(report=report),patch('bot.runner.asyncio.create_subprocess_exec',spawn):
                result=await run_obfuscation(b'print(1)')
            self.assertFalse(result.ok);self.assertIsNone(result.output)
            self.assertNotIn('/private/',result.status)


class ObfCommandTests(unittest.IsolatedAsyncioTestCase):
    async def asyncSetUp(self):
        with patch.dict(os.environ,{'DISCORD_TOKEN':'test'}):self.bot=CatLogBot(Config.from_env())
        register(self.bot)

    async def asyncTearDown(self):
        await self.bot.close()

    async def test_modern_command_routes_only_to_obfuscation_and_keeps_output_exact(self):
        data=BANNER.encode()+b'\nreturn 42\n'
        result=JobResult(True,'finished: Catmio Obf v1',data,'obfuscated.lua',[],0.1)
        ctx=SimpleNamespace(author=SimpleNamespace(id=987654),reply=AsyncMock())
        with patch('bot.main._source_of',AsyncMock(return_value=(b'print(1)','input.lua',''))), \
             patch('bot.main._reserve_job',AsyncMock(return_value=True)), \
             patch('bot.main.run_obfuscation',AsyncMock(return_value=result)) as generate, \
             patch('bot.main.run_job',AsyncMock()) as execute:
            await self.bot.get_command('obf').callback(ctx)
        generate.assert_awaited_once();execute.assert_not_awaited()
        files=ctx.reply.await_args.kwargs['files']
        self.assertEqual(b''.join(f.fp.read() for f in files),data)
        self.assertIn('no unbreakable guarantee',ctx.reply.await_args.kwargs['content'])
        self.assertNotIn(ctx.author.id,self.bot.busy)

    async def test_modern_obfuscation_honours_daily_quota(self):
        ctx=SimpleNamespace(author=SimpleNamespace(id=987654),reply=AsyncMock())
        with patch('bot.main._reserve_job',AsyncMock(return_value=False)), \
             patch('bot.main._source_of',AsyncMock()) as fetch:
            await self.bot.get_command('obf').callback(ctx)
        fetch.assert_not_awaited();self.assertNotIn(ctx.author.id,self.bot.busy)

    async def test_modern_failure_does_not_send_file_and_releases_busy_state(self):
        ctx=SimpleNamespace(author=SimpleNamespace(id=987654),reply=AsyncMock())
        result=JobResult(False,'Luau syntax validation failed',None,'',[],0.1)
        with patch('bot.main._source_of',AsyncMock(return_value=(b'invalid','input.lua',''))), \
             patch('bot.main._reserve_job',AsyncMock(return_value=True)), \
             patch('bot.main.run_obfuscation',AsyncMock(return_value=result)):
            await self.bot.get_command('obf').callback(ctx)
        self.assertNotIn('files',ctx.reply.await_args.kwargs)
        self.assertNotIn(ctx.author.id,self.bot.busy)

    async def test_legacy_obf_dispatch_uses_queue_and_not_dump_engine(self):
        msg=SimpleNamespace(content='.obf ```lua\nprint(1)\n```',attachments=[],reference=None,
                            author=SimpleNamespace(id=999,bot=False),channel=SimpleNamespace(id=123))
        with patch.object(legacy,'CHANNEL_ID',123),patch.object(legacy,'enqueue',AsyncMock()) as enqueue:
            await legacy.on_message(msg)
        self.assertEqual(enqueue.await_args.args[2],'obf')
        self.assertEqual(enqueue.await_args.args[1][0]['code'],'print(1)')

    async def test_legacy_worker_never_routes_obf_through_tracer_or_formatter(self):
        q=asyncio.Queue();msg=SimpleNamespace(author=SimpleNamespace(mention='<@1>'))
        await q.put(dict(message=msg,name='pasted.lua',att=None,url=None,engine='obf',code='print(1)'))
        payload=BANNER.encode()+b'\nreturn 42\n';sent=[]
        result=JobResult(True,'finished',payload,'obfuscated.lua',[],0.1)
        async def capture(*args,**kwargs):
            if 'file' in kwargs:sent.append(kwargs['file'].fp.read())
        with patch.object(legacy,'queue',q),patch.object(legacy.bot,'wait_until_ready',AsyncMock()), \
             patch.object(legacy,'react',AsyncMock()),patch.object(legacy,'unreact',AsyncMock()), \
             patch.object(legacy,'safe_reply',capture),patch.object(legacy,'run_obfuscation',AsyncMock(return_value=result)), \
             patch.object(legacy,'_dump_blocking') as dump,patch.object(legacy,'format_trace') as fmt:
            task=asyncio.create_task(legacy.worker())
            await asyncio.wait_for(q.join(),10)
            task.cancel()
            with self.assertRaises(asyncio.CancelledError):await task
        dump.assert_not_called();fmt.assert_not_called();self.assertEqual(sent,[payload])
