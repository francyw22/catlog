"""Two non-cryptographic checksums are still not authenticity/DRM."""
from pathlib import Path
import random
import subprocess
import tempfile
import unittest
from unittest.mock import patch
import zlib
from catlog import vm_obfuscator as vm
from tests import test_vm_obfuscator as vt


def adler_neutral_padding_edit(raw):
    data=bytearray(raw)
    for i in range(len(data)-100,len(data)-2):
        if data[i]<255 and data[i+1]>=2 and data[i+2]<255:
            data[i]+=1;data[i+1]-=2;data[i+2]+=1
            changed=bytes(data)
            assert zlib.adler32(changed)==zlib.adler32(raw)
            assert vm.fnv1a32(changed)!=vm.fnv1a32(raw)
            return changed
    raise AssertionError('no suitable padding bytes')


class DualChecksumTests(unittest.TestCase):
    def reject(self,payload):
        r=vt.VMTests().execute(b'','local ok,e=pcall(f);assert(not ok and tostring(e):find("invalid bytecode",1,true),tostring(e));assert(env._G.bad==nil)',payload=payload)
        self.assertEqual(r.returncode,0,r.stdout+r.stderr)

    def test_known_fnv1a_vectors(self):
        for data,expected in [(b'',0x811c9dc5),(b'a',0xe40c292c),(b'foobar',0xbf9cf968),(b'hello',0x4f9f2cab),(b'hello world',0xd58b3fa7)]:
            with self.subTest(data=data):self.assertEqual(vm.fnv1a32(data),expected)

    def test_luau_exact_split_multiply_matches_integer_reference_at_boundaries(self):
        rng=random.Random(760)
        cases=[(h,b) for h in [0,1,255,65535,16777215,2147483647,2147483648,4294967295] for b in [0,1,127,255]]
        cases.extend((rng.getrandbits(32),rng.randrange(256)) for _ in range(1000))
        code=''
        for h,b in cases:
            expected=((h^b)*16777619)&0xffffffff
            code+=f'do local h=bit32.bxor({h},{b});h=(h*403+(h%256)*16777216)%4294967296;assert(h=={expected}) end;'
        with tempfile.TemporaryDirectory() as td:
            p=Path(td)/'vectors.luau';p.write_text(code)
            r=subprocess.run([str(vt.ROOT/'lune'),'run',str(p)],capture_output=True,text=True,timeout=15)
        self.assertEqual(r.returncode,0,r.stdout+r.stderr)

    def test_fnv_streaming_across_chunk_boundaries(self):
        data=random.Random(761).randbytes(4097)
        for chunk in [1,2,3,64,127,256,4096,9999]:
            value=2166136261
            for at in range(0,len(data),chunk):value=vm.fnv1a32(data[at:at+chunk],value)
            with self.subTest(chunk=chunk):self.assertEqual(value,vm.fnv1a32(data))

    def test_actual_luau_unsealer_carries_fnv_and_adler_between_blocks(self):
        method=vm._TABLE_METHODS.split('__cm_unseal=',1)[1].split(',\n__cm_same=',1)[0]
        host='local host={__cm_unseal='+method+'};local api={read=buffer.readu8,write=buffer.writeu8,xor=bit32.bxor};'
        rng=random.Random(762);code=host
        for size,chunk in [(0,64),(1,1),(255,17),(256,64),(513,127),(65537,192)]:
            raw=rng.randbytes(size);sealed=vm.seal_vm_blob(raw,73,111)
            code+='do local b=buffer.fromstring('+vm.decimal_literal(sealed)+');local at,prev,aa,zz,h=0,0,1,0,2166136261;'
            code+=f'while at<{size} do at,prev,aa,zz,h=host:__cm_unseal(api,b,at,math.min(at+{chunk},{size}),73,111,prev,aa,zz,h) end;'
            code+=f'assert(h=={vm.fnv1a32(raw)} and zz*65536+aa=={zlib.adler32(raw)&0xffffffff});'
            code+='assert(buffer.tostring(b)=='+vm.decimal_literal(raw)+');end;'
        with tempfile.TemporaryDirectory() as td:
            p=Path(td)/'unseal.luau';p.write_text(code)
            r=subprocess.run([str(vt.ROOT/'lune'),'run',str(p)],capture_output=True,text=True,timeout=20)
        self.assertEqual(r.returncode,0,r.stdout+r.stderr)

    def test_adler_neutral_padding_corruption_now_rejected_before_user_effects(self):
        original=vm.seal_vm_blob
        def seal(raw,seed,stride):return original(adler_neutral_padding_edit(raw),seed,stride)
        with patch.object(vm,'seal_vm_blob',side_effect=seal):out=vm.obfuscate_vm(b'_G.bad=true;return 42')
        self.reject(out)

    def test_wrong_fnv_expected_value_fails_closed(self):
        original=vm.fnv1a32
        with patch.object(vm,'fnv1a32',side_effect=lambda raw:original(raw)^1):out=vm.obfuscate_vm(b'_G.bad=true;return 42')
        self.reject(out)

    def test_adler_is_not_replaced_by_fnv(self):
        original=zlib.adler32
        with patch.object(vm.zlib,'adler32',side_effect=lambda *args:original(*args)^1):out=vm.obfuscate_vm(b'_G.bad=true;return 42')
        self.reject(out)

    def test_coherent_rewrite_of_padding_and_expected_hash_is_not_authentication(self):
        original_seal=vm.seal_vm_blob;original_fnv=vm.fnv1a32;capture={}
        # Change padding while retaining Adler, and recalculate the FNV value in the file.
        # Passing this deliberately demonstrates the stated client-side limitation.
        def seal(raw,seed,stride):
            data=bytearray(raw)
            for i in range(len(data)-100,len(data)-2):
                if data[i]<255 and data[i+1]>=2 and data[i+2]<255:
                    data[i]+=1;data[i+1]-=2;data[i+2]+=1;break
            changed=bytes(data);assert zlib.adler32(changed)==zlib.adler32(raw)
            capture['changed']=changed
            return original_seal(changed,seed,stride)
        with patch.object(vm,'seal_vm_blob',side_effect=seal),patch.object(vm,'fnv1a32',side_effect=lambda raw:original_fnv(capture['changed'])):
            out=vm.obfuscate_vm(b'return 42')
        r=vt.VMTests().execute(b'return 42','assert(f()==42)',payload=out)
        self.assertEqual(r.returncode,0,r.stdout+r.stderr)

    def test_revision_and_reference_profile_are_preserved(self):
        out=vm.obfuscate_vm(b'return nil,false')
        self.assertEqual(vm.ENGINE_REVISION,'7.15')
        self.assertGreaterEqual(len(out),278043)
        self.assertEqual(len(out.splitlines()),1)
        self.assertNotIn(b'@FNV@',out)
        r=vt.VMTests().execute(b'return nil,false','local q=table.pack(f());assert(q.n==2 and q[1]==nil and q[2]==false)',payload=out)
        self.assertEqual(r.returncode,0,r.stdout+r.stderr)
