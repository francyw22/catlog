"""Stateful radix85 and executable bootstrap stages; not secrecy guarantees."""
from pathlib import Path
import random
import struct
import subprocess
import tempfile
import unittest
import zlib
from catlog import vm_obfuscator as vm
from tests import test_vm_obfuscator as vt
from tests.test_vm_base85 import output_profile,decode_output


class CustomTransportTests(unittest.TestCase):
    def test_python_vectors_random_profiles_and_partial_words(self):
        rng=random.Random(713)
        for size in [*range(42),255,256,257,4095,65537]:
            raw=rng.randbytes(size)
            for _ in range(3):
                profile=vm.new_transport_profile(size);encoded=vm.encode_custom_transport(raw,profile)
                self.assertEqual(len(encoded),((size+3)//4)*5)
                self.assertEqual(vm.decode_custom_transport(encoded,profile),raw)

    def test_all_byte_values_and_edge_words(self):
        for raw in (bytes(range(256)),b'\0'*16,b'\xff'*16,struct.pack('<4I',0,1,2**31,2**32-1)):
            p=vm.new_transport_profile(len(raw));self.assertEqual(vm.decode_custom_transport(vm.encode_custom_transport(raw,p),p),raw)

    def test_profile_generation_varies_alphabet_order_and_state(self):
        profiles=[vm.new_transport_profile(32)for _ in range(20)]
        self.assertEqual(len(set(profiles)),20)
        self.assertGreater(len({p[:85]for p in profiles}),1)
        self.assertGreater(len({p[85:90]for p in profiles}),1)
        self.assertGreater(len({p[90:94]for p in profiles}),1)

    def test_feedback_actually_changes_following_words(self):
        p=vm.new_transport_profile(16);a=vm.encode_custom_transport(b'\0'*16,p);b=vm.encode_custom_transport(b'\1'+b'\0'*15,p)
        for offset in (0,5,10,15):self.assertNotEqual(a[offset:offset+5],b[offset:offset+5])

    def test_overflow_unknown_symbols_length_and_unicode_rejected(self):
        p=vm.new_transport_profile(4)
        for text in (chr(p[84])*5,'.'*5,'0'*4,'0'*6,'é'*5):
            with self.subTest(text=text):
                with self.assertRaises(ValueError):vm.decode_custom_transport(text,p)

    def test_profile_shape_and_duplicate_alphabet_or_order_rejected(self):
        p=vm.new_transport_profile(4)
        bad=[b'',p[:-1],p+b'x',bytes([p[1]])+p[1:],p[:85]+bytes([p[86]])+p[86:],p[:85]+b'\5'+p[86:],b'.'+p[1:],p[:94]+struct.pack('<I',2)+p[98:],p[:102]+struct.pack('<I',vm.MAX_VM_BLOB+1)]
        for profile in bad:
            with self.subTest(profile=profile.hex()[:20]):
                with self.assertRaises(ValueError):vm.transport_parameters(profile)

    def test_encode_length_and_profile_limits(self):
        with self.assertRaises(ValueError):vm.encode_custom_transport(b'a',vm.new_transport_profile(2))
        for length in (-1,vm.MAX_VM_BLOB+1):
            with self.assertRaises(ValueError):vm.new_transport_profile(length)

    def test_nonzero_partial_word_padding_is_rejected(self):
        p=vm.new_transport_profile(4);encoded=vm.encode_custom_transport(b'abcz',p);p=p[:102]+struct.pack('<I',3)
        with self.assertRaisesRegex(ValueError,'noncanonical'):vm.decode_custom_transport(encoded,p)

    def test_actual_luau_bootstrap_vectors_include_fused_unseal_and_checksums(self):
        rng=random.Random(714);methods=vm._CUSTOM_METHODS.replace('@CANONICAL@',vm.BASE85_ALPHABET.decode())+','+vm.custom_bootstrap_method()
        code='local host={'+methods+'};local api={byte=string.byte,create=buffer.create,floor=math.floor,xor=bit32.bxor,write=buffer.writeu8,freeze=table.freeze,clear=buffer.fill,protected=pcall};local function bad() error("invalid bytecode",0)end;'
        for size in (0,1,2,3,4,5,255,256,513,65537):
            raw=rng.randbytes(size);sealed=vm.seal_vm_blob(raw,73,111);p=vm.new_transport_profile(size);encoded=vm.encode_custom_transport(sealed,p)
            code+='do local b,a,z,h=host:__cm_transport_boot(api,'+vm.decimal_literal(encoded.encode())+','+vm.decimal_literal(p)+f',{size},73,111,{zlib.adler32(raw)&0xffffffff},{vm.fnv1a32(raw)},bad);assert(buffer.tostring(b)=='+vm.decimal_literal(raw)+');end;'
        with tempfile.TemporaryDirectory() as td:
            path=Path(td)/'vectors.luau';path.write_text(code)
            r=subprocess.run([str(vt.ROOT/'lune'),'run',str(path)],capture_output=True,text=True,timeout=30)
        self.assertEqual(r.returncode,0,r.stdout+r.stderr)

    def test_bootstrap_is_real_repeated_execution_not_dead_text(self):
        source=b'return 37';payload=vm.obfuscate_vm(source)
        setup='''local counters={};env.table=table.clone(table);
env.table.freeze=function(t)
 local count=0;local eligible=true;for k,v in t do count+=1;if type(k)~="number" or type(v)~="function" then eligible=false end end;
 if eligible and count==3 then local counts={};table.insert(counters,counts);for k,v in t do counts[k]=0;t[k]=function(...)counts[k]+=1;return v(...)end end end;
 return table.freeze(t)
end;
'''
        tail='''assert(f()==37);local found=false;for _,t in counters do for _,n in t do if n>100 then found=true end end end;assert(found,"decode state must run repeatedly");'''
        self.execute_instrumented(payload,setup,tail)

    def execute_instrumented(self,payload,setup,tail):
        with tempfile.TemporaryDirectory() as td:
            program=Path(td)/'program.lua';program.write_bytes(payload)
            driver=Path(td)/'driver.luau';driver.write_text(vt.ADAPTER.replace('local f=luau.load',setup+'local f=luau.load')+tail)
            r=subprocess.run([str(vt.ROOT/'lune'),'run',str(driver),str(program)],capture_output=True,text=True,timeout=20)
        self.assertEqual(r.returncode,0,r.stdout+r.stderr)

    def test_bootstrap_does_not_materialize_sealed_envelope_string(self):
        payload=vm.obfuscate_vm(b'return 37')
        setup='''local copies={};local images={};env.buffer=table.clone(buffer);
env.buffer.fromstring=function(s)table.insert(copies,#s);return buffer.fromstring(s)end;
env.buffer.tostring=function(b)table.insert(images,buffer.len(b));return buffer.tostring(b)end;
'''
        tail='assert(f()==37);assert(#copies==1 and #images==1);assert(copies[1]<1000 and images[1]<1000)'
        self.execute_instrumented(payload,setup,tail)

    def test_modified_profile_rejected_before_user_effects(self):
        source=b'_G.bad=true;return 7';payload=vm.obfuscate_vm(source);profile=output_profile(payload)
        bad=bytes([profile[1]])+profile[1:];needle=vm.decimal_literal(profile).encode();self.assertIn(needle,payload)
        modified=payload.replace(needle,vm.decimal_literal(bad).encode(),1)
        r=vt.VMTests().execute(source,'local ok,e=pcall(f);assert(not ok and tostring(e):find("invalid bytecode",1,true));assert(env._G.bad==nil)',payload=modified)
        self.assertEqual(r.returncode,0,r.stdout+r.stderr)

    def test_encoded_output_decodes_back_to_actual_sealed_blob(self):
        for _ in range(4):
            payload=vm.obfuscate_vm(b'return "custom713"');self.assertGreaterEqual(len(decode_output(payload)),vm.MIN_REFERENCE_BLOB)

    def test_bootstrap_state_ids_and_physical_layout_vary(self):
        self.assertEqual(len({vm.custom_bootstrap_method()for _ in range(20)}),20)


if __name__=='__main__':unittest.main()
