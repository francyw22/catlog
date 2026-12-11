"""Opt-in integration using ONLY short synthetic fixtures, never uploads.

Run with CATLOG_RUN_NATIVE_STAGE_TESTS=1 in a suitable test environment. Normal
hosting tests do not execute the native engine. These fixtures need no network.
"""
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT=Path(__file__).resolve().parents[1]
OFFICIAL_LUNE_SHA256='d3f9b90b02ea2d0461b8a21db648a7f64a5becc80d0c4cf1133843f8cf4f2ba5'
FIXTURES={
    'dynamic':('local f=assert(loadstring("return 42")); assert(f()==42); print("FIXTURE_OK")',1),
    'nested':('local f=assert(loadstring("return assert(loadstring(\\\"return 42\\\"))()")); assert(f()==42); print("FIXTURE_OK")',2),
    'protected':('local ok,n=pcall(function() return assert(loadstring("return 42"))() end); assert(ok and n==42); print("FIXTURE_OK")',1),
    'coroutine':('local co=coroutine.create(function() return assert(loadstring("return 42"))() end); local ok,n=coroutine.resume(co); assert(ok and n==42); print("FIXTURE_OK")',1),
    'wrapped':('local f=coroutine.wrap(function() return assert(loadstring("return 42"))() end); assert(f()==42); print("FIXTURE_OK")',1),
    'spawned':('task.spawn(function() assert(assert(loadstring("return 42"))()==42); print("FIXTURE_OK") end)',1),
    'deferred':('task.defer(function() assert(assert(loadstring("return 42"))()==42); print("FIXTURE_OK") end)',1),
    'compile_error':('local f,e=loadstring("local = invalid"); assert(f==nil and type(e)=="string"); print("FIXTURE_OK")',1),
    'deduplicated':('for i=1,3 do assert(assert(loadstring("return 42"))()==42) end; print("FIXTURE_OK")',1),
    'capture_cap':('for i=1,10 do assert(loadstring("return "..i))() end; print("FIXTURE_OK")',8),
}
# Packed inputs stay internal; string data mentioning loadstring stays intact.
FIXTURES.update({'payload_only': ('loadstring(\'local PACKED_ONLY_MARKER = "unused"; print("FIXTURE_OK")\')()', 1), 'unused_chunk': ('local f=loadstring(\'print("NEVER_RUN_PAYLOAD")\'); assert(type(f)=="function"); print("FIXTURE_OK")', 1), 'failed_compile_text': ('local f,e=loadstring("local FAILED_COMPILE_FRAGMENT = ;"); assert(f==nil and type(e)=="string"); print("FIXTURE_OK")', 1), 'literal_text': ('print(\'literal loadstring("keep this string")\'); print("FIXTURE_OK")', 0)})


# Serialization is observation, not an implicit call to user code.
FIXTURES.update({
    'unused_chunk_assert': ('local f=assert(loadstring(\'print("NEVER_RUN_PAYLOAD")\')); assert(type(f)=="function"); print("FIXTURE_OK")', 1),
    'function_argument': ('local hits=0; local function unused() hits+=1; print("NEVER_RUN_PAYLOAD") end; print(unused); assert(hits==0); print("FIXTURE_OK")', 0),
    'assert_function': ('local hits=0; local function unused() hits+=1; print("NEVER_RUN_PAYLOAD") end; assert(unused); assert(hits==0); print("FIXTURE_OK")', 0),
    'warn_function': ('local hits=0; local function unused() hits+=1; warn("NEVER_RUN_PAYLOAD") end; warn(unused); assert(hits==0); print("FIXTURE_OK")', 0),
    'nil_print_arguments': ('print("FIRST",nil,"LAST"); warn(nil,"WARN_LAST"); print("FIXTURE_OK")', 0),
    'function_table': ('local hits=0; print({callback=function() hits+=1; print("NEVER_RUN_PAYLOAD") end}); assert(hits==0); print("FIXTURE_OK")', 0),
    'remote_function_argument': ('local hits=0; game:GetService("ReplicatedStorage"):WaitForChild("Recorder"):FireServer(function() hits+=1; print("NEVER_RUN_PAYLOAD") end); assert(hits==0); print("FIXTURE_OK")', 0),
})


@unittest.skipUnless(os.environ.get('CATLOG_RUN_NATIVE_STAGE_TESTS')=='1','native synthetic-fixture tests are opt-in')
class NativeStageSchedulerTests(unittest.TestCase):
    def test_synthetic_stage_fixtures(self):
        binary=ROOT/'lune'
        self.assertEqual(hashlib.sha256(binary.read_bytes()).hexdigest(),OFFICIAL_LUNE_SHA256)
        env={'PATH':'/usr/bin:/bin','TOKIO_WORKER_THREADS':'1','RAYON_NUM_THREADS':'1','LUNE_LUAU_JIT':'0','CATLOG_HTTP':'off','CATMIO_STELLAR_POST':'0','CATMIO_ENGINE_TIMEOUT':'5'}
        for name,(code,count) in FIXTURES.items():
            with self.subTest(name=name),tempfile.TemporaryDirectory() as tmp:
                work=Path(tmp);shutil.copytree(ROOT/'core',work/'core')
                source,output=work/'fixture.lua',work/'result.lua';source.write_text(code)
                result=subprocess.run([str(binary),'run',str(ROOT/'main.luau'),str(source),str(output)],cwd=work,env=env,stdin=subprocess.DEVNULL,capture_output=True,text=True,timeout=10,start_new_session=True)
                log=result.stdout+result.stderr
                self.assertEqual(result.returncode,0,log)
                self.assertIn('FIXTURE_OK',log)
                self.assertNotIn('COROUTINE ERROR',log)
                self.assertEqual(len(list((work/'core/misc').glob('stage_*.lua'))),count)
                trace=output.read_text()
                self.assertNotRegex(trace,r'(?m)^\s*local\s+cat_[0-9]+(?:,\s*__lerr_cat_[0-9]+)?\s*=\s*loadstring\s*\(')
                for marker in ('PACKED_ONLY_MARKER','NEVER_RUN_PAYLOAD','FAILED_COMPILE_FRAGMENT'):
                    self.assertNotIn(marker,trace)
                if name=='nil_print_arguments':
                    self.assertIn('print("FIRST", nil, "LAST")',trace)
                    self.assertIn('warn(nil, "WARN_LAST")',trace)
                if name=='literal_text':
                    self.assertIn('keep this string',trace)
                    self.assertIn('loadstring',trace)



if __name__=='__main__':unittest.main()
