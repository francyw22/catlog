"""Luau conditional expressions must be lazy and scalar-valued."""
import hashlib
import json
from pathlib import Path
import random
from types import SimpleNamespace
import unittest
from unittest.mock import AsyncMock, patch

from bot.runner import run_obfuscation
from catlog import vm_obfuscator as vm
from tests import test_vm_obfuscator as vm_tests


class ConditionalTests(unittest.TestCase):
    def check(self,source,tail):
        r=vm_tests.VMTests().execute(source,tail)
        self.assertEqual(r.returncode,0,r.stdout+r.stderr)

    def differential(self,source,args=''):
        self.check(source,'local native=luau.load('+json.dumps(source)+',{environment=makeenv()});'
                   'local a=table.pack(f('+args+'));local b=table.pack(native('+args+'));'
                   'assert(a.n==b.n,"arity");for i=1,a.n do assert(a[i]==b[i],"return "..i..": "..tostring(a[i]).." ~= "..tostring(b[i])) end')

    def test_true_false_nil_and_zero_truthiness(self):
        self.differential('return if true then 1 else 2,if false then 3 else 4,if nil then 5 else 6,if 0 then 7 else 8,if "" then 9 else 10')

    def test_false_and_nil_values_are_not_replaced_by_else(self):
        self.differential('return if true then false else "bad",if true then nil else "bad",if false then "bad" else nil')

    def test_elseif_chain_lazy_conditions_and_values(self):
        self.differential('local log="";local function mark(s,v) log..=s;return v end;local n=if mark("a",false) then error("bad") elseif mark("b",true) then mark("c",42) elseif error("bad") then 3 else error("bad");return log,n')

    def test_all_elseif_arms_false_reach_else_once(self):
        self.differential('local n=0;local function test() n+=1;return false end;local x=if test() then 1 elseif test() then 2 elseif test() then 3 else 4;return n,x')

    def test_nested_conditionals_in_conditions_and_values(self):
        self.differential('local a,b,c=true,false,true;return if (if a then b else c) then 1 else (if c then 2 else 3),if a then if b then 4 else 5 else 6')

    def test_arithmetic_concat_comparison_and_boolean_precedence(self):
        self.differential('return 2+(if false then 10 else 3)*4,(if true then "a" else "b").."c",(if true then 1 else 2)==1,if false or true then 1+2*3 else 4+5, if true then false else true or true')

    def test_conditional_results_in_calls_indexes_and_method_receiver(self):
        self.differential('local a={x=3};local b={y=4};return (if true then a else b)[if false then "y" else "x"],tostring(if false then 10 else 20),(if true then "abc" else "xy"):sub(2)')

    def test_conditional_in_table_keys_and_values(self):
        self.differential('local t={[if true then "x" else "y"]=if false then 10 else 20,if true then 30 else 40};return t.x,t[1]')

    def test_conditional_branches_are_single_results(self):
        self.differential('local function many() return 1,nil,3 end;local t={if true then many() else 9};local a,b=if false then 9 else many();return #t,t[1],t[2],a,b,if true then many() else 9')

    def test_conditional_varargs_are_collapsed(self):
        self.differential('local function f(...) return if true then ... else 9 end;return f(1,2,3)')

    def test_empty_native_return_branch_becomes_one_nil(self):
        self.differential('local function empty() return end;return if true then empty() else 9')

    def test_function_values_capture_only_evaluated_branch(self):
        self.check('local n=0;local g=if true then function(x) n+=x;return n end else error("bad");return g',
                   'local g=f();assert(g(2)==2 and g(3)==5)')

    def test_conditionals_in_loop_initializers_and_repeat_condition(self):
        self.differential('local n=0;for i=if true then 1 else 2,if false then 3 else 4 do n+=i end;repeat n+=1 until if n<12 then false else true;return n')

    def test_elseif_scalar_preserves_multiple_return_context_of_other_expressions(self):
        self.differential('local function many() return 3,nil,5 end;return (if false then 1 elseif true then 2 else 9),many()')

    def test_yield_in_selected_condition_or_branch(self):
        self.check('local x=if coroutine.yield("condition") then coroutine.yield("then") else error("unselected");return x',
                   'local c=coroutine.create(f);local ok,v=coroutine.resume(c);assert(ok and v=="condition");ok,v=coroutine.resume(c,true);assert(ok and v=="then");ok,v=coroutine.resume(c,42);assert(ok and v==42)')

    def test_selected_error_keeps_error_object(self):
        self.check('local marker={};local ok,e=pcall(function() return if false then 1 else error(marker) end);return ok,e==marker',
                   'local ok,same=f();assert(not ok and same)')

    def test_seeded_nested_conditionals_match_native(self):
        rng=random.Random(505)
        for i in range(24):
            a,b,c=[rng.randint(-12,12) for _ in range(3)]
            source=f'local a,b,c={a},{b},{c};local sum=0;for i=1,5 do sum+=(if a+i>b then (if c<0 then c-i else c+i) elseif b==0 then 100 else a*b) end;return sum,if sum>0 then "positive" elseif sum==0 then "zero" else "negative"'
            with self.subTest(i=i):self.differential(source)

    def test_missing_else_and_malformed_arms_fail_closed(self):
        for source in [b'return if true then 1',b'return if true then 1 elseif false then 2',b'return if true 1 else 2',b'return if true then else 2']:
            with self.subTest(source=source),self.assertRaises(vm.VMCompileError):vm.obfuscate_vm(source)


class ConditionalWorkerTests(unittest.IsolatedAsyncioTestCase):
    async def test_worker_compiles_without_evaluating_selected_branch(self):
        r=await run_obfuscation(b'return if true then error("NEVER_EXECUTE_WHILE_GENERATING") else 42',timeout=15)
        self.assertTrue(r.ok,r.status);self.assertIn('VM v7',r.status)
        self.assertNotIn(b'NEVER_EXECUTE_WHILE_GENERATING',r.output);self.assertNotIn(b'loadstring',r.output)
        self.assertEqual(len(r.output.splitlines()),1)

    async def test_v4_report_with_matching_hashes_is_rejected(self):
        source=b'return 42';payload=b'return 42'
        report={'ok':True,'executed':False,'syntax_validated':True,'version':4,
                'target':'roblox-executor','input_sha256':hashlib.sha256(source).hexdigest(),
                'output_sha256':hashlib.sha256(payload).hexdigest()}
        async def spawn(*cmd,**kwargs):
            (Path(kwargs['cwd'])/'obfuscated.lua').write_bytes(payload)
            return SimpleNamespace(returncode=0,stdout=None,stderr=None,
                communicate=AsyncMock(return_value=(('CATMIO_OBF_RESULT '+json.dumps(report)).encode(),b'')))
        with patch('bot.runner.asyncio.create_subprocess_exec',spawn):r=await run_obfuscation(source)
        self.assertFalse(r.ok);self.assertIsNone(r.output)
        self.assertEqual(r.status,'obfuscation verification failed; no output was sent')
