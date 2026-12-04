"""Opaque binary transport is reversible; integrity tests are not DRM claims."""
import base64
import copy
import hashlib
import json
from pathlib import Path
import random
import re
import struct
from types import SimpleNamespace
import unittest
from unittest.mock import AsyncMock, patch

from catlog import vm_obfuscator as vm
from catlog.generic.lexer import tokenize
from bot.runner import run_obfuscation
from tests import test_vm_obfuscator as vm_tests


class BinaryTests(unittest.TestCase):
    def execute(self,source,tail,payload=None):
        r=vm_tests.VMTests().execute(source,tail,payload=payload)
        self.assertEqual(r.returncode,0,r.stdout+r.stderr)

    def make(self,source=b'_G.bad=true;return 42'):
        return vm.make_vm_manifest(vm.scatter_program(vm.fuse_program(vm.compile_program(source))))

    def damaged_raw(self,raw):
        source=b'_G.bad=true;return 42'
        with patch.object(vm,'pack_vm_manifest',return_value=bytes(raw)):
            payload=vm.obfuscate_vm(source)
        self.execute(source,'local ok,e=pcall(f);assert(not ok and tostring(e):find("invalid bytecode",1,true));assert(env._G.bad==nil)',payload)

    def test_transport_roundtrip_with_independent_decoder(self):
        rng=random.Random(707)
        for size in [0,1,2,255,256,513,65537]:
            data=rng.randbytes(size)
            for seed,stride in [(0,1),(255,255),(73,111)]:
                with self.subTest(size=size,seed=seed,stride=stride):
                    sealed=vm.seal_vm_blob(data,seed,stride);out=bytearray();previous=0
                    for i,cipher in enumerate(sealed):
                        out.append(cipher^((seed+i*stride)%256)^previous);previous=cipher
                    self.assertEqual(bytes(out),data)
                    if size>1:self.assertNotEqual(sealed,data)

    def test_decimal_literals_preserve_every_byte(self):
        data=bytes(range(256));literal=vm.decimal_literal(data)
        self.assertRegex(literal,r'^"(?:\\[0-9]{3})*"$')
        self.assertEqual(tokenize('return '+literal)[1].value,data)

    def test_binary_header_layout_masks_and_constant_bytes(self):
        manifest=self.make(b'local s="abc";return s,9007199254740991,false,nil')
        raw=vm.pack_vm_manifest(manifest)
        self.assertEqual(raw[0],7)
        n,d,w,x1,x2,x3,skey=struct.unpack_from('<HHBIIIB',raw,1)
        self.assertEqual((n,d,w,x1,x2,x3,skey),(manifest['n'],manifest['d'],int(manifest['w']),*manifest['x'],manifest['s']))
        self.assertEqual(list(raw[19:23]),manifest['y'])
        self.assertEqual(list(struct.unpack_from('<IIB',raw,23)),manifest['q'])
        length,checksum,count=struct.unpack_from('<IIH',raw,32)
        self.assertEqual(raw[42:42+length],base64.b64decode(manifest['p']))
        self.assertEqual(checksum,manifest['h']);self.assertEqual(count,len(manifest['k']))
        self.assertNotIn(b'"p"',raw);self.assertNotIn(b'JSONDecode',raw)

    def test_layouts_and_instruction_masks_vary_without_changing_semantics(self):
        source=b'local x=0;for i=1,4 do x+=i end;return x'
        layouts=set();salts=set();outputs=set()
        for _ in range(12):
            manifest=self.make(source);layouts.add(tuple(manifest['y']));salts.add(tuple(manifest['q']))
            raw=vm.pack_vm_manifest(manifest);outputs.add(raw)
            offsets=manifest['y'];covered=[]
            for i,offset in enumerate(offsets):covered.extend(range(offset,offset+(1 if i==0 else 4)))
            self.assertEqual(sorted(covered),list(range(13)))
            with patch.object(vm,'make_vm_manifest',return_value=manifest):payload=vm.obfuscate_vm(source)
            self.execute(source,'assert(f()==10)',payload)
        self.assertGreater(len(layouts),1);self.assertEqual(len(salts),12);self.assertEqual(len(outputs),12)

    def test_inverse_record_decode_finds_original_opcode_sequence(self):
        source=b'local function f(x) return x+1 end;return f(2),f(3)'
        program=vm.compile_program(source);manifest=vm.make_vm_manifest(program)
        inverse={value:key for key,value in manifest['o'].items()}
        def visit(p,m):
            code=base64.b64decode(m['p']);self.assertEqual(len(code),len(p.instructions)*13)
            for position,instruction in enumerate(p.instructions,1):
                pc=(position-1)*13;op=inverse[code[pc+m['y'][0]]^((position+m['q'][2])%256)]
                self.assertEqual(op,instruction[0])
                mask=(position*m['q'][0]+m['q'][1])&0xffffffff
                for j,role in enumerate(vm.ROLES[op]):
                    value=struct.unpack_from('<I',code,pc+m['y'][j+1])[0]^m['x'][j]^mask
                    if role=='r':self.assertTrue((value==0 and instruction[j+1]==0) or 1<=value<=m['n'])
                    elif role=='k':self.assertTrue(1<=value<=len(m['k']))
                    elif role=='j':self.assertTrue(1<=value<=len(p.instructions))
                    elif role in ('x','-'):self.assertEqual(value,instruction[j+1])
            for child,cm in zip(p.children,m['f']):visit(child,cm)
        visit(program,manifest)

    def test_output_has_no_public_identifiers_except_bootstrap_and_keywords(self):
        source=b'local function f(x) return x+1 end;print("HELLO_PRIVATE_SENTINEL");return f(3)'
        payload=vm.obfuscate_vm(source);text=payload.decode();body=text.split(']] ',1)[1]
        self.assertEqual(len(payload.splitlines()),1)
        allowed=vm._LUA_KEYWORDS|{'getfenv'}
        for token in tokenize(body):
            if token.kind=='name':self.assertTrue(token.text in allowed or (re.fullmatch(r'[A-Za-z]{2,4}',token.text) and token.text not in vm._GLOBALS|vm._OWN_FIELDS),token.text)
            elif token.kind=='string':
                if '\\' in token.text:self.assertRegex(token.text,r'^"(?:\\[0-9]{3})*"$')
                else:
                    from tests.test_vm_base85 import output_profile
                    profile=output_profile(payload)
                    self.assertEqual(vm.encode_custom_transport(vm.decode_custom_transport(token.value.decode('ascii'),profile),profile),token.value.decode('ascii'))
        for name in ['HttpService','JSONDecode','buffer','readu8','readu32','readf64','fromstring','string','table','coroutine','pcall','bytecode','instruction budget','HELLO_PRIVATE_SENTINEL','__cm_','@BLOB@']:
            self.assertNotIn(name,body)
        self.assertEqual(body.count('getfenv'),2)
        self.assertTrue(text.startswith('--[[ this file was generated by catmio'))

    def test_no_game_or_json_api_is_needed_any_more(self):
        self.execute(b'print("hello");return 42','getfenv(f).game=nil;assert(f()==42)')

    def test_nested_constants_and_all_value_tags(self):
        source=b'local a=nil;local b=false;local c=true;local d=1e999;local e=-1e999;local s="\\000\\255abc";return function(x) return a,b,c,d,e,s,x,9007199254740991 end'
        self.execute(source,'local g=f();local r=table.pack(g(7));assert(r.n==8 and r[1]==nil and r[2]==false and r[3]==true and r[4]==math.huge and r[5]==-math.huge and r[6]==string.char(0,255).."abc" and r[7]==7 and r[8]==9007199254740991)')

    def test_checksum_of_complete_container_catches_constant_mutation(self):
        original=vm.seal_vm_blob
        def damage(raw,seed,stride):
            raw=bytearray(raw);raw[-3]^=1
            return original(bytes(raw),seed,stride)
        with patch.object(vm,'seal_vm_blob',side_effect=damage):payload=vm.obfuscate_vm(b'_G.bad=true;return "private"')
        self.execute(b'','local ok,e=pcall(f);assert(not ok and tostring(e):find("invalid bytecode",1,true));assert(env._G.bad==nil)',payload)

    def test_corrupt_sealed_byte_and_truncated_sealed_blob_rejected(self):
        original=vm.seal_vm_blob
        for mutation in ['flip','truncate','append']:
            def damage(raw,seed,stride):
                blob=original(raw,seed,stride)
                if mutation=='flip':return blob[:10]+bytes([blob[10]^1])+blob[11:]
                if mutation=='truncate':return blob[:-1]
                return blob+b'X'
            with self.subTest(mutation=mutation),patch.object(vm,'seal_vm_blob',side_effect=damage):
                payload=vm.obfuscate_vm(b'_G.bad=true;return 42')
                self.execute(b'','local ok,e=pcall(f);assert(not ok and tostring(e):find("invalid bytecode",1,true));assert(env._G.bad==nil)',payload)

    def test_reader_rejects_bad_version_and_truncation_even_with_valid_outer_hash(self):
        raw=vm.pack_vm_manifest(self.make())
        self.damaged_raw(bytes([6])+raw[1:])
        for size in [0,1,3,18,25,41,len(raw)-1]:
            with self.subTest(size=size):self.damaged_raw(raw[:size])
        self.damaged_raw(raw+b'junk')

    def test_reader_rejects_invalid_register_parameter_and_vararg_bounds(self):
        for offset,value,width in [(1,0,2),(1,8193,2),(3,65535,2),(5,2,1)]:
            raw=bytearray(vm.pack_vm_manifest(self.make()));raw[offset:offset+width]=value.to_bytes(width,'little')
            with self.subTest(offset=offset,value=value):self.damaged_raw(raw)

    def test_reader_rejects_overlapping_or_out_of_bounds_record_offsets(self):
        for offsets in [(0,0,5,9),(0,1,5,10),(13,0,4,8)]:
            raw=bytearray(vm.pack_vm_manifest(self.make()));raw[19:23]=bytes(offsets)
            with self.subTest(offsets=offsets):self.damaged_raw(raw)

    def test_reader_rejects_bytecode_size_and_constant_count_limits(self):
        for offset,value,width in [(32,12,4),(32,650013,4),(40,8193,2)]:
            raw=bytearray(vm.pack_vm_manifest(self.make()));raw[offset:offset+width]=value.to_bytes(width,'little')
            with self.subTest(offset=offset,value=value):self.damaged_raw(raw)

    def test_reader_checks_child_before_top_level_user_effects(self):
        source=b'_G.bad=true;return function() return 42 end'
        manifest=self.make(source);manifest['f'][0]['h']^=1
        with patch.object(vm,'make_vm_manifest',return_value=manifest):payload=vm.obfuscate_vm(source)
        self.execute(source,'local ok,e=pcall(f);assert(not ok and tostring(e):find("invalid bytecode",1,true));assert(env._G.bad==nil)',payload)

    def test_long_binary_string_chunk_and_unicode_survive(self):
        value='ñ😀--'+('x'*10000)
        source=('return '+json.dumps(value,ensure_ascii=False)).encode()
        self.execute(source,'local s=f();assert(#s==10008 and s:sub(1,8)=="ñ😀--")')

    def test_half_mib_input_boundary_and_opaque_blob_output_limit(self):
        source=b'return "'+b'x'*(vm.MAX_VM_INPUT-len(b'return ""'))+b'"'
        payload=vm.obfuscate_vm(source)
        self.assertEqual(len(payload.splitlines()),1)
        self.assertLess(len(payload),8*1024*1024)
        # Do not use the test adapter for this large fixture: test generation bounds only.
        with self.assertRaisesRegex(ValueError,'output exceeds'):
            vm.obfuscate_vm(b'return 1',max_output=10)

    def test_binary_tree_limit_is_fail_closed(self):
        with patch.object(vm,'MAX_VM_BLOB',20),self.assertRaises(vm.VMCompileError):vm.obfuscate_vm(b'return 1')


class BinaryWorkerTests(unittest.IsolatedAsyncioTestCase):
    async def test_worker_builds_without_executing_and_with_no_plain_api_names(self):
        r=await run_obfuscation(b'error("MUST_NOT_RUN");return 42',timeout=15)
        self.assertTrue(r.ok,r.status);self.assertIn('VM v7',r.status)
        body=r.output.split(b']] ',1)[1]
        for forbidden in [b'MUST_NOT_RUN',b'HttpService',b'JSONDecode',b'buffer',b'loadstring']:
            self.assertNotIn(forbidden,body)

    async def test_v6_report_rejected_even_with_matching_hashes(self):
        source=b'return 42';payload=b'return 42'
        report={'ok':True,'executed':False,'syntax_validated':True,'version':6,
                'target':'roblox-executor','input_sha256':hashlib.sha256(source).hexdigest(),
                'output_sha256':hashlib.sha256(payload).hexdigest()}
        async def spawn(*cmd,**kwargs):
            (Path(kwargs['cwd'])/'obfuscated.lua').write_bytes(payload)
            return SimpleNamespace(returncode=0,stdout=None,stderr=None,
                communicate=AsyncMock(return_value=(('CATMIO_OBF_RESULT '+json.dumps(report)).encode(),b'')))
        with patch('bot.runner.asyncio.create_subprocess_exec',spawn):r=await run_obfuscation(source)
        self.assertFalse(r.ok);self.assertIsNone(r.output)
        self.assertEqual(r.status,'obfuscation verification failed; no output was sent')
