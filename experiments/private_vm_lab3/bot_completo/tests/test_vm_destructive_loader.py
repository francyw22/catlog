"""Specific retained-buffer/cleanup tests, not owner-controlled-host resistance."""
from pathlib import Path
import subprocess,tempfile,unittest
from unittest.mock import patch
from catlog import vm_obfuscator as vm
from tests import test_vm_obfuscator as vt

CAPTURE='''local retained={};local clears={};local observed=0;env.buffer=table.clone(buffer);
env.buffer.create=function(n)local b=buffer.create(n);if n>=141256 then table.insert(retained,b)end;return b end;
env.buffer.fill=function(b,offset,value,count)table.insert(clears,{b,offset,value,count});return buffer.fill(b,offset,value,count)end;
local function allzero(b)for i=0,buffer.len(b)-1 do if buffer.readu8(b,i)~=0 then return false end end;return true end;
'''


class DestructiveLoaderTests(unittest.TestCase):
    def run_payload(self,payload,setup,tail):
        with tempfile.TemporaryDirectory()as td:
            p=Path(td)/'program.lua';p.write_bytes(payload)
            d=Path(td)/'driver.luau';d.write_text(vt.ADAPTER.replace('local f=luau.load',CAPTURE+setup+'local f=luau.load')+tail)
            r=subprocess.run([str(vt.ROOT/'lune'),'run',str(d),str(p)],capture_output=True,text=True,timeout=20)
        self.assertEqual(r.returncode,0,r.stdout+r.stderr)

    def test_retained_envelope_is_zero_before_native_user_callback(self):
        source=b'observe();return 42';payload=vm.obfuscate_vm(source)
        setup='env.observe=function()observed+=1;assert(#retained==1 and allzero(retained[1]))end;'
        self.run_payload(payload,setup,'assert(f()==42 and observed==1);assert(allzero(retained[1]))')

    def test_masked_envelope_uses_byte_reads_and_is_cleared_afterwards(self):
        payload=vm.obfuscate_vm(b'local a="SENTINEL_714";return a,7.25,true,nil')
        setup='''local reads=0;local frontier=0;
env.buffer.fill=function(b,offset,value,count)
 if #retained>0 and b==retained[1] then
  if offset==frontier then
   if frontier>0 then assert(buffer.readu8(b,frontier-1)==0,"prior consumed range remains")end
   frontier+=count;reads+=1
  end
 end;return buffer.fill(b,offset,value,count)
end;env.observe=function()assert(reads>10)end;
'''
        self.run_payload(payload,setup,'local a,b,c,d=f();assert(a=="SENTINEL_714" and b==7.25 and c==true and d==nil);env.observe();assert(allzero(retained[1]))')

    def test_parser_failure_erases_unconsumed_bytes_and_padding(self):
        original=vm.pack_vm_manifest
        with patch.object(vm,'pack_vm_manifest',side_effect=lambda m:original(m)[:-1]):payload=vm.obfuscate_vm(b'_G.bad=true;return 7')
        self.run_payload(payload,'','local ok,e=pcall(f);assert(not ok and tostring(e):find("invalid bytecode",1,true));assert(env._G.bad==nil);assert(#retained==1 and allzero(retained[1]))')

    def test_bad_inner_header_is_cleaned_even_with_correct_outer_checksums(self):
        original=vm.pack_vm_manifest
        with patch.object(vm,'pack_vm_manifest',side_effect=lambda m:b"\x08"+original(m)[1:]):payload=vm.obfuscate_vm(b'_G.bad=true;return 7')
        self.run_payload(payload,'','local ok=pcall(f);assert(not ok and env._G.bad==nil);assert(#retained==1 and allzero(retained[1]))')

    def test_bootstrap_checksum_failure_erases_its_allocated_buffer(self):
        original=vm.seal_vm_blob
        def corrupt(raw,seed,stride):return original(raw[:-1]+bytes([raw[-1]^1]),seed,stride)
        with patch.object(vm,'seal_vm_blob',side_effect=corrupt):payload=vm.obfuscate_vm(b'_G.bad=true;return 7')
        self.run_payload(payload,'','local ok,e=pcall(f);assert(not ok and tostring(e):find("invalid bytecode",1,true));assert(env._G.bad==nil);assert(#retained==1 and allzero(retained[1]))')

    def test_middecode_error_erases_partial_plaintext(self):
        payload=vm.obfuscate_vm(b'_G.bad=true;return 7').decode()
        tokens=vm.tokenize(payload.split(']] ',1)[1]);token=next(t for t in tokens if t.kind=='string'and '\\'not in t.text)
        damaged=token.text[:10001]+'.'+token.text[10002:]
        payload=payload.replace(token.text,damaged,1).encode()
        self.run_payload(payload,'','local ok=pcall(f);assert(not ok and env._G.bad==nil);assert(#retained==1 and allzero(retained[1]))')

    def test_closures_and_yields_survive_envelope_cleanup(self):
        payload=vm.obfuscate_vm(b'local n=3;return function()n+=1;coroutine.yield(n);return n+1 end')
        self.run_payload(payload,'','local g=f();assert(allzero(retained[1]));local c=coroutine.create(g);local ok,a=coroutine.resume(c);assert(ok and a==4);local yes,b=coroutine.resume(c);assert(yes and b==5);assert(allzero(retained[1]))')

    def test_missing_fill_fails_before_user_effects(self):
        payload=vm.obfuscate_vm(b'_G.bad=true;return 7')
        self.run_payload(payload,'env.buffer.fill=nil;','local ok,e=pcall(f);assert(not ok and tostring(e):find("buffer.fill required",1,true));assert(env._G.bad==nil and #retained==0)')

    def test_hooked_fill_captures_masked_snapshot_not_plain_header(self):
        payload=vm.obfuscate_vm(b'return "SNAPSHOT_VISIBLE_714"')
        setup='''local snapshot=nil;
env.buffer.fill=function(b,offset,value,count)
 if snapshot==nil and #retained>0 and b==retained[1] then snapshot=buffer.tostring(b)end;
 return buffer.fill(b,offset,value,count)
end;env.observe=function()assert(snapshot~=nil and #snapshot>=141256);assert(string.byte(snapshot,1)~=7);assert(allzero(retained[1]))end;
'''
        self.run_payload(payload,setup,'assert(f()=="SNAPSHOT_VISIBLE_714");env.observe()')

    def test_host_noop_fill_defeats_erasure_explicit_counterexample(self):
        payload=vm.obfuscate_vm(b'return 37')
        self.run_payload(payload,'env.buffer.fill=function()end;','assert(f()==37);assert(not allzero(retained[1]))')

    def test_numerics_binary_strings_and_nil_arity_preserved(self):
        payload=vm.obfuscate_vm(b'return 0,7.25,1e999,-1e999,"\\000\\255--",false,nil')
        self.run_payload(payload,'','local q=table.pack(f());assert(q.n==7 and q[1]==0 and q[2]==7.25 and q[3]==math.huge and q[4]==-math.huge and q[5]=="\\000\\255--" and q[6]==false and q[7]==nil);assert(allzero(retained[1]))')


if __name__=='__main__':unittest.main()
