"""Recompute all checksums after corrupting bytecode: preflight must still reject it.

These are structural integrity tests, not a claim of malicious-client resistance.
"""
import base64
import copy
import struct
import unittest
from unittest.mock import patch
import zlib

from catlog import vm_obfuscator as vm
from tests import test_vm_obfuscator as vm_tests

PREFIX=b'_G.bad=true;'


def rewrite(node,index,*,opcode=None,fields=None):
    data=bytearray(base64.b64decode(node['p']));pc=index*13;position=index+1
    mask=(position*node['q'][0]+node['q'][1])&0xffffffff
    if opcode is not None:data[pc+node['y'][0]]=opcode^((position+node['q'][2])%256)
    for field,value in (fields or {}).items():
        struct.pack_into('<I',data,pc+node['y'][field+1],value^node['x'][field]^mask)
    node['p']=base64.b64encode(data).decode();node['h']=zlib.adler32(data)&0xffffffff


class VerifierTests(unittest.TestCase):
    def malformed(self,source,mutate):
        source=PREFIX+source
        program=vm.scatter_program(vm.fuse_program(vm.compile_program(source)));manifest=vm.make_vm_manifest(program)
        mutate(program,manifest)
        with patch.object(vm,'make_vm_manifest',return_value=manifest):payload=vm.obfuscate_vm(source)
        r=vm_tests.VMTests().execute(source,'local ok,e=pcall(f);assert(not ok and tostring(e):find("invalid bytecode",1,true),tostring(e));assert(env._G.bad==nil,"user effect happened before full verification")',payload=payload)
        self.assertEqual(r.returncode,0,r.stdout+r.stderr)
    def index(self,program,op):return [i for i,ins in enumerate(program.instructions) if ins[0]==op][-1]
    def constant(self,manifest,kind,length=None):
        return next(i+1 for i,(k,value) in enumerate(manifest['k']) if k==kind and (length is None or len(value)==length))

    def test_unknown_opcode_rejected_even_in_unreachable_final_instruction(self):
        self.malformed(b'return 42',lambda p,m:rewrite(m,len(p.instructions)-1,opcode=0))

    def test_known_opcode_without_emitted_handler_rejected(self):
        self.malformed(b'return 42',lambda p,m:rewrite(m,len(p.instructions)-1,opcode=m['o']['FORTEST']))

    def test_register_destination_zero_and_out_of_range(self):
        for value in [0,8193,2**32-1]:
            with self.subTest(value=value):self.malformed(b'return 42',lambda p,m:rewrite(m,self.index(p,'CONST'),fields={0:value}))

    def test_register_source_zero_or_out_of_range(self):
        for value in [0,8193]:
            with self.subTest(value=value):self.malformed(b'local x=(42);return x',lambda p,m:rewrite(m,self.index(p,'MOVE'),fields={1:value}))

    def test_constant_indices_are_checked_using_count_not_table_length(self):
        for value in [0,8193]:
            with self.subTest(value=value):self.malformed(b'return nil',lambda p,m:rewrite(m,self.index(p,'CONST'),fields={1:value}))

    def test_nil_and_false_constants_still_valid(self):
        r=vm_tests.VMTests().execute(b'return nil,false,nil,true','local r=table.pack(f());assert(r.n==4 and r[1]==nil and r[2]==false and r[3]==nil and r[4]==true)')
        self.assertEqual(r.returncode,0,r.stdout+r.stderr)

    def test_unused_operands_must_be_zero(self):
        self.malformed(b'return 42',lambda p,m:rewrite(m,self.index(p,'CONST'),fields={2:1}))

    def test_global_get_and_set_require_string_constants(self):
        self.malformed(b'local b=false;return print',lambda p,m:rewrite(m,self.index(p,'GGET'),fields={1:self.constant(m,'bool')}))
        self.malformed(b'local b=false;global_value=42;return b',lambda p,m:rewrite(m,self.index(p,'GSET'),fields={0:self.constant(m,'bool')}))

    def test_const_instruction_cannot_load_reference_metadata_as_user_value(self):
        self.malformed(b'return 42',lambda p,m:rewrite(m,self.index(p,'CONST'),fields={1:self.constant(m,'r')}))

    def test_jump_targets_are_checked_before_user_effects(self):
        for value in [0,50001,2**32-1]:
            with self.subTest(value=value):self.malformed(b'local n=1;while n<3 do n+=1 end;return n',lambda p,m:rewrite(m,self.index(p,'JMP'),fields={0:value}))
        self.malformed(b'if false then return 1 end;return 2',lambda p,m:rewrite(m,self.index(p,'JF'),fields={1:0}))
        self.malformed(b'return true or false',lambda p,m:rewrite(m,self.index(p,'JT'),fields={1:0}))

    def test_pack_requires_refs_and_valid_expansion_flag(self):
        self.malformed(b'return 42',lambda p,m:rewrite(m,self.index(p,'PACK'),fields={1:self.constant(m,'d')}))
        self.malformed(b'return 42',lambda p,m:rewrite(m,self.index(p,'PACK'),fields={2:2}))

    def test_pack_cannot_expand_an_empty_list(self):
        self.malformed(b'return 42',lambda p,m:rewrite(m,self.index(p,'PACK'),fields={1:self.constant(m,'r',0),2:1}))

    def test_numeric_for_metadata_requires_exactly_two_refs(self):
        self.malformed(b'for i=1,3 do end;return 1',lambda p,m:rewrite(m,self.index(p,'FORTEST'),fields={2:self.constant(m,'r',0)}))
        self.malformed(b'for i=1,3 do end;return 1',lambda p,m:rewrite(m,self.index(p,'FORTEST'),fields={2:self.constant(m,'d')}))

    def test_closure_child_index_and_metadata_kind(self):
        for value in [0,513]:
            with self.subTest(value=value):self.malformed(b'local n=1;return function() return n end',lambda p,m:rewrite(m,self.index(p,'CLOSURE'),fields={1:value}))
        self.malformed(b'local n=1;return function() return n end',lambda p,m:rewrite(m,self.index(p,'CLOSURE'),fields={2:self.constant(m,'d')}))

    def test_capture_arity_matches_child_upvalue_requirements(self):
        self.malformed(b'local n=1;return function() return n end',lambda p,m:rewrite(m,self.index(p,'CLOSURE'),fields={2:self.constant(m,'r',0)}))
        def mutate(p,m):rewrite(m['f'][0],self.index(p.children[0],'UGET'),fields={1:2})
        self.malformed(b'local n=1;return function() return n end',mutate)

    def test_upvalue_indices_are_bounded(self):
        for value in [0,8193,2**32-1]:
            def mutate(p,m):rewrite(m['f'][0],self.index(p.children[0],'UGET'),fields={1:value})
            with self.subTest(value=value):self.malformed(b'local n=1;return function() return n end',mutate)

    def test_upvalue_store_and_transitive_capture_are_bounded(self):
        def store(p,m):rewrite(m['f'][0],self.index(p.children[0],'USET'),fields={0:0})
        self.malformed(b'local n=1;return function() n=2 end',store)
        def relay(p,m):rewrite(m['f'][0],self.index(p.children[0],'UCELL'),fields={1:0})
        self.malformed(b'local n=1;return function() return function() return n end end',relay)

    def test_root_cannot_require_upvalues_even_if_instruction_is_well_formed(self):
        def mutate(p,m):
            index=self.index(p,'CONST');dest=p.instructions[index][1]
            rewrite(m,index,opcode=m['o']['UGET'],fields={0:dest,1:1,2:0})
        self.malformed(b'local n=1;local function g() return n end;return 42',mutate)

    def test_argument_slot_must_exist_in_function_signature(self):
        for value in [0,2]:
            def mutate(p,m):rewrite(m['f'][0],self.index(p.children[0],'ARG'),fields={1:value})
            with self.subTest(value=value):self.malformed(b'return function(x) return x end',mutate)

    def test_vararg_instruction_rejected_in_fixed_arity_function(self):
        def mutate(p,m):
            child=p.children[0];index=self.index(child,'ARG');dest=child.instructions[index][1]
            rewrite(m['f'][0],index,opcode=m['o']['VARARG'],fields={0:dest,1:0,2:0})
        self.malformed(b'local function g(x) return x end;return g,...',mutate)

    def test_projection_and_append_offsets_are_bounded(self):
        for value in [0,8193]:
            with self.subTest(op='PGET',value=value):self.malformed(b'local x=42;return x',lambda p,m:rewrite(m,self.index(p,'PGET'),fields={2:value}))
            with self.subTest(op='APPEND',value=value):self.malformed(b'local t={...};return t',lambda p,m:rewrite(m,self.index(p,'APPEND'),fields={2:value}))

    def test_final_instruction_cannot_fall_through_buffer(self):
        def mutate(p,m):rewrite(m,len(p.instructions)-1,opcode=m['o']['MOVE'],fields={0:1,1:1,2:0})
        self.malformed(b'local x=(42);return x',mutate)

    def test_runtime_still_preserves_recursive_cell_zero_initializer(self):
        r=vm_tests.VMTests().execute(b'local function f(n) if n==0 then return 1 end return n*f(n-1) end;return f(8)', 'assert(f()==40320)')
        self.assertEqual(r.returncode,0,r.stdout+r.stderr)

    def test_format_version_stays_seven_and_revision_is_separate(self):
        self.assertEqual(vm.ENGINE_REVISION,'7.15')
        self.assertEqual(vm.pack_vm_manifest(vm.make_vm_manifest(vm.compile_program(b'return 1')))[0],7)

    def test_output_has_no_new_plain_api_names_and_is_single_line(self):
        output=vm.obfuscate_vm(b'print("hello")')
        body=output.split(b']] ',1)[1]
        for word in [b'checks',b'upcount',b'tags',b'bytecode',b'buffer',b'string',b'print',b'hello']:
            self.assertNotIn(word,body)
        self.assertEqual(len(output.splitlines()),1)
