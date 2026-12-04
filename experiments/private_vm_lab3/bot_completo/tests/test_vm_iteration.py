"""Generic function-iterator protocol, repeat scopes and mixed constructors."""
import json
import random
import unittest
from pathlib import Path
from unittest.mock import patch

from catlog import vm_obfuscator as vm
from bot.runner import run_obfuscation
from tests import test_vm_obfuscator as vm_tests


class IterationTests(unittest.TestCase):
    def check(self,source,tail):
        r=vm_tests.VMTests().execute(source,tail)
        self.assertEqual(r.returncode,0,r.stdout+r.stderr)

    def differential(self,source,args=''):
        self.check(source,'local native=luau.load('+json.dumps(source)+',{environment=makeenv()});'
                   'local a=table.pack(f('+args+'));local b=table.pack(native('+args+'));'
                   'assert(a.n==b.n,"arity");for i=1,a.n do assert(a[i]==b[i],"return "..i..": "..tostring(a[i]).." ~= "..tostring(b[i])) end')

    def test_pairs_ipairs_next_and_empty_inputs(self):
        self.differential('local s=0;for k,v in pairs({a=2,b=3,c=5}) do s+=v end;for i,v in ipairs({10,20,30}) do s+=i*v end;for k,v in next,{x=7,y=8} do s+=v end;for k,v in ipairs({}) do error("empty") end;return s')

    def test_custom_state_and_control_protocol(self):
        self.differential('local function step(state,last) if last>=state then return nil end;return last+1,(last+1)*2 end;local s=0;for i,v in step,5,0 do s+=i+v end;return s')

    def test_factory_multi_returns_and_extra_values(self):
        self.differential('local calls=0;local function make() calls+=1;return ipairs({4,5,6}) end;local s=0;for i,v in make() do s+=i*v end;return s,calls')
        self.differential('local effects=0;local function extra() effects+=1;return "ignored" end;local s=0;for k,v in next,{a=7},nil,extra() do s+=v end;return s,effects')

    def test_initializer_expressions_evaluated_once_in_outer_scope(self):
        self.differential('local i=99;local calls=0;local function data() calls+=1;return {i,i+1} end;local s=0;for i,v in ipairs(data()) do s+=v end;return i,s,calls')

    def test_false_is_a_valid_first_iterator_result(self):
        self.differential('local n=0;local function step(_,control) n+=1;if n==1 then return false,10 elseif n==2 then return 0,20 end end;local count,sum=0,0;for k,v in step do count+=1;sum+=v end;return count,sum,n')

    def test_nil_first_value_terminates_regardless_of_other_values(self):
        self.differential('local n=0;local function step() n+=1;return nil,123 end;for k,v in step do error("should stop") end;return n')

    def test_no_results_terminate_iteration(self):
        self.differential('local calls=0;local function step() calls+=1;return end;for x in step do error("unreachable") end;return calls')

    def test_missing_values_and_extra_loop_variables(self):
        self.differential('local a,b,c,d;for k,v,x,y in ipairs({9}) do a,b,c,d=k,v,x,y end;return a,b,c,d')

    def test_iterator_control_is_not_the_mutable_visible_key(self):
        self.differential('local s=0;for i,v in ipairs({4,5,6}) do s+=v;i=100;v=0 end;return s')

    def test_continue_break_and_nested_loop_fixups(self):
        self.differential('local s=0;for i,v in ipairs({1,2,3,4,5}) do if i==2 then continue end;if i==5 then break end;for j,w in ipairs({10,20,30}) do if j==2 then continue end;if j==3 then break end;s+=v+w end end;return s')

    def test_generic_loop_closures_have_per_iteration_key_and_value_cells(self):
        self.differential('local a={};for i,v in ipairs({10,20,30}) do a[i]=function(x) v+=x;return i,v end end;return a[1](1),a[2](2),a[3](3),a[1](4)')

    def test_duplicate_generic_names_match_native(self):
        self.differential('local result;for x,x in ipairs({99}) do result=x end;return result')

    def test_iterator_errors_propagate_same_error_object(self):
        self.check('local marker={};local function step() error(marker) end;local ok,e=pcall(function() for k in step do end end);return ok,e==marker',
                   'local ok,same=f();assert(not ok and same)')

    def test_native_iterator_yields_and_resumes(self):
        self.check('local sum=0;for k,v in native_step,nil,0 do sum+=v end;return sum',
                   'getfenv(f).native_step=function(_,last) if last==2 then return nil end;local n=coroutine.yield(last+1);return last+1,n end;local c=coroutine.create(f);local ok,v=coroutine.resume(c);assert(ok and v==1);ok,v=coroutine.resume(c,10);assert(ok and v==2);ok,v=coroutine.resume(c,20);assert(ok and v==30)')

    def test_virtual_iterator_yields_and_resumes(self):
        self.check('local function step(_,last) if last==2 then return nil end;local n=coroutine.yield(last+1);return last+1,n end;local s=0;for k,v in step,nil,0 do s+=v end;return s',
                   'local c=coroutine.create(f);local ok,v=coroutine.resume(c);assert(ok and v==1);ok,v=coroutine.resume(c,10);assert(ok and v==2);ok,v=coroutine.resume(c,20);assert(ok and v==30)')

    def test_generic_function_iteration_budget(self):
        self.check('local function step() return true end;for k in step do end',
                   'local ok,e=pcall(f);assert(not ok and tostring(e):find("instruction budget exceeded",1,true))')

    def test_generalized_or_nonfunction_iteration_fails_explicitly(self):
        for value in ['{1,2,3}','42','nil','setmetatable({}, {__iter=function() return next,{} end})','setmetatable({}, {__call=function() return nil end})']:
            with self.subTest(value=value):
                self.check('for k,v in '+value+' do _G.bad=true end',
                           'local ok,e=pcall(f);assert(not ok and tostring(e):find("generalized or non-function iteration unsupported",1,true));assert(env._G.bad==nil)')

    def test_repeat_runs_once_and_until_truthiness(self):
        self.differential('local n=0;repeat n+=1 until 0;return n')
        self.differential('local n=0;repeat n+=1 until n==5;return n')

    def test_repeat_locals_are_in_scope_in_until_expression(self):
        self.differential('local n=0;repeat n+=1;local stop=n>=4 until stop;return n')
        self.differential('local n=99;local s=0;repeat local n=s+1;s=n until n==3;return n,s')

    def test_repeat_continue_targets_condition_not_body(self):
        self.differential('local n=0;repeat n+=1;if n==2 then continue end;_G.last=n until n==2;return n,_G.last')
        self.differential('local n=0;repeat n+=1;local stop=n==3;if n==3 then continue end until stop;return n')

    def test_repeat_break_skips_condition_and_scopes_do_not_leak(self):
        self.differential('local n=9;local calls=0;local function condition() calls+=1;return false end;repeat local n=1;break until condition();return n,calls')

    def test_repeat_body_return_without_values(self):
        self.differential('repeat return until true')

    def test_repeat_condition_can_call_closure_capturing_iteration_local(self):
        self.differential('local n=0;repeat n+=1;local x=n;local function stop() return x==4 end until stop();return n')

    def test_repeat_captures_are_fresh_each_iteration(self):
        self.differential('local a={};local n=0;repeat n+=1;local x=n;a[n]=function() x+=1;return x end until n==3;return a[1](),a[2](),a[3](),a[1]()')

    def test_mixed_nesting_numeric_generic_repeat_while(self):
        self.differential('local s=0;local n=0;repeat n+=1;for i,v in ipairs({1,2,3}) do if i==2 then continue end;local j=0;while j<2 do j+=1;for k=1,3 do if k==2 then break end;s+=v+n end end end until n>=3;return s,n')

    def test_repeat_budget(self):
        self.check('repeat until false','local ok,e=pcall(f);assert(not ok and tostring(e):find("instruction budget exceeded",1,true))')

    def test_mixed_constructors_keep_list_positions_separate_from_keys(self):
        self.differential('local t={10,a=1,20,b=2,30,[8]=80};return t[1],t[2],t[3],t.a,t.b,t[8]')

    def test_mixed_constructor_last_list_call_expands_only_when_last_field(self):
        self.differential('local function many() return 3,nil,5 end;local a={1,x=7,many()};local b={1,many(),x=7};return a[1],a[2],a[3],a[4],a.x,b[1],b[2],b[3],b.x')

    def test_mixed_constructor_varargs_and_trailing_separators(self):
        self.differential('local function make(...) return {0,a=5,...,} end;local t=make(1,nil,3);return t.a,t[1],t[2],t[3],t[4]')

    def test_mixed_constructor_duplicate_keys_match_luau(self):
        for literal in ['{1,[1]=9}','{[1]=9,1}','{1,[2]=9,2}','{a=1,10,a=2,20}','{[3]=99,1,2,3}','{1,2,3,[3]=99}','{[false]=5,1,[true]=7,2}']:
            with self.subTest(literal=literal):self.differential('local t='+literal+';return t[1],t[2],t[3],t.a,t[false],t[true]')

    def test_mixed_constructor_side_effect_evaluation_order(self):
        self.differential('local log="";local function tick(v) log..=tostring(v);return v end;local t={tick(1),[tick("a")]=tick(2),tick(3),b=tick(4)};return log,t[1],t[2],t.a,t.b')

    def test_large_mixed_constructor_crosses_native_batch_boundaries(self):
        for count in [15,16,17,31,32,33,63]:
            fields=[]
            for i in range(1,count+1):
                fields.append(str(i))
                if i%3==0:fields.append('key'+str(i)+'='+str(-i))
            source='local t={'+','.join(fields)+'};local s=0;for k,v in pairs(t) do s+=v end;return s,t[1],t['+str(count)+'],t.key3'
            with self.subTest(count=count):self.differential(source)

    def test_mixed_constructor_native_errors_are_preserved(self):
        self.check('return {1,[nil]=2}','local ok,e=pcall(f);assert(not ok and tostring(e):find("nil",1,true))')

    def test_seeded_generic_repeat_and_constructor_programs_match_native(self):
        rng=random.Random(404)
        for i in range(30):
            a,b,c=[rng.randint(1,12) for _ in range(3)]
            source=f'local t={{{a},name="x",{b},sum=0,{c}}};local n=0;repeat n+=1;local subtotal=0;for k,v in ipairs(t) do if k==2 then continue end;subtotal+=v*n end;t.sum+=subtotal until n=={a};return t.sum,n,t[1],t[2],t[3],t.name'
            with self.subTest(i=i):self.differential(source)


class IterationWorkerTests(unittest.IsolatedAsyncioTestCase):
    async def test_worker_accepts_new_constructs_without_executing(self):
        source=b'local t={1,a=2,3};repeat for k,v in pairs(t) do error("NEVER_EXECUTE_ITERATOR") end until false'
        r=await run_obfuscation(source,timeout=15)
        self.assertTrue(r.ok,r.status);self.assertIn('VM v7',r.status)
        self.assertNotIn(b'loadstring',r.output);self.assertNotIn(b'NEVER_EXECUTE_ITERATOR',r.output)
        self.assertEqual(len(r.output.splitlines()),1)

    async def test_continue_skipping_condition_local_is_rejected_by_native_compile(self):
        source=b'repeat continue;local x=true until x'
        r=await run_obfuscation(source,timeout=15)
        self.assertFalse(r.ok);self.assertIsNone(r.output)
        self.assertEqual(r.status,'Luau syntax validation failed')

    async def test_v3_report_rejected_even_with_valid_hashes(self):
        import hashlib
        from types import SimpleNamespace
        from unittest.mock import AsyncMock
        source=b'return 42';payload=b'return 42'
        report={'ok':True,'executed':False,'syntax_validated':True,'version':3,
                'target':'roblox-executor','input_sha256':hashlib.sha256(source).hexdigest(),
                'output_sha256':hashlib.sha256(payload).hexdigest()}
        async def spawn(*cmd,**kwargs):
            (Path(kwargs['cwd'])/'obfuscated.lua').write_bytes(payload)
            return SimpleNamespace(returncode=0,stdout=None,stderr=None,
                communicate=AsyncMock(return_value=(('CATMIO_OBF_RESULT '+json.dumps(report)).encode(),b'')))
        with patch('bot.runner.asyncio.create_subprocess_exec',spawn):
            r=await run_obfuscation(source)
        self.assertFalse(r.ok);self.assertIsNone(r.output)
        self.assertEqual(r.status,'obfuscation verification failed; no output was sent')
