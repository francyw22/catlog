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
        self.assertEqual(out.count('buffer.writestring('), 16)
        self.assertEqual(out.count('buffer.writeu32('), 0)
        with tempfile.TemporaryDirectory() as td:
            replay=Path(td)/'replay.luau'
            replay.write_text(out + '\nfor i=0,4095 do assert(buffer.readu32(buf,i*4)==i) end\n')
            result=subprocess.run([str(LUNE), 'run', str(replay)], cwd=ROOT,
                                  capture_output=True, text=True, timeout=15)
            self.assertEqual(result.returncode,0,result.stdout+result.stderr)

    def test_repeated_buffer_calls_are_all_recorded(self):
        log, out = self.run_sample('''local b=buffer.create(4)
for i=1,20 do buffer.writeu32(b,0,7) end
print("REPEATED_WRITES_OK")''')
        self.assertIn('REPEATED_WRITES_OK', log)
        self.assertEqual(out.count('buffer.writeu32('), 20)

    def test_repeated_sequence_is_not_suppressed(self):
        log, out = self.run_sample('''local b=buffer.create(8)
for i=1,12 do
    buffer.writeu32(b,0,1)
    buffer.writeu32(b,4,2)
end
print("REPEATED_SEQUENCE_OK")''')
        self.assertIn('REPEATED_SEQUENCE_OK', log)
        self.assertEqual(out.count('buffer.writeu32('), 24)

    def test_binary_buffer_trace_is_utf8_and_replays_exact_bytes(self):
        source = '''local bytes=string.char(0,1,10,13,34,39,92,127,128,255,49)
local b=buffer.fromstring(bytes)
assert(buffer.tostring(b)==bytes)
print("BINARY_TRACE_OK")'''
        log, out = self.run_sample(source)
        self.assertIn('BINARY_TRACE_OK', log)
        self.assertIn(r'\128\2551', out)
        with tempfile.TemporaryDirectory() as td:
            replay = Path(td)/'replay.luau'
            replay.write_text(out + '''
assert(buffer.tostring(buf)==string.char(0,1,10,13,34,39,92,127,128,255,49))
print("BINARY_REPLAY_OK")''', encoding='utf-8')
            result = subprocess.run([str(LUNE), 'run', str(replay)], cwd=ROOT,
                                    capture_output=True, text=True, timeout=15)
            self.assertEqual(result.returncode, 0, result.stdout+result.stderr)
            self.assertIn('BINARY_REPLAY_OK', result.stdout)

    def test_unicode_text_remains_readable(self):
        _, out = self.run_sample('print("Español 日本語 😀")')
        self.assertIn('Español 日本語 😀', out)

    def test_tween_bounce_endpoints_and_directions(self):
        log, _ = self.run_sample('''local tween=game:GetService("TweenService")
local style=Enum.EasingStyle.Bounce
local function at(x,dir) return tween:GetValue(x,style,dir) end
local dirs={Enum.EasingDirection.In,Enum.EasingDirection.Out,Enum.EasingDirection.InOut}
for _,dir in ipairs(dirs) do
 assert(math.abs(at(0,dir))<0.000001)
 assert(math.abs(at(1,dir)-1)<0.000001)
end
assert(math.abs(at(0.5,Enum.EasingDirection.Out)-0.765625)<0.000001)
assert(math.abs(at(0.5,Enum.EasingDirection.In)-0.234375)<0.000001)
assert(math.abs(at(0.5,Enum.EasingDirection.InOut)-0.5)<0.000001)
print("BOUNCE_OK")''')
        self.assertIn('BOUNCE_OK', log)

    def test_cframe_frommatrix_position_orientation_and_trace(self):
        log, out = self.run_sample('''local p=Vector3.new(10,20,-8)
local x=Vector3.new(0.6,0.8,0)
local y=Vector3.new(-0.8,0.6,0)
local cf=CFrame.fromMatrix(p,x,y,Vector3.new(0,0,1))
assert((cf.Position-p).Magnitude<0.0001)
assert((cf.RightVector-x).Magnitude<0.0001)
assert((cf.UpVector-y).Magnitude<0.0001)
assert((cf.LookVector-Vector3.new(0,0,-1)).Magnitude<0.0001)
local cf2=CFrame.fromMatrix(p,x,y)
assert((cf2.LookVector-cf.LookVector).Magnitude<0.0001)
local ok=pcall(CFrame.fromMatrix, "bad",x,y)
assert(not ok)
local part=Instance.new("Part")
part.CFrame=cf
print("MATRIX_OK")''')
        self.assertIn('MATRIX_OK', log)
        self.assertRegex(out, r'Part\.CFrame = CFrame\.new\([^\n]+, [^\n]+, [^\n]+, [^\n]+\)')

    def test_cframe_lerp_matches_native_rotation_and_extrapolation(self):
        log, _ = self.run_sample('''local a=CFrame.new(2,3,4,1,0,0,0,0.7648422718048096,-0.6442176103591919,0,0.6442176103591919,0.7648422718048096)
local b=CFrame.new(-7,9,1,0.3623577356338501,0,0.9320391416549683,0,1,0,-0.9320391416549683,0,0.3623577356338501)
local expected={
 {0,2,3,4,1,0,0,0,0.7648422718,-0.6442176104,0,0.6442176104,0.7648422718},
 {0.25,-0.25,4.5,3.25,0.9537658691,0.0809831768,0.2894347012,0.0809831768,0.8581508994,-0.5069702268,-0.2894347012,0.5069702268,0.8119167089},
 {1,-7,9,1,0.3623577356,0,0.9320391417,0,1,0,-0.9320391417,0,0.3623577356},
 {1.5,-11.5,12,-0.5,-0.1683127880,-0.2781689465,0.9456706643,-0.2781689465,0.9337694645,0.2251590788,-0.9456706643,-0.2251590788,-0.2345433235},
}
for _,row in ipairs(expected) do
 local components={a:Lerp(b,row[1]):GetComponents()}
 for i=1,12 do assert(math.abs(components[i]-row[i+1])<0.00001, tostring(i)..":"..tostring(components[i])) end
end
assert(not pcall(function() return a:Lerp("bad",0.5) end))
assert(not pcall(function() return a:Lerp(b,"bad") end))
print("CFRAME_LERP_OK")''')
        self.assertIn('CFRAME_LERP_OK', log)
