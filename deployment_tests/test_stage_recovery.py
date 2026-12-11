"""Synthetic intake/stage regressions; never execute an uploaded script."""
import ast
import asyncio
import os
from pathlib import Path
import tempfile
import types
import unittest
from unittest.mock import AsyncMock, patch

from bot.code import extract_code,plain_code,FENCE,INLINE
from bot.fetch import find_urls
from bot import runner

ROOT=Path(__file__).resolve().parent.parent


class IntakeTests(unittest.IsolatedAsyncioTestCase):
    async def gather(self, content):
        tree=ast.parse((ROOT/'bot.py').read_text())
        function=next(n for n in tree.body if isinstance(n,ast.AsyncFunctionDef)and n.name=='gather_jobs')
        ns={'extract_code':extract_code,'plain_code':plain_code,'FENCE':FENCE,'INLINE':INLINE,'MAX_DL':2097152,'protected_name':lambda name:False,'protected_url':lambda url:False,'find_urls':find_urls,'CMD_ENGINE':{'.l':None},'OK_EXT':('.lua','.luau','.txt')}
        exec(compile(ast.Module(body=[function],type_ignores=[]),'gather-only','exec'),ns)
        return await ns['gather_jobs'](types.SimpleNamespace(content=content,attachments=[],reference=None))

    async def test_key_setup_is_not_lost_to_url_extraction(self):
        code='getgenv().script_key = "DUMMY_TEST_KEY"\nloadstring(game:HttpGet("https://example.com/loader.lua"))()'
        jobs=await self.gather('.l '+code)
        self.assertEqual(len(jobs),1);self.assertEqual(jobs[0]['code'],code)

    async def test_plain_link_stays_a_download(self):
        jobs=await self.gather('.l https://example.com/loader.lua')
        self.assertEqual(len(jobs),1);self.assertEqual(jobs[0]['url'],'https://example.com/loader.lua')

    async def test_fenced_code_and_explicit_outside_link_preserved(self):
        jobs=await self.gather('.l ```lua\nprint("https://example.com/not-a-job")\n``` https://example.com/second.lua')
        self.assertEqual(len(jobs),2);self.assertEqual(jobs[1]['url'],'https://example.com/second.lua')

    async def test_raw_luau_interpolation_is_not_mistaken_for_inline(self):
        text='local url = "https://example.com/source"\nprint(`value {1}`)'
        jobs=await self.gather('.l '+text)
        self.assertEqual(len(jobs),1);self.assertEqual(jobs[0]['code'],text)

    async def test_ordinary_prose_not_classified_as_code(self):
        self.assertEqual(plain_code('.l here is a link https://example.com/a'),'')


class StageReadTests(unittest.TestCase):
    def test_fixed_names_budget_and_symlink_refusal(self):
        with tempfile.TemporaryDirectory()as tmp:
            root=Path(tmp);d=root/'core/misc';d.mkdir(parents=True)
            (d/'stage_001.lua').write_bytes(b'return 1')
            (d/'stage_002.lua').symlink_to(d/'stage_001.lua')
            (d/'stage_999.lua').write_bytes(b'not part of fixed admission list')
            self.assertEqual(runner._read_recovered(root,8),[('stage_001.lua',b'return 1')])
            self.assertEqual(runner._read_recovered(root,7),[])


class StageResultTests(unittest.IsolatedAsyncioTestCase):
    async def run_fake(self, *, timeout=False, returncode=1):
        proc=types.SimpleNamespace(returncode=returncode,pid=987654,wait=AsyncMock())
        async def spawn(*args,**kwargs):
            root=Path(kwargs['cwd']);(root/'core/misc/stage_001.lua').write_bytes(b'return "captured stage"')
            (root/'result.lua').write_bytes(b'print("partial trace")')
            return proc
        with patch.dict(os.environ,{'CATLOG_HTTP':'off'}),patch.object(runner.asyncio,'create_subprocess_exec',new=AsyncMock(side_effect=spawn)),patch.object(runner,'_communicate_bounded',new=AsyncMock(side_effect=asyncio.TimeoutError if timeout else None,return_value=(b'',b''))),patch.object(runner.os,'killpg'):
            return await runner._run_job(b'print("fixture")',timeout=2,max_output=4096)

    async def test_failed_job_retains_stage(self):
        result=await self.run_fake()
        self.assertFalse(result.ok);self.assertIn(('stage_001.lua',b'return "captured stage"'),result.recovered)

    async def test_timeout_retains_stage(self):
        result=await self.run_fake(timeout=True)
        self.assertFalse(result.ok);self.assertIn(('stage_001.lua',b'return "captured stage"'),result.recovered)

    async def test_success_retains_stage(self):
        result=await self.run_fake(returncode=0)
        self.assertTrue(result.ok);self.assertIn(('stage_001.lua',b'return "captured stage"'),result.recovered)


if __name__=='__main__':unittest.main()
