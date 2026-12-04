"""Representation hardening: defeats the old 255-key XOR sweep, not a full dump."""
import base64
import random
import unittest
from unittest.mock import patch
from catlog import vm_obfuscator as vm
from tests import test_vm_lazy_strings as lazy


class StringStreamTests(unittest.TestCase):
    def test_xtea_zero_key_known_answer(self):
        self.assertEqual(vm.xtea_block(0,0,(0,0,0,0)),(0xdee9d4d8,0xf7131ed9))

    def test_xtea_word_overflow_known_answer_repeated(self):
        self.assertEqual(vm.xtea_block(0,0,(0,0,0,0)),vm.xtea_block(0,0,[0,0,0,0]))
        a,b=vm.xtea_block(0xffffffff,0xffffffff,(0xffffffff,)*4)
        self.assertTrue(0<=a<=0xffffffff and 0<=b<=0xffffffff)

    def test_roundtrip_binary_boundaries_and_lengths(self):
        rng=random.Random(78)
        for length in [0,1,7,8,9,15,16,17,255,256,1025]:
            with self.subTest(length=length):
                raw=rng.randbytes(length);keys=[rng.getrandbits(32) for _ in range(3)];extra=rng.getrandbits(32)
                cipher=vm.mask_string(raw,17,keys,extra,255)
                self.assertEqual(len(cipher),length)
                self.assertEqual(vm.mask_string(cipher,17,keys,extra,255),raw)

    def test_constant_slot_and_counter_separate_streams(self):
        raw=b'\0'*32;keys=[1,2,3]
        a=vm.mask_string(raw,1,keys,4,5);b=vm.mask_string(raw,2,keys,4,5)
        self.assertNotEqual(a,b)
        self.assertEqual(len({a[i:i+8] for i in range(0,32,8)}),4)

    def test_all_key_words_influence_representation(self):
        base=vm.mask_string(b'A'*24,1,[0,0,0],0,1)
        for i in range(4):
            keys=[0,0,0,0];keys[i]=1
            self.assertNotEqual(base,vm.mask_string(b'A'*24,1,keys[:3],keys[3],1))

    def test_old_single_byte_sweep_fails_for_fixed_vector(self):
        raw=b'OLD_XOR_RECOVERY_SENTINEL_78';cipher=vm.mask_string(raw,8,[1,2,3],4,5)
        self.assertNotIn(raw,[bytes(b^key for b in cipher) for key in range(256)])

    def test_embedded_keys_still_allow_static_recovery(self):
        raw=b'PRIVILEGED_STATIC_RECOVERY_78'
        manifest=vm.make_vm_manifest(vm.compile_program(b'return "'+raw+b'"'))
        for i,(kind,value) in enumerate(manifest['k'],1):
            if kind=='s':
                recovered=vm.mask_string(base64.b64decode(value),i,manifest['x'],manifest['q'][1],manifest['s'])
                self.assertEqual(recovered,raw)

    def test_python_luau_agree_on_all_bytes_and_partial_blocks(self):
        for length in [1,7,8,9,255,256,263]:
            raw=(bytes(range(256))*2)[:length]
            source=b'return '+vm.decimal_literal(raw).encode()
            with self.subTest(length=length):
                lazy.LazyStringTests().execute(source,'assert(f()=='+vm.decimal_literal(raw)+')')

    def test_zero_key_words_match_runtime(self):
        source=b'return "zero-key-78-boundary"'
        with patch.object(vm.secrets,'randbits',return_value=0):
            lazy.LazyStringTests().execute(source,'assert(f()=="zero-key-78-boundary")')

    def test_shift_primitives_captured_before_native_callback(self):
        source=b'observe("first");return "SECOND_CALLBACK_SENTINEL_78"'
        tail='''
env.observe=function()
 env.bit32=table.clone(bit32)
 env.bit32.lshift=function()error("MUTATED_SHIFT")end
 env.bit32.rshift=env.bit32.lshift;env.bit32.band=env.bit32.lshift
end
assert(f()=="SECOND_CALLBACK_SENTINEL_78")
'''
        lazy.LazyStringTests().execute(source,tail)

    def test_no_plaintext_in_serialized_manifest(self):
        raw=b'NO_PLAIN_SERIALIZED_SENTINEL_78'
        manifest=vm.make_vm_manifest(vm.compile_program(b'return "'+raw+b'"'))
        self.assertNotIn(raw,vm.pack_vm_manifest(manifest))

    def test_repeated_compilation_changes_stream(self):
        program=vm.compile_program(b'return "same-string-78"')
        ciphers=[]
        for _ in range(4):
            manifest=vm.make_vm_manifest(program)
            ciphers.append(next(value for kind,value in manifest['k'] if kind=='s'))
        self.assertEqual(len(set(ciphers)),4)


if __name__=='__main__':unittest.main()
