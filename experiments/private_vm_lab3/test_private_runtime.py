"""Targeted observer closures and explicit remaining attack counterexamples."""
import contextlib
import importlib.util
import io
import json
import random
import subprocess
import tempfile
import unittest
from pathlib import Path
import test_streaming_loader as st
import streaming_experiment as lab
import audit_observers as observer
import adapted_static_audit as static
import mutate_sample as mutation

ROOT=Path(__file__).resolve().parent


class PrivateRuntimeTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.temp=tempfile.TemporaryDirectory();cls.root=Path(cls.temp.name)
        cls.sample=cls.root/'sample.lua'
        cls.sample.write_bytes(lab.obfuscate_streaming(b'return 7+5,20-8,19//2,"PRIVATE_VM_TEST".."!"'))
        cls.observation=observer.audit(cls.sample,cls.root/'observed')
        with contextlib.redirect_stdout(io.StringIO()):
            cls.mutation=mutation.create_variants(cls.sample,cls.root/'mutated')
        static.audit(cls.sample,cls.root/'static')

    @classmethod
    def tearDownClass(cls):cls.temp.cleanup()

    def execute(self,path):
        result=subprocess.run([str(st.BASE/'lune'),'run',str(ROOT/'execute_fixture.luau'),str(path)],capture_output=True,text=True,timeout=30)
        self.assertEqual(result.returncode,0,result.stdout+result.stderr)
        return json.loads(result.stdout)

    def test_local_byte_xor_all_65536_pairs(self):
        source=lab.runtime_template();helpers=source[source.index(' local __cm_nibbles='):source.index(' local __cm_private=')]
        st.StreamingLoaderTests().lua(helpers+'for a=0,255 do for b=0,255 do assert(__cm_xorbyte(a,b)==bit32.bxor(a,b))end end;')

    def test_native_xor_observer_sees_no_calls(self):
        self.assertEqual(self.observation['xor_calls'],0)

    def test_program_no_longer_delivered_to_buffer_apis(self):
        for key in ['fromstring_calls','readu32_calls','writeu8_calls']:
            self.assertEqual(self.observation[key],0)

    def test_freeze_never_receives_function_maps(self):
        self.assertEqual(self.observation['function_fields_frozen'],0)

    def test_freeze_wrappers_cannot_dump_validator_or_dispatch_arguments(self):
        self.assertFalse(self.observation['validator_calls'])
        self.assertFalse(self.observation['dispatch_calls'])

    def test_generated_program_runs_when_xor_and_all_buffer_primitives_throw(self):
        setup='''local function deny()error("native XOR/buffer observed")end;
env.bit32=table.clone(bit32);env.bit32.bxor=deny;env.buffer=table.clone(buffer);
for _,key in {"create","fromstring","tostring","readu8","readu32","readf64","writeu8","fill"} do env.buffer[key]=deny end;'''
        st.StreamingLoaderTests().payload('local n=7.25;local function g(x)return n+x end;return g(2),"private".."!"','local a,b=f();assert(a==9.25 and b=="private!")',setup)

    def test_local_two_and_three_operand_xor_matches_reference(self):
        source=lab.runtime_template();helpers=source[source.index(' local __cm_nibbles='):source.index(' local __cm_private=')]
        rng=random.Random(719)
        triples=[(0,0,0),(2**32-1,2**31,1)]+[tuple(rng.randrange(2**32) for _ in range(3)) for _ in range(1000)]
        body=''.join(f'assert(__cm_xor({a},{b})=={a^b});assert(__cm_xor({a},{b},{c})=={a^b^c});' for a,b,c in triples)
        st.StreamingLoaderTests().lua(helpers+body)

    def test_private_storage_and_decoder_not_host_methods_or_fields(self):
        source=lab.runtime_template()
        for exposed in ['__cm_m.program','__cm_m.image','__cm_m.x','__cm_m.y','__cm_m.q','__cm_host:__cm_decode','__cm_host:__cm_same','bit32.bxor','__cm_freeze(__cm_private']:
            self.assertNotIn(exposed,source)
        self.assertIn('local __cm_private={}',source)
        self.assertIn('local function __cm_decode_private',source)

    def test_active_string_still_visible_to_concat_observer(self):
        # Counterexample: necessary materialized plaintext remains observable.
        captured=[bytes.fromhex(s) for s in self.observation['concat_strings']]
        self.assertIn(b'PRIVATE_VM_TEST',captured)
        self.assertIn(b'!',captured)

    def test_adapted_static_decoder_still_recovers_source(self):
        source=(self.root/'static/recovered_equivalent.luau').read_text()
        self.assertIn('PRIVATE_VM_TEST',source)
        self.assertEqual(self.execute(self.sample),self.execute(self.root/'static/recovered_equivalent.luau'))

    def test_offline_repaired_mutation_still_changes_behavior(self):
        before=self.execute(self.sample);after=self.execute(self.root/'mutated/fully_repaired.lua')
        self.assertTrue(before['ok'] and after['ok'])
        self.assertNotEqual(before['values'][0],after['values'][0])
        self.assertEqual(before['values'][1:],after['values'][1:])

    def test_unrepaired_mutation_still_rejected(self):
        result=self.execute(self.root/'mutated/unrepaired.lua')
        self.assertFalse(result['ok']);self.assertIn('invalid bytecode',result['error'])

    def test_outer_only_repaired_mutation_still_rejected(self):
        result=self.execute(self.root/'mutated/outer_only.lua')
        self.assertFalse(result['ok']);self.assertIn('invalid bytecode',result['error'])

    def test_invalid_register_rejected_with_all_checksums_repaired(self):
        result=self.execute(self.root/'mutated/invalid_register_repaired.lua')
        self.assertFalse(result['ok']);self.assertIn('invalid bytecode',result['error'])


if __name__=='__main__':unittest.main()
