"""Canonical Base85 transport and bounded cosmetic junk, not encryption/DRM."""
import base64
from pathlib import Path
import random
import subprocess
import tempfile
import unittest
from unittest.mock import patch
from catlog import vm_obfuscator as vm
from catlog.generic.lexer import tokenize
from tests import test_vm_obfuscator as vt


def output_profile(payload):
    profiles=[]
    for token in tokenize(payload.decode().split(']] ',1)[1]):
        if token.kind=='string' and len(token.value)==106:
            try:vm.transport_parameters(token.value)
            except ValueError:continue
            profiles.append(token.value)
    assert len(profiles)==1
    return profiles[0]


def decode_output(payload):
    blobs=[t.value for t in tokenize(payload.decode().split(']] ',1)[1]) if t.kind=='string' and '\\' not in t.text]
    assert len(blobs)==1
    return vm.decode_custom_transport(blobs[0].decode(),output_profile(payload))


class Base85Tests(unittest.TestCase):
    def runtime_vectors(self,valid=(),invalid=()):
        method=vm._TABLE_METHODS.split(',\n__cm_unseal=',1)[0]
        code='local host={'+method+'};local api={read=buffer.readu8,read32=buffer.readu32,write=buffer.writeu8,xor=bit32.bxor,byte=string.byte,create=buffer.create,floor=math.floor,tostring=buffer.tostring};'
        alphabet=vm.decimal_literal(vm.BASE85_ALPHABET)
        for raw in valid:
            encoded=vm.encode_base85(raw)
            code+='assert(host:__cm_base85(api,'+vm.decimal_literal(encoded.encode())+','+alphabet+','+str(len(raw))+',function() error("invalid",0) end)=='+vm.decimal_literal(raw)+');'
        for text,length in invalid:
            code+='do local ok,e=pcall(host.__cm_base85,host,api,'+vm.decimal_literal(text.encode())+','+alphabet+','+str(length)+',function() error("invalid",0) end);assert(not ok and tostring(e):find("invalid",1,true),tostring(e));end;'
        with tempfile.TemporaryDirectory() as td:
            p=Path(td)/'vectors.luau';p.write_text(code)
            r=subprocess.run([str(vt.ROOT/'lune'),'run',str(p)],capture_output=True,text=True,timeout=25)
        self.assertEqual(r.returncode,0,r.stdout+r.stderr)

    def test_python_vectors_match_standard_base85(self):
        rng=random.Random(730)
        for n in [*range(101),255,256,257,4095,4096,65537]:
            raw=rng.randbytes(n)
            with self.subTest(n=n):
                encoded=vm.encode_base85(raw)
                self.assertEqual(encoded,base64.b85encode(raw).decode())
                self.assertEqual(vm.decode_base85(encoded),raw)
                self.assertEqual(len(encoded),n+(n+3)//4)

    def test_all_byte_values_and_partial_groups_decode_in_luau(self):
        rng=random.Random(731)
        self.runtime_vectors(valid=[b'',b'\x00',b'\0'*2,b'\0'*3,b'\0'*4,b'\xff'*4,bytes(range(256)),*[rng.randbytes(n) for n in range(1,42)],rng.randbytes(65537)])

    def test_invalid_symbols_whitespace_and_unicode_rejected(self):
        for text in [' ', '00 00','00/00','00:00','00"00','00\\00','00é00']:
            with self.subTest(text=text):
                with self.assertRaises(ValueError):vm.decode_base85(text)
        self.runtime_vectors(invalid=[('00 00',4),('00/00',4),('00:00',4),('00"00',4),('00\\00',4)])

    def test_single_digit_and_mod_five_one_length_rejected(self):
        for text in ['0','000000','0'*11]:
            with self.subTest(text=text):
                with self.assertRaises(ValueError):vm.decode_base85(text)
        self.runtime_vectors(invalid=[('0',1),('000000',5),('0'*11,9)])

    def test_overflow_and_noncanonical_tails_rejected(self):
        for text in ['~~~~~','~~~~','~~~','~~','01','001','0001']:
            with self.subTest(text=text):
                with self.assertRaises(ValueError):vm.decode_base85(text)
        self.runtime_vectors(invalid=[('~~~~~',4),('~~~~',3),('~~~',2),('~~',1),('01',1),('001',2),('0001',3)])

    def test_declared_length_must_match_exactly(self):
        self.runtime_vectors(invalid=[('00000',3),('00000',5),('00',0),('00',2),('',1),('000',1)])

    def test_limits_checked_before_allocation(self):
        with self.assertRaises(ValueError):vm.decode_base85('0'*(vm.MAX_VM_BLOB+(vm.MAX_VM_BLOB+3)//4+1))
        with self.assertRaises(vm.VMCompileError):vm.encode_base85(b'0'*(vm.MAX_VM_BLOB+1))
        self.runtime_vectors(invalid=[('',-1),('',vm.MAX_VM_BLOB+1),('',4294967295)])

    def test_output_contains_a_real_custom_radix85_literal(self):
        payload=vm.obfuscate_vm(b'return 37');body=payload.decode().split(']] ',1)[1]
        strings=[t for t in tokenize(body) if t.kind=='string']
        blobs=[t for t in strings if '\\' not in t.text]
        self.assertEqual(len(blobs),1)
        sealed=vm.decode_custom_transport(blobs[0].value.decode(),output_profile(payload))
        self.assertGreater(len(sealed),42)
        self.assertNotIn(b'@BLOB@',payload)
        self.assertNotIn(b'@ALPHABET@',payload)
        self.assertEqual(len(payload.splitlines()),1)

    def test_output_custom_transport_is_the_actual_sealed_binary(self):
        captured={};seal=vm.seal_vm_blob
        def wrap(raw,seed,stride):
            captured['blob']=seal(raw,seed,stride);return captured['blob']
        with patch.object(vm,'seal_vm_blob',side_effect=wrap):out=vm.obfuscate_vm(b'return 37')
        blobs=[t.value for t in tokenize(out.decode().split(']] ',1)[1]) if t.kind=='string' and '\\' not in t.text]
        self.assertEqual(vm.decode_custom_transport(blobs[0].decode(),output_profile(out)),captured['blob'])

    def test_corrupted_base85_literal_fails_before_user_effects(self):
        source=b'_G.bad=true;return 37';out=vm.obfuscate_vm(source).decode();start=out.index(']] ')+3
        token=next(t for t in tokenize(out[start:]) if t.kind=='string' and '\\' not in t.text)
        malformed=out[:start+token.start]+'"'+'.'+token.text[2:]+out[start+token.end:]
        # A dot is deliberately not in the RFC-1924 Base85 alphabet.
        r=vt.VMTests().execute(source,'local ok,e=pcall(f);assert(not ok and tostring(e):find("invalid bytecode",1,true),tostring(e));assert(env._G.bad==nil)',payload=malformed.encode())
        self.assertEqual(r.returncode,0,r.stdout+r.stderr)

    def test_junk_budget_is_small_and_has_no_external_api_calls(self):
        for _ in range(25):
            methods,cold=vm.junk_code()
            with self.subTest():
                self.assertGreaterEqual(methods.count('=function('),8)
                self.assertLessEqual(methods.count('=function('),12)
                self.assertGreaterEqual(cold.count('do local'),3)
                self.assertLessEqual(cold.count('do local'),5)
                self.assertLess(len(methods)+len(cold),8192)
                for forbidden in ['getfenv','__cm_env','buffer','require','loadstring','while','error','print']:
                    self.assertNotIn(forbidden,methods+cold)

    def test_junk_presence_does_not_change_results(self):
        source=b'local x=4;local function g(n) x+=n;return x end;return g(3),g(2),nil,false'
        for _ in range(8):
            with self.subTest():
                r=vt.VMTests().execute(source,'local q=table.pack(f());assert(q.n==4 and q[1]==7 and q[2]==9 and q[3]==nil and q[4]==false)')
                self.assertEqual(r.returncode,0,r.stdout+r.stderr)

    def test_plain_base85_can_contain_comment_like_symbols(self):
        raw=base64.b85decode(b'--000');self.assertEqual(vm.encode_base85(raw),'--000')
        self.runtime_vectors(valid=[raw])

    def test_revision_is_separate_from_binary_version(self):
        self.assertEqual(vm.ENGINE_REVISION,'7.15')
        self.assertEqual(vm.pack_vm_manifest(vm.make_vm_manifest(vm.compile_program(b'return 1')))[0],7)

    def test_expanded_junk_minimum_and_maximum_budgets(self):
        for maximum in [False,True]:
            with self.subTest(maximum=maximum):
                with patch.object(vm.secrets,'randbelow',side_effect=lambda n:n-1 if maximum else 0):methods,cold=vm.junk_code()
                self.assertEqual(methods.count('=function('),12 if maximum else 8)
                self.assertEqual(cold.count('do local'),5 if maximum else 3)
                self.assertLess(len(methods)+len(cold),8192)

    def test_expanded_junk_has_unique_mixed_keys(self):
        import re
        for _ in range(40):
            methods,_=vm.junk_code()
            numeric=re.findall(r'\[([0-9]+)\]=function',methods)
            named=re.findall(r'(__cm_noise_[0-9]+)=function',methods)
            self.assertEqual(len(numeric),len(set(numeric)))
            self.assertEqual(len(named),len(set(named)))
            self.assertGreaterEqual(len(numeric),4);self.assertGreaterEqual(len(named),4)

    def test_expanded_junk_functions_are_bounded_and_side_effect_free(self):
        methods,cold=vm.junk_code()
        code='local sentinel=71;local host={'+methods+'};'+cold+'assert(sentinel==71);local count=0;for _,fn in host do count+=1;for _,v in {-1,0,1,60000,9000000} do local n=fn(host,v);assert(type(n)=="number" and n>=0 and n<65521) end end;assert(count>=8 and count<=12)'
        with tempfile.TemporaryDirectory() as td:
            p=Path(td)/'junk.luau';p.write_text(code)
            r=subprocess.run([str(vt.ROOT/'lune'),'run',str(p)],capture_output=True,text=True,timeout=10)
        self.assertEqual(r.returncode,0,r.stdout+r.stderr)

    def test_expanded_junk_varies_between_builds(self):
        chunks={vm.junk_code() for _ in range(20)}
        self.assertEqual(len(chunks),20)
