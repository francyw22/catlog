"""Boundary fusion preserves registers and weighted resource limits, not secrecy."""
import copy
import unittest
from unittest.mock import patch
from catlog import vm_obfuscator as vm
from tests import test_vm_obfuscator as vt
from tests import test_vm_lazy_strings as lazy
from tests import test_vm_verifier as verifier


def singleton_program(value=42,kind='num'):
    return vm.Program([['CONST',1,1,0],['PACK',2,2,0],['RETURN',2,0,0]],[[kind,value],['refs',[1]]],2)


class SuperinstructionTests(unittest.TestCase):
    def execute_ir(self,program,tail,limit=1000000):
        with patch.object(vm,'scatter_program',return_value=program),patch.object(vm,'STEP_LIMIT',limit):
            payload=vm.obfuscate_vm(b'return 7')
        result=vt.VMTests().execute(b'',tail,payload=payload)
        self.assertEqual(result.returncode,0,result.stdout+result.stderr)

    def test_singleton_pair_fuses_and_keeps_both_register_destinations(self):
        fused=vm.fuse_program(singleton_program())
        self.assertEqual(fused.instructions,[['KPACK',2,1,1],['RETURN',2,0,0]])
        self.assertEqual(fused.registers,2)
        self.execute_ir(fused,'assert(f()==42)')

    def test_second_instruction_jump_destination_prevents_fusion(self):
        program=singleton_program();program.instructions.insert(0,['JMP',3,0,0])
        fused=vm.fuse_program(program)
        self.assertNotIn('KPACK',vm.used_opcodes(fused))
        self.assertEqual(fused.instructions,program.instructions)

    def test_entry_at_first_instruction_of_pair_is_relocated(self):
        program=singleton_program();program.instructions.insert(0,['JMP',2,0,0])
        fused=vm.fuse_program(program)
        self.assertEqual(fused.instructions,[['JMP',2,0,0],['KPACK',2,1,1],['RETURN',2,0,0]])
        self.execute_ir(fused,'assert(f()==42)')

    def test_later_forward_and_backward_jump_targets_are_relocated(self):
        program=singleton_program();program.instructions=[['JMP',2,0,0],*program.instructions[:2],['JMP',5,0,0],['RETURN',2,0,0],['JMP',2,0,0]]
        fused=vm.fuse_program(program)
        self.assertEqual(fused.instructions,[['JMP',2,0,0],['KPACK',2,1,1],['JMP',4,0,0],['RETURN',2,0,0],['JMP',2,0,0]])
        self.execute_ir(fused,'assert(f()==42)')

    def test_expanding_or_multi_ref_or_different_ref_pack_is_not_fused(self):
        for refs,flag in [([1],1),([1,2],0),([2],0),([],0)]:
            program=singleton_program();program.constants[1]=['refs',refs];program.instructions[1][3]=flag
            with self.subTest(refs=refs,flag=flag):self.assertNotIn('KPACK',vm.used_opcodes(vm.fuse_program(program)))

    def test_ir_and_constants_are_not_modified(self):
        program=singleton_program();program.children=[singleton_program(7)];original=copy.deepcopy(program)
        fused=vm.fuse_program(program)
        self.assertEqual(program,original)
        self.assertIsNot(fused,program);self.assertIsNot(fused.children[0],program.children[0])
        self.assertEqual(fused.constants,program.constants)

    def test_intermediate_scalar_register_is_still_observable_to_later_ir(self):
        program=singleton_program();program.registers=3;program.constants.append(['refs',[1,2]])
        program.instructions=[*program.instructions[:2],['PACK',3,3,0],['RETURN',3,0,0]]
        self.execute_ir(vm.fuse_program(program),'local a,b=f();assert(a==42 and type(b)=="table" and b.n==1 and b[1]==42)')

    def test_aliasing_scalar_and_pack_destination_keeps_order(self):
        program=singleton_program();program.instructions[1][1]=1;program.instructions[2][1]=1
        self.execute_ir(vm.fuse_program(program),'assert(f()==42)')

    def test_nil_false_empty_and_binary_string_singletons_keep_arity(self):
        for kind,value,expected in [('nil',None,'nil'),('bool',False,'false'),('str',b'','""'),('str',bytes(range(256)),vm.decimal_literal(bytes(range(256))))]:
            with self.subTest(kind=kind,length=len(value) if isinstance(value,bytes) else None):
                self.execute_ir(vm.fuse_program(singleton_program(value,kind)),f'local q=table.pack(f());assert(q.n==1 and q[1]=={expected})')

    def test_kpack_costs_two_and_cannot_bypass_step_budget(self):
        program=vm.fuse_program(singleton_program())
        self.assertEqual(vm.instruction_cost('KPACK'),2);self.assertEqual(vm.instruction_cost('RETURN'),1)
        self.execute_ir(program,'local ok,e=pcall(f);assert(not ok and tostring(e):find("instruction budget exceeded",1,true))',limit=2)
        self.execute_ir(program,'assert(f()==42)',limit=3)

    def test_exhausted_nested_budget_is_not_swallowable_by_pcall(self):
        source=b'local function spend() for i=1,100 do local x="x" end end;local ok=pcall(spend);_G.escaped=true;return ok'
        with patch.object(vm,'STEP_LIMIT',200):payload=vm.obfuscate_vm(source)
        result=vt.VMTests().execute(source,'local ok,e=pcall(f);assert(not ok and tostring(e):find("instruction budget exceeded",1,true));assert(env._G.escaped==nil)',payload=payload)
        self.assertEqual(result.returncode,0,result.stdout+result.stderr)

    def test_cost_tables_resist_native_callback_mutation(self):
        lazy.LazyStringTests().execute(b'observe("trigger");return 7','''
env.observe=function()
 local found=false
 for _,t in frozen do
  local eligible=true;local hasTwo=false
  for key,value in t do if type(key)~="number" or (value~=1 and value~=2) then eligible=false end;if value==2 then hasTwo=true end end
  if eligible and hasTwo then found=true;assert(table.isfrozen(t));local key=next(t);assert(not pcall(rawset,t,key,0)) end
 end
 assert(found,"weighted costs must be frozen")
end
assert(f()==7)
''')

    def test_malformed_kpack_registers_and_constant_metadata_are_rejected(self):
        tester=verifier.VerifierTests()
        for field,value in [(0,0),(0,8193),(2,0),(2,8193),(1,0),(1,8193)]:
            with self.subTest(field=field,value=value):
                tester.malformed(b'return 42',lambda p,m:verifier.rewrite(m,tester.index(p,'KPACK'),fields={field:value}))
        tester.malformed(b'return 42',lambda p,m:verifier.rewrite(m,tester.index(p,'KPACK'),fields={1:tester.constant(m,'r')}))

    def test_invalid_jump_ir_is_rejected_without_silent_fallback(self):
        with self.assertRaises(vm.VMCompileError):vm.fuse_program(vm.Program([['JMP',2,0,0]],[],1))

    def test_real_pipeline_contains_fused_handlers_in_children(self):
        source=b'return function() return "FUSED_CHILD_SENTINEL_711" end';captured=[];original=vm.make_vm_manifest
        def inspect(program,*args):captured.append(program);return original(program,*args)
        with patch.object(vm,'make_vm_manifest',side_effect=inspect):payload=vm.obfuscate_vm(source)
        self.assertTrue(any('KPACK' in [i[0] for i in p.instructions] for p in captured[1:]))
        result=vt.VMTests().execute(source,'local g=f();assert(g()=="FUSED_CHILD_SENTINEL_711")',payload=payload)
        self.assertEqual(result.returncode,0,result.stdout+result.stderr)

    def test_fused_and_unfused_pipelines_preserve_directed_programs(self):
        cases=[(b'print("hello");return nil,false','local q=table.pack(f());assert(q.n==2 and q[1]==nil and q[2]==false)'),(b'local s=0;for i=1,10 do if i==4 then continue end;s+=i end;return s','assert(f()==51)'),(b'local function g(n) if n==0 then return "done" end;return g(n-1) end;return g(4)','assert(f()=="done")')]
        for source,tail in cases:
            for fuse in [True,False]:
                with self.subTest(source=source,fuse=fuse):
                    if fuse:payload=vm.obfuscate_vm(source)
                    else:
                        with patch.object(vm,'fuse_program',side_effect=lambda program:program):payload=vm.obfuscate_vm(source)
                    result=vt.VMTests().execute(source,tail,payload=payload)
                    self.assertEqual(result.returncode,0,result.stdout+result.stderr)


if __name__=='__main__':unittest.main()
