"""Physical block permutation is reversible CFG obfuscation, not secrecy."""
import copy
import json
import unittest
from unittest.mock import patch
from catlog import vm_obfuscator as vm
from tests import test_vm_obfuscator as vt


def trace(program,decisions,limit=100):
    pc=1;branch=0;out=[]
    for _ in range(3000):
        instruction=program.instructions[pc-1];op,*args=instruction
        if op=='JMP':pc=args[0];continue
        out.append([op,*[value if role!='j' else 'edge' for value,role in zip(args,vm.ROLES[op])]])
        if op=='RETURN' or len(out)>=limit:return out
        if op in ('JF','JT'):
            value=decisions[branch%len(decisions)];branch+=1
            pc=args[1] if (op=='JT' and value) or (op=='JF' and not value) else pc+1
        else:pc+=1
    raise AssertionError('abstract trace failed to make progress')


class ScatteredFlowTests(unittest.TestCase):
    def test_abstract_branch_traces_preserve_original_edges(self):
        sources=[b'print("hello")',b'local n=0;while n<7 do n+=1;if n==3 then continue end;if n==6 then break end end;return n',b'if ... then return 1 else return 2 end',b'local x=...;return x and 1 or 2',b'repeat local x=... until x;return 7',b'local n=0;for i=1,4 do n+=i end;return n']
        for source in sources:
            original=vm.compile_program(source)
            for repeat in range(5):
                scattered=vm.scatter_program(original)
                for decisions in [(True,),(False,),(True,False),(False,True,True)]:
                    with self.subTest(source=source,repeat=repeat,decisions=decisions):
                        self.assertEqual(trace(original,decisions),trace(scattered,decisions))

    def test_input_ir_and_children_are_not_modified(self):
        program=vm.compile_program(b'local x=3;return function(n) while n>0 do x+=1;n-=1 end;return x end')
        original=copy.deepcopy(program);transformed=vm.scatter_program(program)
        self.assertEqual(program,original)
        self.assertIsNot(program,transformed)
        self.assertIsNot(program.children[0],transformed.children[0])
        self.assertEqual(program.constants,transformed.constants)

    def test_all_jump_targets_and_final_terminators_are_valid(self):
        source=b'local x=0;for i=1,12 do if i%2==0 then continue end;x+=i end;return function(n) if n then return x end;return nil end'
        def visit(program):
            self.assertEqual(program.instructions[0][0],'JMP')
            self.assertIn(program.instructions[-1][0],('JMP','RETURN'))
            for op,*args in program.instructions:
                for value,role in zip(args,vm.ROLES[op]):
                    if role=='j':self.assertTrue(1<=value<=len(program.instructions))
            for child in program.children:visit(child)
        for _ in range(8):visit(vm.scatter_program(vm.compile_program(source)))

    def test_order_varies_before_register_and_opcode_masking(self):
        program=vm.compile_program(b'local n=0;for i=1,7 do n+=i end;return n,"tail"')
        seen={json.dumps(vm.scatter_program(program).instructions) for _ in range(12)}
        self.assertGreater(len(seen),1)

    def test_straightline_program_gets_real_jumps_and_entry_stub(self):
        program=vm.compile_program(b'print("hello");print("second");return 7')
        scattered=vm.scatter_program(program)
        self.assertNotIn('JMP',vm.used_opcodes(program))
        self.assertIn('JMP',vm.used_opcodes(scattered))
        self.assertGreater(len(scattered.instructions),len(program.instructions))
        self.assertEqual(trace(program,(True,)),trace(scattered,(True,)))

    def test_one_record_program_has_valid_entry(self):
        program=vm.Program([['RETURN',1,0,0]],[],1)
        self.assertEqual(vm.scatter_program(program).instructions,[['JMP',2,0,0],['RETURN',1,0,0]])

    def test_post_transform_instruction_limit_is_fail_closed(self):
        program=vm.compile_program(b'return 7')
        with patch.object(vm,'MAX_INSTRUCTIONS',len(program.instructions)):
            with self.assertRaises(vm.VMCompileError):vm.scatter_program(program)

    def test_budget_is_shared_across_children(self):
        program=vm.compile_program(b'return function() return 7 end')
        with patch.object(vm,'MAX_INSTRUCTIONS',len(program.instructions)+len(program.children[0].instructions)):
            with self.assertRaises(vm.VMCompileError):vm.scatter_program(program)

    def test_invalid_jump_and_fallthrough_are_rejected(self):
        for instructions in [[['JMP',0,0,0]],[['JMP',2,0,0]],[['CONST',1,1,0]]]:
            with self.subTest(instructions=instructions):
                with self.assertRaises(vm.VMCompileError):vm.scatter_program(vm.Program(instructions,[],1))

    def test_all_prototypes_are_transformed_in_real_pipeline(self):
        source=b'local n=3;return function(x) return function(y) return x+y+n end end'
        captured=[];original=vm.make_vm_manifest
        def inspect(program,*args):captured.append(program);return original(program,*args)
        with patch.object(vm,'make_vm_manifest',side_effect=inspect):payload=vm.obfuscate_vm(source)
        self.assertEqual(len(captured),3)
        self.assertTrue(all(p.instructions[0][0]=='JMP' for p in captured))
        result=vt.VMTests().execute(source,'assert(f()(4)(5)==12)',payload=payload)
        self.assertEqual(result.returncode,0,result.stdout+result.stderr)

    def test_native_differential_with_calls_yields_and_nil_false(self):
        sources=[
            ('local t={};for i=1,8 do if i%3==0 then continue end;t[#t+1]=i end;return table.concat(t,","),nil,false','local a,b,c=f();assert(a=="1,2,4,5,7,8" and b==nil and c==false)'),
            ('local function fib(n) if n<2 then return n end;return fib(n-1)+fib(n-2) end;return fib(8)','assert(f()==21)'),
            ('local n=4;local function g() n+=1;coroutine.yield(n);n+=1;return n end;return g()','local c=coroutine.create(f);local a,b=coroutine.resume(c);assert(a and b==5);a,b=coroutine.resume(c);assert(a and b==6)'),
        ]
        for source,tail in sources:
            for repeat in range(4):
                with self.subTest(source=source,repeat=repeat):
                    result=vt.VMTests().execute(source,tail)
                    self.assertEqual(result.returncode,0,result.stdout+result.stderr)

    def test_synthetic_jumps_remain_charged_to_instruction_budget(self):
        result=vt.VMTests().execute('while true do end','local ok,e=pcall(f);assert(not ok and tostring(e):find("instruction budget exceeded",1,true))')
        self.assertEqual(result.returncode,0,result.stdout+result.stderr)


if __name__=='__main__':unittest.main()
