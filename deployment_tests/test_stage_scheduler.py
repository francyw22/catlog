"""Guard against async host filesystem writes from manually resumed Lua code."""
from pathlib import Path
import unittest

ROOT=Path(__file__).resolve().parent.parent


class StageSchedulerTests(unittest.TestCase):
    def test_loadstring_queues_capture_without_direct_host_write(self):
        source=(ROOT/'main.luau').read_text()
        start=source.index('loadstring = function(code, cname)')
        end=source.index('\nload = loadstring',start)
        body=source[start:end]
        self.assertIn('table.insert(st._pending_stages',body)
        self.assertNotIn('fs.writeFile',body)

    def test_host_checkpoint_flushes_before_trace_throttle(self):
        source=(ROOT/'main.luau').read_text()
        start=source.index('local function checkpoint_trace(force)')
        end=source.index('\nlocal function out(',start)
        body=source[start:end]
        self.assertLess(body.index('if st._executing_script then return end'),body.index('flush_captured_stages()'))
        self.assertLess(body.index('flush_captured_stages()'),body.index('st._checkpoint_time < 0.5'))

    def test_pending_stages_trigger_checkpoint_yield(self):
        source=(ROOT/'main.luau').read_text()
        start=source.index('local function out(')
        end=source.index('\nlocal function note(',start)
        self.assertIn('or (st._pending_stages and #st._pending_stages > 0)',source[start:end])


if __name__=='__main__':unittest.main()
