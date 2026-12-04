"""Consecutive binary writes are condensed without losing their bytes or order."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch
import router

ROOT = Path(__file__).resolve().parents[1]

class BufferBatchTests(unittest.TestCase):
    def trace(self, source):
        with tempfile.TemporaryDirectory() as td, patch.dict(os.environ, {'CATLOG_HTTP': 'off'}):
            src, out = Path(td)/'input.lua', Path(td)/'output.lua'
            src.write_text(source)
            ok, reason, _, _ = router.run(src, out, engine='envlog', timeout=20)
            self.assertTrue(ok, reason)
            return out.read_text()

    def run_in_native_luau(self, source):
        with tempfile.TemporaryDirectory() as td:
            script=Path(td)/'check.luau'
            script.write_text(source)
            result=subprocess.run([str(ROOT/'lune'), 'run', str(script)], capture_output=True, text=True, timeout=20)
            self.assertEqual(result.returncode, 0, result.stderr)

    def test_adjacent_words_round_trip_and_flush_before_observation(self):
        trace=self.trace('''local b = buffer.create(16)
buffer.writeu32(b, 0, 123456)
buffer.writeu32(b, 4, 0xFFEEDDCC)
buffer.writeu32(b, 8, 0)
print("barrier")
buffer.writeu32(b, 12, 42)
print(buffer.readu32(b, 4))
''')
        self.assertEqual(trace.count('buffer.writestring('),0)
        self.assertEqual(trace.count('buffer.writeu32('),4)
        self.assertLess(trace.index('buffer.writeu32('),trace.index('print("barrier")'))
        self.run_in_native_luau(trace+'''\nassert(buffer.readu32(buf,0)==123456)
assert(buffer.readu32(buf,4)==0xFFEEDDCC)
assert(buffer.readu32(buf,8)==0)
assert(buffer.readu32(buf,12)==42)
''')

    def test_noncontiguous_overwrites_and_distinct_buffers_preserve_order(self):
        trace=self.trace('''local a=buffer.create(12)
local b=buffer.create(8)
buffer.writeu32(a, 0, 1)
buffer.writeu32(a, 8, 3)
buffer.writeu32(a, 4, 2)
buffer.writeu32(a, 0, 4)
buffer.writeu32(b, 0, 0x01020304)
buffer.writeu32(b, 4, 0x05060708)
''')
        self.run_in_native_luau(trace+'''\nassert(buffer.readu32(buf,0)==4)
assert(buffer.readu32(buf,4)==2)
assert(buffer.readu32(buf,8)==3)
assert(buffer.readu32(buf_2,0)==0x01020304)
assert(buffer.readu32(buf_2,4)==0x05060708)
''')
        self.assertEqual(trace.count('buffer.writestring('),0)

    def test_errors_and_protected_scopes_flush_pending_writes(self):
        trace=self.trace('''local b=buffer.create(8)
buffer.writeu32(b,0,17)
local ok=pcall(function()
  buffer.writeu32(b,4,18)
  buffer.writeu32(b,8,19)
end)
assert(not ok, "bounds")
print(buffer.readu32(b,4))
''')
        self.assertEqual(trace.count('buffer.writeu32('),2)
        self.assertIn('assert(true, "bounds")',trace)
        self.run_in_native_luau(trace+'''\nassert(buffer.readu32(buf,0)==17)
assert(buffer.readu32(buf,4)==18)
''')

    def test_batch_size_bounded_and_end_flush(self):
        trace=self.trace('''local b=buffer.create(1200)
for i=0,299 do buffer.writeu32(b,i*4,i) end
''')
        self.assertEqual(trace.count('buffer.writestring('),1)
        self.assertEqual(trace.count('buffer.writeu32('),44)
        self.assertLess(max(map(len,trace.splitlines())),5000)
        self.run_in_native_luau(trace+'''\nfor i=0,299 do assert(buffer.readu32(buf,i*4)==i) end\n''')

if __name__ == '__main__': unittest.main()
