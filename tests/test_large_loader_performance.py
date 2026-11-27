"""Regression tests for large dynamic loads and mutable native buffers."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
LUNE = Path(os.environ.get('CATLOG_TEST_LUNE', ROOT/'lune'))

class LargeLoaderPerformanceTests(unittest.TestCase):
    def run_sample(self, source, timeout=25):
        with tempfile.TemporaryDirectory() as td:
            inp, out = Path(td)/'sample.luau', Path(td)/'out.lua'
            inp.write_text(source)
            p = subprocess.run([str(LUNE), 'run', str(ROOT/'main.luau'), str(inp), str(out)],
                               cwd=ROOT, env={**os.environ, 'CATLOG_HTTP':'off'},
                               capture_output=True, text=True, timeout=timeout)
            log=p.stdout+p.stderr
            self.assertEqual(p.returncode,0,log)
            self.assertNotIn('COROUTINE ERROR',log,log)
            self.assertNotIn('FUNCTION BODY NOT OBSERVED',log,log)
            return log,out.read_text()

    def test_large_minified_dynamic_source_is_not_quadratic(self):
        log, out=self.run_sample('''local code = "return '" .. string.rep("a", 640000) .. "'"
local f, err = loadstring(code)
assert(f, err)
assert(#f() == 640000)
print("LARGE_SOURCE_OK")''',timeout=20)
        self.assertIn('LARGE_SOURCE_OK',log)
        self.assertIn('a'*640000,out)

    def test_vector_library_accepts_constructor_on_both_lunes(self):
        log, _=self.run_sample('''local a=vector.create(1,2,3)
assert(typeof(a)=="vector" and a.x==1 and a.y==2 and a.z==3)
print("VECTOR_OK")''')
        self.assertIn('VECTOR_OK',log)

    def test_native_buffer_mutation_and_encoding_interoperate(self):
        log,out=self.run_sample('''local a=buffer.create(10)
buffer.writestring(a,0,"abc")
buffer.writeu8(a,1,90)
assert(buffer.readstring(a,0,3)=="aZc")
local es=game:GetService("EncodingService")
local b=buffer.create(3)
buffer.copy(b,0,a,0,3)
local encoded=es:Base64Encode(b)
assert(buffer.tostring(encoded)=="YVpj")
buffer.fill(a,3,88,3)
assert(buffer.readstring(a,0,6)=="aZcXXX")
print("MUTATION_OK")''')
        self.assertIn('MUTATION_OK',log)
        for f in ['buffer.writestring(', 'buffer.writeu8(', 'buffer.copy(', 'buffer.fill(']:
            self.assertIn(f,out)

    def test_thousands_of_buffer_writes_remain_in_trace(self):
        log,out=self.run_sample('''local b=buffer.create(65536)
for i=0,4095 do buffer.writeu32(b, i*4, i) end
assert(buffer.readu32(b,4095*4)==4095)
print("WRITES_OK")''')
        self.assertIn('WRITES_OK',log)
        self.assertEqual(out.count('buffer.writeu32('),4096)
