"""Mixed register/constant handlers: semantics and validation, not anti-dump."""
import unittest
from unittest.mock import patch
from catlog import vm_obfuscator as vm
from tests import test_vm_obfuscator as vt
from tests import test_vm_verifier as verifier


class LiteralOperandTests(unittest.TestCase):
    def execute(self,source,tail):
        result=vt.VMTests().execute(source,tail)
        self.assertEqual(result.returncode,0,result.stdout+result.stderr)

    def test_all_binary_operations_both_constant_sides(self):
        cases=[('+','7','12','12'),('-','7','2','-2'),('*','7','35','35'),('/','10','2','0.5'),('//','11','2','0'),('%','12','2','5'),('^','2','32','25'),('..','"b"','"b5"','"5b"'),('==','5','true','true'),('~=','5','false','false'),('<','7','false','true'),('<=','5','true','true'),('>','7','true','false'),('>=','5','true','true')]
        for op,value,rk,kr in cases:
            with self.subTest(op=op):
                source=f'local x={value};return x {op} 5,5 {op} x'.encode()
                program=vm.compile_program(source);used=vm.used_opcodes(program)
                self.assertIn(vm.BINOPS[op]+'RK',used);self.assertIn(vm.BINOPS[op]+'KR',used)
                self.execute(source,f'local a,b=f();assert(a=={rk} and b=={kr})')

    def test_nil_false_and_binary_literal_constants(self):
        self.execute(b'local x=nil;local y=false;return x==nil,y==false,nil==x,false==y', 'local a,b,c,d=f();assert(a and b and c and d)')
        self.execute(b'local x="A";return x.."\\000\\255","\\000\\255"..x','local a,b=f();assert(a=="A\\000\\255" and b=="\\000\\255A")')

    def test_calls_indexing_and_compound_expressions_are_not_folded(self):
        p=vm.compile_program(b'local function g() return 7 end;local t={7};return g()+g(),t[1]+t[1]')
        self.assertIn('ADD',vm.used_opcodes(p));self.assertNotIn('ADDRK',vm.used_opcodes(p));self.assertNotIn('ADDKR',vm.used_opcodes(p))
        self.execute(b'local n=0;local function g() n+=1;return n end;return g()-g(),n','local a,b=f();assert(a==-1 and b==2)')

    def test_metamethod_operand_and_call_order_is_preserved(self):
        source=b'''local log={};local mt={__sub=function(a,b) log[#log+1]=type(a)..":"..type(b);return 31 end};local t=setmetatable({},mt);local function g() log[#log+1]="call";return t end;local a=g()-5;local b=5-g();return a,b,table.concat(log,",")'''
        self.execute(source,'local a,b,c=f();assert(a==31 and b==31 and c=="call,table:number,call,number:table")')

    def test_lazy_short_circuit_remains_lazy(self):
        self.execute(b'local n=0;local function g() n+=1;return 9 end;local a=false and g()+5;local b=true or 5-g();return n,a,b','local n,a,b=f();assert(n==0 and a==false and b==true)')

    def test_child_closure_and_control_flow(self):
        self.execute(b'local function g(x) if x<3 then return 20-x end;return x+7 end;local n=0;for i=1,5 do n=n+g(i) end;return n','assert(f()==70)')

    def test_compiler_reduces_real_register_and_instruction_counts(self):
        source=b'local x=9;return x+7,7-x,x*2,2/x'
        specialized=vm.compile_program(source)
        old={k:v for k,v in vm.BINOPS.items()}
        # Parenthesized constants are not specialized, providing a scalar baseline.
        baseline=vm.compile_program(b'local x=9;return x+(7),(7)-x,x*(2),(2)/x')
        self.assertLess(specialized.registers,baseline.registers)
        self.assertLess(len(specialized.instructions),len(baseline.instructions))
        # Parentheses introduce MOVE too; compare each new opcode against its two-operation form.
        self.assertEqual(sum(i[0].endswith(('RK','KR')) for i in specialized.instructions),4)
        self.assertEqual(len(vm.ROLES),len(set(vm.ROLES)));self.assertLess(len(vm.ROLES),256)

    def test_specialized_handlers_cost_two_and_exhaust_atomically(self):
        for suffix in ('RK','KR'):
            op='ADD'+suffix
            program=vm.Program([[op,1,2,1] if suffix=='RK' else [op,1,1,2],['PACK',3,2,0],['RETURN',3,0,0]],[['num',5],['refs',[1]]],3)
            # Seed r2 without extra bytecode via ARG, preserving realistic register values.
            program.instructions.insert(0,['ARG',2,1,0]);program.parameters=1
            for limit,success in ((4,False),(5,True)):
                with self.subTest(suffix=suffix,limit=limit):
                    with patch.object(vm,'scatter_program',return_value=program),patch.object(vm,'STEP_LIMIT',limit):payload=vm.obfuscate_vm(b'return 0')
                    tail='assert(f(7)==12)' if success else 'local ok,e=pcall(f,7);assert(not ok and tostring(e):find("instruction budget exceeded",1,true))'
                    result=vt.VMTests().execute(b'',tail,payload=payload);self.assertEqual(result.returncode,0,result.stdout+result.stderr)
            self.assertEqual(vm.instruction_cost(op),2)

    def test_invalid_register_and_constant_slots_fail_closed(self):
        tester=verifier.VerifierTests()
        for source,op,constfield,regfield in [(b'local x=9;return x+7','ADDRK',2,1),(b'local x=9;return 7-x','SUBKR',1,2)]:
            for field,value in [(0,0),(0,8193),(constfield,0),(constfield,8193),(regfield,0),(regfield,8193)]:
                with self.subTest(op=op,field=field,value=value):
                    tester.malformed(source,lambda p,m:verifier.rewrite(m,tester.index(p,op),fields={field:value}))
            tester.malformed(source,lambda p,m:verifier.rewrite(m,tester.index(p,op),fields={constfield:tester.constant(m,'r')}))


if __name__=='__main__':unittest.main()
