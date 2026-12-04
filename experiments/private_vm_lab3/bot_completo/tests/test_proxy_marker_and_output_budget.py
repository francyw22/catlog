"""Private marker lookups and oversized envlogger traces stay bounded."""
import asyncio
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import AsyncMock, patch

from bot import runner
from catlog.output import BANNER, prepare_output

ROOT = Path(__file__).resolve().parents[1]


class PrefixReadTests(unittest.TestCase):
    def test_strict_mode_still_rejects_oversized_decoder_output(self):
        with tempfile.TemporaryDirectory() as td:
            path=Path(td)/'output.lua'
            path.write_bytes(b'print(1)\nprint(2)\n')
            self.assertIsNone(runner._bounded_output(path, 12))
            self.assertEqual(runner._bounded_output(path, 12, prefix=True), b'print(1)\n')

    def test_prefix_never_adds_bytes_or_cuts_a_physical_line(self):
        with tempfile.TemporaryDirectory() as td:
            path=Path(td)/'output.lua'
            source=b'print(1)\nprint("very long tail")\n'
            path.write_bytes(source)
            for limit in range(len(source)+2):
                with self.subTest(limit=limit):
                    data=runner._bounded_output(path, limit, prefix=True)
                    self.assertLessEqual(len(data),limit)
                    self.assertTrue(source.startswith(data))
                    self.assertTrue(not data or data.endswith(b'\n'))

    def test_exact_or_under_budget_without_newline_is_preserved(self):
        with tempfile.TemporaryDirectory() as td:
            path=Path(td)/'output.lua';path.write_bytes(b'print(1)')
            self.assertEqual(runner._bounded_output(path,8,prefix=True),b'print(1)')
            self.assertEqual(runner._bounded_output(path,20,prefix=True),b'print(1)')
            self.assertEqual(runner._bounded_output(path,7,prefix=True),b'')

    def test_prefix_refuses_symlinks_directories_and_fifo(self):
        with tempfile.TemporaryDirectory() as td:
            root=Path(td);file=root/'target';file.write_bytes(b'print(1)\n'*10)
            link=root/'link';link.symlink_to(file)
            self.assertIsNone(runner._bounded_output(link,20,prefix=True))
            self.assertIsNone(runner._bounded_output(root,20,prefix=True))
            if hasattr(os,'mkfifo'):
                fifo=root/'fifo';os.mkfifo(fifo)
                self.assertIsNone(runner._bounded_output(fifo,20,prefix=True))


class RunnerBudgetTests(unittest.IsolatedAsyncioTestCase):
    async def test_oversized_trace_attaches_prefix_but_is_never_success(self):
        source=(BANNER+'\nprint("hello--data")\n'+'print(2)\n'*100).encode()
        proc=type('Proc',(),{'returncode':0})()
        async def spawn(*cmd,**kwargs):
            (Path(kwargs['cwd'])/runner.JOB_OUTPUT).write_bytes(source)
            return proc
        with patch.object(runner.asyncio,'create_subprocess_exec',spawn), \
             patch.object(runner,'_communicate_bounded',AsyncMock(return_value=(b'saved to result.lua',b''))):
            result=await runner.run_job(b'print(1)',engine='envlog',timeout=10,max_output=128)
        self.assertFalse(result.ok)
        self.assertEqual(result.status,'output limit reached; the trace is incomplete')
        self.assertTrue(result.output)
        self.assertLessEqual(len(result.output),128)
        self.assertTrue(source.startswith(result.output))
        self.assertIn(b'hello--data',prepare_output(result.output,result.status))

    async def test_header_only_prefix_is_not_attached_as_executable_code(self):
        source=(BANNER+'\n'+('x'*200)).encode()
        proc=type('Proc',(),{'returncode':0})()
        async def spawn(*cmd,**kwargs):
            (Path(kwargs['cwd'])/runner.JOB_OUTPUT).write_bytes(source)
            return proc
        with patch.object(runner.asyncio,'create_subprocess_exec',spawn), \
             patch.object(runner,'_communicate_bounded',AsyncMock(return_value=(b'',b''))):
            result=await runner.run_job(b'print(1)',engine='envlog',timeout=10,max_output=100)
        self.assertFalse(result.ok)
        self.assertIsNone(result.output)

    async def test_timeout_also_retains_only_bounded_prefix(self):
        source=(BANNER+'\n'+'print(1)\n'*100).encode()
        proc=type('Proc',(),{'pid':12345678,'returncode':None,'wait':AsyncMock(return_value=0)})()
        async def spawn(*cmd,**kwargs):
            (Path(kwargs['cwd'])/runner.JOB_OUTPUT).write_bytes(source)
            return proc
        with patch.object(runner.asyncio,'create_subprocess_exec',spawn), \
             patch.object(runner,'_communicate_bounded',AsyncMock(side_effect=asyncio.TimeoutError)), \
             patch.object(runner.os,'killpg'):
            result=await runner.run_job(b'print(1)',engine='envlog',timeout=10,max_output=100)
        self.assertFalse(result.ok)
        self.assertEqual(result.status,'the engine ran out of time')
        self.assertTrue(result.output)
        self.assertLessEqual(len(result.output),100)


class ProxyMarkerTests(unittest.IsolatedAsyncioTestCase):
    async def test_large_native_buffer_loop_finishes_without_proxy_recursion(self):
        # The old public-rawget/private-isproxy cycle exhausted the Lua stack
        # on every check and failed this workload even with a 20s budget.
        source=b'''local b=buffer.create(700000)
for i=0,174999 do buffer.writeu32(b,i*4,i) end
assert(buffer.readu32(b,699996)==174999)
print("MARKER_LOOP_OK")'''
        result=await runner.run_job(source,engine='envlog',timeout=15)
        self.assertTrue(result.ok,result.status)
        self.assertIn(b'MARKER_LOOP_OK',result.output)

    async def test_instance_and_table_checks_keep_their_real_distinction(self):
        source=b'''local p=Instance.new("Part")
assert(typeof(p)=="Instance")
assert(typeof({})=="table")
for i=1,2000 do
 if typeof(p)~="Instance" then error("instance type changed") end
 if rawget({},"absent")~=nil then error("missing key changed") end
 if rawget({answer=42},"answer")~=42 then error("table value changed") end
end
p.Name="stable";assert(p.Name=="stable")
print("MARKER_TYPES_OK")'''
        result=await runner.run_job(source,engine='envlog',timeout=10)
        self.assertTrue(result.ok,result.status)
        self.assertIn(b'MARKER_TYPES_OK',result.output)
