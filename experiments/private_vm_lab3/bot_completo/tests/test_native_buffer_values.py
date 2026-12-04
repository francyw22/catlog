"""Buffers are native values, not tables made to look like buffers."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT=Path(__file__).resolve().parents[1]


class NativeBufferValueTests(unittest.TestCase):
    def run_source(self,source,*,native=False):
        with tempfile.TemporaryDirectory() as td:
            inp,out=Path(td)/'input.lua',Path(td)/'output.lua'
            inp.write_text(source+'\nprint("NATIVE_BUFFER_OK")\n')
            cmd=[str(ROOT/'lune'),'run']
            cmd += [str(inp)] if native else [str(ROOT/'main.luau'),str(inp),str(out)]
            proc=subprocess.run(cmd,cwd=ROOT,env={**os.environ,'CATLOG_HTTP':'off'},
                                capture_output=True,text=True,timeout=20)
            log=proc.stdout+proc.stderr
            self.assertEqual(proc.returncode,0,log)
            self.assertNotIn('COROUTINE ERROR:',log)
            self.assertNotIn('FUNCTION BODY NOT OBSERVED:',log)
            self.assertIn('NATIVE_BUFFER_OK',log)
            return out.read_text() if out.exists() else log

    def parity(self,source):
        self.run_source(source,native=True)
        return self.run_source(source)

    def test_create_and_fromstring_have_native_types_and_no_metatable(self):
        self.parity('''for _,b in ipairs({buffer.create(8),buffer.fromstring("abc")}) do
 assert(type(b)=="buffer" and typeof(b)=="buffer")
 assert(getmetatable(b)==nil)
end''')

    def test_table_accessors_and_iteration_reject_buffers(self):
        self.parity('''local b=buffer.create(4)
local probes={
 function() return rawget(b,"x") end,
 function() return rawset(b,"x",1) end,
 function() return next(b) end,
 function() return pairs(b) end,
 function() return ipairs(b) end,
 function() return setmetatable(b,{}) end,
 function() return table.clone(b) end,
 function() return table.freeze(b) end,
 function() return table.insert(b,1) end,
 function() return table.concat(b) end,
}
for _,probe in ipairs(probes) do assert(not pcall(probe)) end''')

    def test_native_operators_and_indexing_cannot_be_table_proxy_operations(self):
        self.parity('''local b=buffer.create(4)
local probes={
 function() return #b end,
 function() return b.Name end,
 function() b.Name="not an Instance" end,
 function() return b+1 end,
 function() return b<1 end,
}
for _,probe in ipairs(probes) do assert(not pcall(probe)) end''')

    def test_identity_and_buffer_table_keys_are_not_content_equality(self):
        self.parity('''local a=buffer.fromstring("same");local b=buffer.fromstring("same")
assert(a~=b and rawequal(a,a) and not rawequal(a,b))
local items={[a]=1,[b]=2};assert(items[a]==1 and items[b]==2)
local alias=a;buffer.writeu8(alias,0,90)
assert(buffer.tostring(a)=="Zame" and buffer.tostring(b)=="same")''')

    def test_registered_native_values_serialize_inside_tables_without_losing_names(self):
        trace=self.run_source('''local b=buffer.fromstring("abc")
print({payload=b})
assert(buffer.tostring(b)=="abc")''')
        self.assertIn('payload = buf',trace)
        self.assertNotIn('payload = {}',trace)

    def test_base64_service_results_are_native_and_can_be_mutated(self):
        self.run_source('''local e=game:GetService("EncodingService")
local encoded=e:Base64Encode(buffer.fromstring("abc"))
assert(type(encoded)=="buffer" and typeof(encoded)=="buffer")
assert(getmetatable(encoded)==nil and buffer.tostring(encoded)=="YWJj")
local decoded=e:Base64Decode(encoded)
assert(type(decoded)=="buffer" and getmetatable(decoded)==nil)
assert(buffer.tostring(decoded)=="abc")
buffer.writeu8(decoded,0,90)
assert(buffer.tostring(decoded)=="Zbc")
assert(buffer.tostring(e:Base64Encode(decoded))=="WmJj")''')

    def test_hash_results_have_stable_unique_names_and_native_identity(self):
        trace=self.run_source('''local e=game:GetService("EncodingService")
local b=buffer.fromstring("abc")
local a=e:ComputeBufferHash(b,Enum.HashAlgorithm.Sha256)
local c=e:ComputeBufferHash(b,Enum.HashAlgorithm.Sha256)
assert(type(a)=="buffer" and getmetatable(a)==nil and a~=c)
assert(buffer.len(a)==32 and buffer.tostring(a)==buffer.tostring(c))
local old=buffer.readu8(c,0)
buffer.writeu8(a,0,(old+1)%256)
assert(buffer.readu8(c,0)==old and buffer.readu8(a,0)~=old)''')
        self.assertIn('local bufferHash = ',trace)
        self.assertIn('local bufferHash_2 = ',trace)
        self.assertIn('buffer.writeu8(bufferHash,',trace)

    def test_batching_and_copy_replay_still_match_native_bytes(self):
        trace=self.parity('''local b=buffer.create(1200)
for i=0,299 do buffer.writeu32(b,i*4,i) end
local c=buffer.create(1200)
buffer.copy(c,0,b)
buffer.writei16(c,1,-1234)
assert(buffer.readu32(b,1196)==299)
assert(buffer.readi16(c,1)==-1234)''')
        self.run_source(trace+'''\nassert(type(buf)=="buffer" and type(buf_2)=="buffer")
assert(buffer.readu32(buf,1196)==299)
assert(buffer.readi16(buf_2,1)==-1234)
''',native=True)
