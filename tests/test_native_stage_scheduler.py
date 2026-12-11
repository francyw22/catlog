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


if __name__=='__main__':unittest.main()
