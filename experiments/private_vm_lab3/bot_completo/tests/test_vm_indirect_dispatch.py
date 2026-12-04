"""Indirect routes diversify dispatch; the embedded mapping remains reversible."""
import itertools
from pathlib import Path
import re
import subprocess
import tempfile
import unittest
from unittest.mock import patch
from catlog import vm_obfuscator as vm
from tests import test_vm_obfuscator as vt
from tests import test_vm_lazy_strings as lazy


class FixedRouteRandom:
    def __init__(self,permutation,multiplier=197,salt=233):self.permutation=permutation;self.multiplier=multiplier;self.salt=salt
    def randrange(self,*args):return self.multiplier if args==(1,256,2) else self.salt
    def sample(self,population,k):return list(self.permutation)


class IndirectDispatchTests(unittest.TestCase):
    def test_all_six_operand_abis_execute_identically(self):
        mapping={'ADD':3,'MOVE':17,'JMP':91,'RETURN':199};order=list(mapping);fragments=[]
        for permutation in itertools.permutations(range(3)):
            with patch.object(vm.secrets,'SystemRandom',return_value=FixedRouteRandom(permutation)):
                setup,body=vm.dispatch_routes(order,mapping)
            fragments.append('''do
local __cm_freeze=table.freeze;local __cm_bad=function()error("invalid bytecode",0)end;
local __cm_r={[1]=40,[2]=2,[5]={n=1,73}};local __cm_pc=0;local __cm_done=false;local __cm_result=nil;
'''+setup+'''
local function route(__cm_op,__cm_a,__cm_b,__cm_c) '''+body+''' end
route(3,3,1,2);assert(__cm_r[3]==42)
route(17,4,3,0);assert(__cm_r[4]==42)
route(91,7,0,0);assert(__cm_pc==78)
route(199,5,0,0);assert(__cm_done and __cm_result==__cm_r[5])
assert(table.isfrozen(__cm_routes));assert(not pcall(rawset,__cm_routes,1,function()end))
local ok,e=pcall(route,0,0,0,0);assert(not ok and tostring(e):find("invalid bytecode",1,true))
end
''')
        with tempfile.TemporaryDirectory() as td:
            p=Path(td)/'abis.luau';p.write_text('\n'.join(fragments))
            result=subprocess.run([str(vt.ROOT/'lune'),'run',str(p)],capture_output=True,text=True,timeout=20)
        self.assertEqual(result.returncode,0,result.stdout+result.stderr)

    def test_all_odd_multipliers_are_bijective_over_opcode_bytes(self):
        for multiplier in range(1,256,2):
            mapping={op:i+1 for i,op in enumerate(vm.ROLES)}
            with patch.object(vm.secrets,'SystemRandom',return_value=FixedRouteRandom((0,1,2),multiplier,255)):
                setup,body=vm.dispatch_routes(list(mapping),mapping)
            slots=[int(x) for x in re.findall(r'\[(\d+)\]=function\(',setup)]
            self.assertEqual(len(set(slots)),len(mapping))
            self.assertEqual(set(slots),{(v*multiplier+255)%256+1 for v in mapping.values()})
            self.assertIn(f'__cm_op*{multiplier}+255',body)

    def test_affine_slots_are_varied_between_builds(self):
        mapping={'MOVE':7,'JMP':91,'RETURN':211}
        routes=[vm.dispatch_routes(list(mapping),mapping) for _ in range(12)]
        self.assertGreater(len({body for setup,body in routes}),1)
        self.assertGreater(len({setup for setup,body in routes}),1)

    def test_parameters_are_local_to_each_handler(self):
        mapping={'ADD':11,'MOVE':22,'RETURN':33}
        setup,body=vm.dispatch_routes(list(mapping),mapping)
        params=re.findall(r'=function\(([^)]*)\)',setup)
        flattened=[x for p in params for x in p.split(',')]
        self.assertEqual(len(flattened),9);self.assertEqual(len(set(flattened)),9)
        self.assertNotIn('__cm_a',setup);self.assertNotIn('__cm_b',setup);self.assertNotIn('__cm_c',setup)

    def test_emitted_functions_match_only_used_opcodes(self):
        source=b'local function g(n) if n<2 then return n end;return g(n-1)+g(n-2) end;return g(7)'
        used=vm.used_opcodes(vm.scatter_program(vm.fuse_program(vm.compile_program(source))));seen=[];original=vm.dispatch_routes
        def inspect(order,mapping):seen.extend(order);return original(order,mapping)
        with patch.object(vm,'dispatch_routes',side_effect=inspect):payload=vm.obfuscate_vm(source)
        self.assertEqual(set(seen),used);self.assertEqual(len(seen),len(used))
        result=vt.VMTests().execute(source,'assert(f()==13)',payload=payload)
        self.assertEqual(result.returncode,0,result.stdout+result.stderr)

    def test_route_tables_given_to_freeze_resist_native_callback_replacement(self):
        lazy.LazyStringTests().execute(b'observe("trigger");return 7','''
env.observe=function()
 local count=0
 for _,t in frozen do
  local key,value=next(t)
  if key~=nil and type(value)=="function" then
   count+=1;assert(table.isfrozen(t));assert(not pcall(rawset,t,key,function()error("replaced")end))
  end
 end
 assert(count>=2)
end
assert(f()==7)
''')

    def test_indirect_and_tree_backends_preserve_same_results(self):
        cases=[
            (b'return nil,false,42', 'local q=table.pack(f());assert(q.n==3 and q[1]==nil and q[2]==false and q[3]==42)'),
            (b'local x=0;for i=1,10 do if i==4 then continue end;x+=i end;return x','assert(f()==51)'),
            (b'local x=0;return function(n) x+=n;return x end','local g=f();assert(g(3)==3 and g(4)==7)'),
            (b'local v=coroutine.yield("pause");return v+1','local c=coroutine.create(f);local a,b=coroutine.resume(c);assert(a and b=="pause");a,b=coroutine.resume(c,41);assert(a and b==42)'),
        ]
        for source,tail in cases:
            for backend in ['tree','indirect']:
                with self.subTest(source=source,backend=backend):
                    if backend=='tree':
                        with patch.object(vm,'dispatch_routes',side_effect=lambda order,mapping:('',vm.dispatch_tree(order,mapping))):payload=vm.obfuscate_vm(source)
                    else:payload=vm.obfuscate_vm(source)
                    result=vt.VMTests().execute(source,tail,payload=payload)
                    self.assertEqual(result.returncode,0,result.stdout+result.stderr)

    def test_bad_route_raises_vm_error_instead_of_calling_nil(self):
        setup,body=vm.dispatch_routes(['RETURN'],{'RETURN':99})
        self.assertIn('if __cm_handler==nil then __cm_bad() end',body)

    def test_binary_format_and_revision_are_distinct(self):
        self.assertEqual(vm.ENGINE_REVISION,'7.15')
        self.assertEqual(vm.pack_vm_manifest(vm.make_vm_manifest(vm.compile_program(b'return 7')))[0],7)


if __name__=='__main__':unittest.main()
