"""VM-only numeric lexing, Luau uint64 saturation and reachable handler emission."""
import hashlib
import json
from pathlib import Path
import random
from types import SimpleNamespace
import unittest
from unittest.mock import AsyncMock, patch

from catlog import vm_obfuscator as vm
from catlog.generic.lexer import tokenize
from bot.runner import run_obfuscation
from tests import test_vm_obfuscator as vm_tests


class NumericTests(unittest.TestCase):
    def check(self,source,tail):
        r=vm_tests.VMTests().execute(source,tail)
        self.assertEqual(r.returncode,0,r.stdout+r.stderr)

    def differential(self,source):
        self.check(source,'local native=luau.load('+json.dumps(source)+',{environment=makeenv()});'
                   'local a=table.pack(f());local b=table.pack(native());assert(a.n==b.n,"arity");'
                   'for i=1,a.n do assert(a[i]==b[i],"return "..i..": "..tostring(a[i]).." ~= "..tostring(b[i])) end')

    def test_binary_and_hex_integer_literals(self):
        self.differential('return 0b1010,0B1010,0b0,0b1,0xAbCd,0XFF,0x0')

    def test_separators_in_decimal_integer_fraction_and_exponent(self):
        self.differential('return 1_000,1_2.3_4e+1_0,.1_5,1_2e-2,3_4.5_6E-1,1_0.')

    def test_permissive_separator_placements_match_luau(self):
        self.differential('return 1__0,1_,0b_1,0b1_,0x_FF,0xA__B,1_e2,1e_2,1e+_2,1_.2,1._2')

    def test_uint64_saturation_binary_and_hex_instead_of_unbounded_integer(self):
        for literal in ['0b'+'1'*64,'0b1'+'0'*64,'0b'+'1'*130,'0x'+'F'*16,'0x1'+'0'*16,'0x'+'A'*128]:
            with self.subTest(literal=literal):self.differential('return '+literal+',-'+literal)

    def test_uint64_edge_rounding_near_2pow53(self):
        for value in [2**53-1,2**53,2**53+1,2**63-1,2**64-1]:
            with self.subTest(value=value):self.differential('return '+hex(value)+','+bin(value))

    def test_long_leading_zeros_do_not_trigger_spurious_saturation(self):
        self.differential('return 0x'+'0'*150+'FF,0b'+'0'*150+'101')

    def test_separated_numbers_in_loops_mixed_tables_and_conditionals(self):
        self.differential('local t={0b1,x=0xF_F,2_0};local n=0;for i=0b1,1_0 do n+=i end;return n,t[1],t[2],t.x,if n>0b10 then 1_0 else 2_0')

    def test_literal_text_in_strings_comments_and_keys_not_rewritten(self):
        self.differential('-- 0b1111 1_000\nlocal t={name="0b1111 1_000",["0xFF_FF"]=7};return t.name,t["0xFF_FF"],[=[0b101_001]=],0b10')

    def test_token_source_positions_survive_fragment_merging(self):
        source='local a=0b1_01;local b=1_e+_2;return a,b'
        tokens=vm.tokenize_vm(source)
        for token in tokens:self.assertEqual(source[token.start:token.end],token.text)
        self.assertEqual([t.text for t in tokens if t.kind=='number'],['0b1_01','1_e+_2'])

    def test_merging_does_not_cross_whitespace_or_comments(self):
        for source in [b'return 0 b10',b'return 0--break\nb10',b'return 1 _000',b'return 1e --comment\n2']:
            with self.subTest(source=source),self.assertRaises(vm.VMCompileError):vm.obfuscate_vm(source)

    def test_diagnostic_line_after_number_merging(self):
        with self.assertRaisesRegex(vm.VMCompileError,'line 3'):
            vm.obfuscate_vm(b'local a=0b1_01\nlocal b=1_000\nlocal c:number=1')

    def test_invalid_numbers_and_unsupported_hex_floats_fail_closed(self):
        for source in [b'return 0b102',b'return 0b___',b'return 0x___',b'return 1e_',b'return 1e+_',b'return 0x1.8p2']:
            with self.subTest(source=source),self.assertRaises(vm.VMCompileError):vm.obfuscate_vm(source)

    def test_decimal_overflow_preserves_infinity_and_signed_zero(self):
        self.differential('return 1e9_99,-1e9_99,1/(-0_0.0),1/(0_0.0)')

    def test_seeded_numeric_values_match_native(self):
        rng=random.Random(606)
        for i in range(24):
            value=rng.getrandbits(rng.randint(1,90))
            binary='0b'+'_'.join(bin(value)[2:]);hexa='0x'+'_'.join(hex(value)[2:])
            decimal=str(rng.randint(1,10**9));decimal='_'.join(decimal)
            with self.subTest(i=i):self.differential('return '+binary+','+hexa+','+decimal)

    def test_finite_constants_roundtrip_as_exact_ieee754_not_json_numbers(self):
        import base64
        import math
        import struct
        source=b'return 9007199254740991,1.0000000000000002,5e-324,2.2250738585072014e-308,1.7976931348623157e308'
        program=vm.compile_program(source);manifest=vm.make_vm_manifest(program)
        expected={struct.pack('<d',value) for kind,value in program.constants if kind=='num' and math.isfinite(value)}
        actual={base64.b64decode(value) for kind,value in manifest['k'] if kind=='d'}
        self.assertEqual(actual,expected)
        self.assertNotIn('num',[entry[0] for entry in manifest['k']])
        self.differential(source.decode())

    def test_shared_dumper_lexer_is_not_modified(self):
        self.assertEqual([t.text for t in tokenize('return 0b101')],['return','0','b101'])
        self.assertEqual([t.text for t in vm.tokenize_vm('return 0b101')],['return','0b101'])


class HandlerEmissionTests(unittest.TestCase):
    def test_handlers_exactly_match_used_opcodes_across_all_children(self):
        source=b'local function f(n) if n<2 then return n end return f(n-1)+f(n-2) end;return f(6)'
        program=vm.scatter_program(vm.fuse_program(vm.compile_program(source)));used=vm.used_opcodes(program);seen=[]
        class Tracking(dict):
            def __getitem__(self,key):
                seen.append(key);return super().__getitem__(key)
        with patch.object(vm,'_HANDLERS',Tracking(vm._HANDLERS)):
            output=vm.obfuscate_vm(source)
        self.assertEqual(set(seen),used);self.assertEqual(len(seen),len(used))
        r=vm_tests.VMTests().execute(source,'assert(f()==8)',payload=output)
        self.assertEqual(r.returncode,0,r.stdout+r.stderr)

    def test_sample_shrinks_relative_to_full_handler_emission(self):
        source=b'print("hello")'
        # Measure handler pruning independently of the user-requested size floor.
        # Default-profile size and padding are exercised in test_vm_reference_size.
        with patch.object(vm,'MIN_REFERENCE_OUTPUT',0),patch.object(vm,'MIN_REFERENCE_BLOB',0):
            compact=vm.obfuscate_vm(source)
            with patch.object(vm,'used_opcodes',return_value=set(vm.ROLES)):
                complete=vm.obfuscate_vm(source)
        self.assertLess(len(compact),len(complete)-3000)
        self.assertNotIn(b'numeric for requires numbers',compact)
        self.assertNotIn(b'generalized or non-function iteration unsupported',compact)
        self.assertEqual(len(compact.splitlines()),1)
        r=vm_tests.VMTests().execute(source,'f()',payload=compact)
        self.assertEqual(r.returncode,0,r.stdout+r.stderr);self.assertEqual(r.stdout,'hello\n')

    def test_omitting_handlers_does_not_disable_instruction_checksum(self):
        source=b'_G.bad=true;return 42';manifest=vm.make_vm_manifest(vm.compile_program(source));manifest['h']^=1
        with patch.object(vm,'make_vm_manifest',return_value=manifest):payload=vm.obfuscate_vm(source)
        r=vm_tests.VMTests().execute(source,'local ok,e=pcall(f);assert(not ok and tostring(e):find("invalid bytecode",1,true) and env._G.bad==nil)',payload=payload)
        self.assertEqual(r.returncode,0,r.stdout+r.stderr)


class NumericWorkerTests(unittest.IsolatedAsyncioTestCase):
    async def test_worker_compiles_new_numbers_without_running(self):
        r=await run_obfuscation(b'local n=0b1_01+1_000;error("DO_NOT_EXECUTE_NUMERIC_SAMPLE");return n',timeout=15)
        self.assertTrue(r.ok,r.status);self.assertIn('VM v7',r.status)
        self.assertNotIn(b'DO_NOT_EXECUTE_NUMERIC_SAMPLE',r.output)
        self.assertNotIn(b'loadstring',r.output);self.assertEqual(len(r.output.splitlines()),1)

    async def test_v5_report_rejected_with_matching_hashes(self):
        source=b'return 42';payload=b'return 42'
        report={'ok':True,'executed':False,'syntax_validated':True,'version':5,
                'target':'roblox-executor','input_sha256':hashlib.sha256(source).hexdigest(),
                'output_sha256':hashlib.sha256(payload).hexdigest()}
        async def spawn(*cmd,**kwargs):
            (Path(kwargs['cwd'])/'obfuscated.lua').write_bytes(payload)
            return SimpleNamespace(returncode=0,stdout=None,stderr=None,
                communicate=AsyncMock(return_value=(('CATMIO_OBF_RESULT '+json.dumps(report)).encode(),b'')))
        with patch('bot.runner.asyncio.create_subprocess_exec',spawn):r=await run_obfuscation(source)
        self.assertFalse(r.ok);self.assertIsNone(r.output)
        self.assertEqual(r.status,'obfuscation verification failed; no output was sent')
