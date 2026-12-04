"""Requested visual/length profile. Padding and junk are not useful bytecode."""
import base64
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch
from catlog import vm_obfuscator as vm
from catlog.obfuscator import ObfuscationError
from catlog.generic.lexer import tokenize
from tests import test_vm_obfuscator as vt
from tests.test_vm_base85 import decode_output


def transport(payload):
    strings=[t for t in tokenize(payload.decode().split(']] ',1)[1]) if t.kind=='string' and '\\' not in t.text]
    assert len(strings)==1
    return strings[0].value


class ReferenceSizeTests(unittest.TestCase):
    def test_default_output_and_actual_base85_meet_both_floors(self):
        for source in [b'return 42',b'print("hello")',b'local x=1;return function(n) x+=n;return x end']:
            with self.subTest(source=source):
                out=vm.obfuscate_vm(source);encoded=transport(out)
                self.assertGreaterEqual(len(out),278043)
                self.assertGreaterEqual(len(encoded),176570)
                self.assertLess(len(out),280043)
                self.assertEqual(len(out.splitlines()),1)
                self.assertEqual(len(decode_output(out)),141256)
                self.assertNotIn(b'@CONTENT_LENGTH@',out)
                self.assertNotIn(b'[11111111]=nil',out)

    def test_useful_program_length_stays_distinct_from_padding(self):
        seen={};original=vm.seal_vm_blob
        def seal(raw,seed,stride):seen['raw']=raw;return original(raw,seed,stride)
        program=vm.scatter_program(vm.fuse_program(vm.compile_program(b'return 42')));manifest=vm.make_vm_manifest(program)
        useful=vm.pack_vm_manifest({k:v for k,v in manifest.items() if k!='o'})
        with patch.object(vm,'make_vm_manifest',return_value=manifest),patch.object(vm,'seal_vm_blob',side_effect=seal):out=vm.obfuscate_vm(b'return 42')
        self.assertTrue(seen['raw'].startswith(useful))
        self.assertGreater(len(seen['raw']),len(useful))
        self.assertEqual(len(seen['raw']),vm.MIN_REFERENCE_BLOB)
        r=vt.VMTests().execute(b'return 42','assert(f()==42)',payload=out)
        self.assertEqual(r.returncode,0,r.stdout+r.stderr)

    def test_padding_corruption_is_detected_before_user_effects(self):
        original=vm.seal_vm_blob
        def seal(raw,seed,stride):
            damaged=bytearray(raw);damaged[-1]^=1
            return original(bytes(damaged),seed,stride)
        with patch.object(vm,'seal_vm_blob',side_effect=seal):out=vm.obfuscate_vm(b'_G.bad=true;return 42')
        r=vt.VMTests().execute(b'', 'local ok,e=pcall(f);assert(not ok and tostring(e):find("invalid bytecode",1,true),tostring(e));assert(env._G.bad==nil)',payload=out)
        self.assertEqual(r.returncode,0,r.stdout+r.stderr)

    def test_parser_may_not_consume_padding_as_truncated_program(self):
        original=vm.pack_vm_manifest
        def pack(manifest):return original(manifest)[:-1]
        with patch.object(vm,'pack_vm_manifest',side_effect=pack):out=vm.obfuscate_vm(b'_G.bad=true;return 42')
        r=vt.VMTests().execute(b'', 'local ok,e=pcall(f);assert(not ok and tostring(e):find("invalid bytecode",1,true),tostring(e));assert(env._G.bad==nil)',payload=out)
        self.assertEqual(r.returncode,0,r.stdout+r.stderr)

    def test_large_useful_payload_is_not_truncated_to_reference_base85_size(self):
        source=b'local s="'+b'x'*150000+b'";return #s'
        out=vm.obfuscate_vm(source)
        self.assertGreater(len(transport(out)),vm.MIN_REFERENCE_BASE85)
        r=vt.VMTests().execute(source,'assert(f()==150000)',payload=out)
        self.assertEqual(r.returncode,0,r.stdout+r.stderr)

    def test_program_larger_than_total_floor_is_allowed_to_grow(self):
        source=b'local s="'+b'x'*240000+b'";return #s'
        out=vm.obfuscate_vm(source)
        self.assertGreater(len(out),vm.MIN_REFERENCE_OUTPUT)
        r=vt.VMTests().execute(source,'assert(f()==240000)',payload=out)
        self.assertEqual(r.returncode,0,r.stdout+r.stderr)

    def test_small_output_budget_fails_instead_of_reducing_profile(self):
        for limit in [10,176570,278042]:
            with self.subTest(limit=limit):
                with self.assertRaisesRegex(ObfuscationError,'output exceeds'):vm.obfuscate_vm(b'return 42',max_output=limit)

    def test_size_filler_uses_disjoint_keys_and_bounded_local_work(self):
        import re
        text=vm.reference_size_junk(20000)
        self.assertGreaterEqual(len(text),20000)
        self.assertLess(len(text),22000)
        keys=[int(x) for x in re.findall(r'\[([0-9]+)\]=function',text)]
        self.assertGreater(len(keys),1)
        self.assertEqual(len(keys),len(set(keys)))
        self.assertTrue(all(k>=100000000 for k in keys))
        for name in ['getfenv','loadstring','require','__cm_env','while','buffer']:
            self.assertNotIn(name,text)

    def test_size_filler_functions_have_no_external_side_effects(self):
        text=vm.reference_size_junk(5000)
        code='local sentinel=7;local host={'+text+'};local count=0;for _,fn in host do count+=1;local n=fn(host,3);assert(type(n)=="number" and n>=0 and n<65521) end;assert(sentinel==7 and count>1)'
        with tempfile.TemporaryDirectory() as td:
            p=Path(td)/'junk.luau';p.write_text(code)
            r=subprocess.run([str(vt.ROOT/'lune'),'run',str(p)],capture_output=True,text=True,timeout=10)
        self.assertEqual(r.returncode,0,r.stdout+r.stderr)

    def test_size_filler_request_is_bounded(self):
        self.assertEqual(vm.reference_size_junk(0),'[11111111]=nil')
        for count in [-1,vm.MAX_OUTPUT+1]:
            with self.subTest(count=count):
                with self.assertRaises(vm.VMCompileError):vm.reference_size_junk(count)

    def test_padding_and_filler_vary_across_generations(self):
        a=vm.obfuscate_vm(b'return 42');b=vm.obfuscate_vm(b'return 42')
        self.assertNotEqual(a,b)
        self.assertNotEqual(transport(a),transport(b))

    def test_binary_format_remains_seven_revision_is_separate(self):
        self.assertEqual(vm.ENGINE_REVISION,'7.15')
        self.assertEqual(vm.pack_vm_manifest(vm.make_vm_manifest(vm.compile_program(b'return 42')))[0],7)
