"""Trace compaction keeps observed operations; unsupported APIs do not spoof success."""
import os
import asyncio
import importlib.util
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch, AsyncMock

import router
from catlog.output import format_trace, prepare_output, BANNER
from bot import runner

ROOT = Path(__file__).resolve().parents[1]
LUNE = ROOT / 'lune'

class TraceTests(unittest.TestCase):
    def trace(self, source, limit='4096', timeout=20):
        with tempfile.TemporaryDirectory() as tmp, patch.dict(os.environ, {'CATLOG_HTTP':'off', 'CATMIO_REPEAT_LIMIT':limit}):
            inp, out = Path(tmp)/'input.luau', Path(tmp)/'out.lua'
            inp.write_text(source)
            ok, reason, _, _ = router.run(inp, out, engine='envlog', timeout=timeout)
            return ok, reason, out.read_text() if out.exists() else ''

    def native(self, text):
        with tempfile.TemporaryDirectory() as td:
            p=Path(td)/'replay.luau'; p.write_text(text)
            result=subprocess.run([str(LUNE),'run',str(p)],capture_output=True,text=True,timeout=20)
            self.assertEqual(result.returncode,0,result.stdout+result.stderr)
            return result.stdout

    def test_sequential_8_and_16_bit_writes_replay_exactly(self):
        src='''local b=buffer.create(1600)
for i=0,255 do buffer.writeu8(b,i,i) end
for i=0,255 do buffer.writei8(b,256+i,(i%128)-128) end
for i=0,255 do buffer.writeu16(b,512+i*2,i*200) end
for i=0,255 do buffer.writei16(b,1024+i*2,-i*70) end
print("DONE")'''
        ok, reason, out = self.trace(src)
        self.assertTrue(ok,reason)
        self.assertEqual(out.count('buffer.writestring('),4)
        self.native(out+'''
for i=0,255 do assert(buffer.readu8(buf,i)==i) end
for i=0,255 do assert(buffer.readi8(buf,256+i)==(i%128)-128) end
for i=0,255 do assert(buffer.readu16(buf,512+i*2)==i*200) end
for i=0,255 do assert(buffer.readi16(buf,1024+i*2)==-i*70) end
''')

    def test_write_barriers_overlaps_and_errors_are_not_lost(self):
        src='''local a=buffer.create(300)
for i=0,149 do buffer.writeu8(a,i,i) end
print("barrier")
buffer.writeu8(a,0,4)
buffer.writei8(a,150,-2)
local ok=pcall(function() buffer.writeu8(a,300,1) end)
assert(not ok)
print("DONE")'''
        ok, reason, out=self.trace(src)
        self.assertTrue(ok,reason)
        self.assertLess(out.index('buffer.writestring('),out.index('print("barrier")'))
        self.native(out+'''\nassert(buffer.readu8(buf,0)==4 and buffer.readu8(buf,149)==149 and buffer.readi8(buf,150)==-2)''')

    def test_wait_repetitions_are_bounded_loop_not_dropped(self):
        ok, reason, out = self.trace('for i=1,20 do task.wait() end print("AFTER")')
        self.assertTrue(ok,reason)
        self.assertIn('for __catmio_repeat = 1, 20 do',out)
        self.assertEqual(out.count('task.wait()'),1)
        self.assertIn('print("AFTER")',out)
        observed=self.native('''local n=0\ntask={wait=function() n+=1 end}\n'''+out+'''\nassert(n==20)''')
        self.assertIn('AFTER',observed)

    def test_interrupted_run_is_partial(self):
        ok, reason, out=self.trace('while true do task.wait() end',limit='128')
        self.assertFalse(ok)
        self.assertIn('incomplete',reason.lower())
        self.assertIn('for __catmio_repeat = 1, 128 do',out)

    def test_luraph_header_is_not_claimed_as_recovered_source(self):
        ok,reason,out=self.trace('-- This file was protected using Luraph Obfuscator v14.8 [test]\nprint("observed")')
        self.assertFalse(ok)
        self.assertIn('could not be verified',reason)
        self.assertIn('print("observed")',out)

    def test_interleaved_repetition_stops_as_partial(self):
        ok,reason,out=self.trace('for i=1,300 do print("repeat") warn("other") end print("FINISHED")',limit='128')
        self.assertFalse(ok)
        self.assertIn('incomplete',reason.lower())
        self.assertEqual(out.count('print("repeat")'),128)
        self.assertNotIn('FINISHED',out)

    def test_print_global_is_not_a_random_fake_address(self):
        ok,reason,out=self.trace('print(_G)')
        self.assertTrue(ok,reason)
        self.assertIn('print(_G)',out)
        self.assertNotIn('table: 0x',out)

    def test_dynamically_loaded_source_is_not_rewritten(self):
        ok,reason,out=self.trace('local f=loadstring("while true do end") assert(type(f)=="function") print("NOT_RUN")')
        self.assertTrue(ok,reason)
        self.assertIn('while true do end',out)
        self.assertNotIn('while false do end',out)

    def test_unsupported_debug_upvalue_is_error_not_fake_success(self):
        ok,reason,out=self.trace('''local f=function() end
local a=pcall(debug.getupvalue,f,1)
local b=pcall(debug.setupvalue,f,1,123)
local c=pcall(debug.getconstant,f,1)
assert(not a and not b and not c)
print("NO_SPOOF")''')
        self.assertFalse(ok)
        self.assertIn('incomplete',reason.lower())
        self.assertIn('NO_SPOOF',out)

class FormatterTests(unittest.TestCase):
    def test_real_stylua_formats_minified_source_when_installed(self):
        exe=ROOT/'v1sexy/node_modules/.bin/stylua'
        if not exe.is_file(): self.skipTest('optional StyLua unavailable')
        source=(b'local a=1;'*30)+b'print(a)'
        formatted=format_trace(source)
        self.assertGreater(formatted.count(b'\n'),5)
        self.assertIn(b'local a = 1',formatted)

    def test_invalid_or_static_input_is_preserved(self):
        source=b'local bad = ('+b'x'*200
        self.assertEqual(format_trace(source),source)
        static=b'-- user comment\n'+b'print("x")'+b' '*200
        self.assertEqual(prepare_output(static,'static loader recovered; unavailable'),BANNER.encode()+b'\n\n'+static.split(b'\n',1)[1])

class BotLatencyTests(unittest.IsolatedAsyncioTestCase):
    async def test_engine_starts_without_waiting_for_reaction_network(self):
        from types import SimpleNamespace
        spec=importlib.util.spec_from_file_location('latency_legacy',ROOT/'bot.py')
        legacy=importlib.util.module_from_spec(spec);spec.loader.exec_module(legacy)
        q=asyncio.Queue()
        await q.put({'message':SimpleNamespace(), 'name':'x.lua', 'att':None,
                     'url':None, 'engine':'envlog', 'code':'print(1)'})
        gate=asyncio.Event(); delivered=asyncio.Event()
        async def ready(): pass
        async def slow_reaction(*args): await gate.wait()
        async def reply(*args,**kwargs): delivered.set()
        def dump(inp,out,engine):
            out.write_text('print(1)')
            return True,None,0.1,engine
        with patch.object(legacy,'queue',q), patch.object(legacy.bot,'wait_until_ready',ready), \
             patch.object(legacy,'react',slow_reaction), patch.object(legacy,'unreact',slow_reaction), \
             patch.object(legacy,'safe_reply',reply), patch.object(legacy,'_dump_blocking',dump):
            worker=asyncio.create_task(legacy.worker())
            try:
                await asyncio.wait_for(delivered.wait(),3)
                self.assertFalse(gate.is_set())
                gate.set()
                await asyncio.wait_for(q.join(),3)
            finally:
                worker.cancel()
                with self.assertRaises(asyncio.CancelledError): await worker

class RunnerDiagnosticsTests(unittest.IsolatedAsyncioTestCase):
    async def test_debug_unsupported_is_partial(self):
        with patch.dict(os.environ,{'CATLOG_HTTP':'off'}):
            result=await runner.run_job(b'local f=function() end; pcall(debug.setupvalue,f,1,1); print("END")',timeout=20)
        self.assertFalse(result.ok)
        self.assertIn(b'END',result.output)
