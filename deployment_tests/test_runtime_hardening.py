"""Resource, regular-file and cancellation regressions; synthetic fixtures only."""
import asyncio
import os
from pathlib import Path
import resource
import tempfile
import unittest
from unittest.mock import AsyncMock, patch

from bot import runner
from catlog.safe_io import read_regular


class RegularFileTests(unittest.TestCase):
    def test_regular_and_exact_budget(self):
        with tempfile.TemporaryDirectory()as tmp:
            p=Path(tmp)/'output.lua';p.write_bytes(b'return 1')
            self.assertEqual(read_regular(p,8),b'return 1')
            self.assertIsNone(read_regular(p,7))

    def test_symlink_refused(self):
        with tempfile.TemporaryDirectory()as tmp:
            p=Path(tmp)/'real';p.write_bytes(b'SECRET_FIXTURE')
            link=Path(tmp)/'output';link.symlink_to(p)
            self.assertIsNone(read_regular(link,1024))

    def test_fifo_does_not_block(self):
        with tempfile.TemporaryDirectory()as tmp:
            p=Path(tmp)/'fifo';os.mkfifo(p)
            self.assertIsNone(read_regular(p,1024))

    def test_missing_file_is_empty(self):
        with tempfile.TemporaryDirectory()as tmp:
            self.assertEqual(read_regular(Path(tmp)/'absent',1),b'')

    def test_directory_refused(self):
        with tempfile.TemporaryDirectory()as tmp:
            self.assertIsNone(read_regular(tmp,1024))

    def test_invalid_budget(self):
        with self.assertRaises(ValueError):read_regular('/not-used',-1)

    def test_stage_reader_uses_shared_total_budget(self):
        with tempfile.TemporaryDirectory()as tmp:
            root=Path(tmp);d=root/'core/misc';d.mkdir(parents=True)
            (d/'stage_001.lua').write_bytes(b'1234')
            (d/'stage_002.lua').write_bytes(b'1234')
            (d/'stage_003.lua').write_bytes(b'1')
            result=runner._read_recovered(root,8)
            self.assertEqual([x[0]for x in result],['stage_001.lua','stage_002.lua'])
            self.assertEqual(sum(len(x[1])for x in result),8)


class ResourceLimitTests(unittest.TestCase):
    def test_inherited_soft_and_hard_caps_never_raised(self):
        def inherited(kind):
            return (4096,8192)
        with patch.object(Path,'is_file',return_value=False), \
                patch.object(runner,'_cgroup_pids_limit',return_value=None), \
                patch.object(resource,'getrlimit',side_effect=inherited), \
                patch.object(resource,'setrlimit')as setter:
            runner._apply_limits(100)()
        for kind,values in [call.args for call in setter.call_args_list]:
            self.assertLessEqual(values[0],4096)
            self.assertLessEqual(values[1],8192)
            self.assertEqual(values[0],values[1])

    def test_unlimited_provider_gets_local_caps(self):
        with patch.object(Path,'is_file',return_value=False),patch.object(runner,'_cgroup_pids_limit',return_value=128), \
                patch.object(resource,'getrlimit',return_value=(resource.RLIM_INFINITY,resource.RLIM_INFINITY)), \
                patch.object(resource,'setrlimit')as setter:
            runner._apply_limits(10)()
        self.assertIn((resource.RLIMIT_CPU,(10,10)),[x.args for x in setter.call_args_list])
        self.assertNotIn(resource.RLIMIT_NPROC,[x.args[0]for x in setter.call_args_list])


class PublicBudgetTests(unittest.IsolatedAsyncioTestCase):
    async def test_invalid_source_rejected_before_backend(self):
        with patch.object(runner,'_run_job',AsyncMock())as backend:
            for value in [b'',b'x'*(4*1024*1024+1),'not bytes',None]:
                result=await runner.run_job(value)
                self.assertFalse(result.ok)
                self.assertIsNone(result.output)
        backend.assert_not_awaited()

    async def test_invalid_budgets_rejected_before_backend(self):
        with patch.object(runner,'_run_job',AsyncMock())as backend:
            for kwargs in [{'timeout':0},{'timeout':True},{'timeout':1801},{'max_output':0},{'max_output':True},{'max_output':65*1024*1024}]:
                result=await runner.run_job(b'print(1)',**kwargs)
                self.assertFalse(result.ok)
                self.assertIsNone(result.output)
        backend.assert_not_awaited()

    async def test_pipe_tail_is_bounded_and_drained(self):
        class Stream:
            def __init__(self):self.chunks=[b'a'*65536]*10+[b'FINAL']
            async def read(self,n):return self.chunks.pop(0)if self.chunks else b''
        class Process:
            stdout=Stream();stderr=Stream()
            async def wait(self):return 0
        out,err=await runner._communicate_bounded(Process(),maximum=1024)
        self.assertEqual(len(out),1024)
        self.assertEqual(len(err),1024)
        self.assertTrue(out.endswith(b'FINAL'))


class SerializationSourceTests(unittest.TestCase):
    def test_serializer_never_invokes_function_value(self):
        source=(Path(__file__).resolve().parents[1]/'main.luau').read_text()
        body=source.split('local function ser(',1)[1].split('    elseif t == "table" then',1)[0]
        self.assertNotIn('_pcall(val)',body)
        self.assertIn('body not observed',body)


if __name__=='__main__':
    unittest.main()
