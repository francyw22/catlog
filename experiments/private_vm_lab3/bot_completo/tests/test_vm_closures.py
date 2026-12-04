"""Closures are compiled as bytecode prototypes, not source-loaded functions."""
import json
import random
import unittest
from unittest.mock import patch

from catlog import vm_obfuscator as vm
from bot.runner import run_obfuscation
from tests import test_vm_obfuscator as vm_tests


class ClosureTests(unittest.TestCase):
    def check(self,source,tail):
        result=vm_tests.VMTests().execute(source,tail)
        self.assertEqual(result.returncode,0,result.stdout+result.stderr)

    def differential(self,source,args=''):
        self.check(source,
            'local native=luau.load('+json.dumps(source)+',{environment=makeenv()});'
            'local a=table.pack(f('+args+'));local b=table.pack(native('+args+'));'
            'assert(a.n==b.n,"arity");for i=1,a.n do assert(a[i]==b[i],"return "..i..": "..tostring(a[i]).." ~= "..tostring(b[i])) end')

    def test_anonymous_functions_fixed_parameters_and_nil_results(self):
        self.check('local f=function(a,b) return a,b,nil,false end;return f(4)',
                   'local r=table.pack(f());assert(r.n==4 and r[1]==4 and r[2]==nil and r[3]==nil and r[4]==false)')

    def test_local_recursion(self):
        self.check('local function fact(n) if n<=1 then return 1 end return n*fact(n-1) end;return fact(12)',
                   'assert(f()==479001600)')

    def test_global_definition_recursion_and_native_function_type(self):
        self.check('function fibonacci(n) if n<2 then return n end return fibonacci(n-1)+fibonacci(n-2) end;return type(fibonacci),fibonacci(10)',
                   'local a,b=f();assert(a=="function" and b==55)')

    def test_mutual_recursion_through_predeclared_cells(self):
        self.check('local even,odd;function even(n) if n==0 then return true end return odd(n-1) end;function odd(n) if n==0 then return false end return even(n-1) end;return even(20),odd(19)',
                   'local a,b=f();assert(a and b)')

    def test_siblings_share_mutable_upvalues_after_outer_returns(self):
        self.check('local n=10;local function add(x) n+=x;return n end;local function read() return n end;local function clear() n=nil end;return add,read,clear',
                   'local add,read,clear=f();assert(add(2)==12 and read()==12);assert(add(3)==15 and read()==15);clear();assert(read()==nil)')

    def test_factories_have_distinct_lexical_cells(self):
        self.check('local function make(n) return function() n+=1;return n end end;return make(0),make(100)',
                   'local a,b=f();assert(a()==1 and b()==101 and a()==2 and b()==102)')

    def test_grandparent_capture_through_parent_that_never_reads_it(self):
        self.check('local x=3;local function middle() return function(y) x+=y;return x end end;return middle',
                   'local make=f();local a,b=make(),make();assert(a(4)==7 and b(5)==12)')

    def test_upvalue_discovery_on_skipped_branch_is_path_independent(self):
        self.check('local n=8;return function(test) if test then n+=1 end;return n,function() n+=2;return n end end',
                   'local g=f();local a,h=g(false);assert(a==8 and h()==10);local b=g(true);assert(b==11)')

    def test_shadowed_cells_not_rebound_for_existing_closures(self):
        self.differential('local n=1;local a=function() return n end;local n=2;local b=function() return n end;do local n=3;local c=function() return n end;_G.saved=c end;return a(),b(),_G.saved()')

    def test_later_local_is_not_retroactively_captured(self):
        self.differential('n=99;local function get() return n end;local n=3;return get(),n')

    def test_local_function_and_local_assignment_have_different_recursion_scopes(self):
        self.differential('g="global";local g=function() return g end;local function h() return h end;return g(),h()==h')

    def test_function_local_initializers_use_outer_scope(self):
        self.differential('local n=3;local function make() local n=n+1;return function() n+=1;return n end end;local a,b=make(),make();return a(),a(),b(),n')

    def test_numeric_for_has_per_iteration_capture_cells(self):
        self.differential('local a={};for i=1,5 do a[i]=function() return i end end;return a[1](),a[2](),a[3](),a[4](),a[5]()')

    def test_loop_local_capture_survives_continue_break_and_assignment(self):
        self.differential('local a={};for i=1,6 do local n=i*2;a[i]=function() n+=1;return n,i end;if i==2 then continue end;if i==4 then break end;i+=100 end;return a[1](),a[2](),a[3](),a[4]()')

    def test_while_loop_creates_new_local_cells_but_shares_outer_control(self):
        self.differential('local a={};local n=0;while n<4 do n+=1;local x=n;a[n]=function() return x,n end end;return a[1](),a[2](),a[3](),a[4]()')

    def test_multiple_assignments_and_compound_upvalue_stores(self):
        self.check('local a,b=2,5;return function() a,b=b,a;a*=3;b..="x";return a,b end',
                   'local g=f();local a,b=g();assert(a==15 and b=="2x")')

    def test_duplicate_names_and_parameters_match_luau(self):
        self.differential('local a,a=1,2;local function f(a,a) return a end;return a,f(3,4),f(3)')

    def test_function_varargs_nil_and_argument_adjustment(self):
        self.differential('local function inner(a,...) return a,select("#",...),... end;local function fixed(a,b) return a,b end;local function forward(...) return inner(...) end;return fixed(1,2,3),forward(4,nil,false,"end")')

    def test_parenthesized_closure_multi_return_collapse(self):
        self.differential('local function f() return 1,nil,3 end;local a={(f())};return #a,(f()),f()')

    def test_dotted_and_colon_method_definitions(self):
        self.check('local t={child={value=4}};function t.child:add(x,...) self.value+=x;return self.value,... end;function t.child.get() return t.child.value end;return t.child:add(3,nil,8),t.child.get()',
                   'local r=table.pack(f());assert(r.n==2 and r[1]==7 and r[2]==7)')

    def test_method_self_can_be_shadowed_by_explicit_parameter(self):
        self.differential('local t={};function t:test(self) return self end;return t:test(99)')

    def test_immediate_and_chained_function_calls(self):
        self.check('return (function(x) return function(y) return x+y end end)(8)(9)',
                   'assert(f()==17)')

    def test_native_callbacks_table_sort_and_metamethods(self):
        self.check('local t={3,1,4,2};table.sort(t,function(a,b) return a>b end);local proxy=setmetatable({}, {__index=function(_,k) return "key:"..k end,__call=function(_,x) return x*2 end});return t[1],t[4],proxy.abc,proxy(5)',
                   'local a,b,c,d=f();assert(a==4 and b==1 and c=="key:abc" and d==10)')

    def test_signal_callback_survives_outer_chunk_return(self):
        self.check('local n=0;game:GetService("RunService").Heartbeat:Connect(function(dt) n+=dt end);return function() return n end',
                   'local e=getfenv(f);local old=e.game.GetService;local callback;local heartbeat={Connect=function(_,fn) callback=fn;return {} end};e.game.GetService=function(self,name) if name=="RunService" then return {Heartbeat=heartbeat} end;return old(self,name) end;local read=f();assert(type(callback)=="function");callback(0.25);callback(0.5);assert(read()==0.75)')

    def test_nil_error_preserves_error_value(self):
        self.check('return function() error(nil) end',
                   'local g=f();local ok,e=pcall(g);assert(not ok and e==nil)')

    def test_returned_closures_can_be_native_callbacks_later(self):
        self.check('local count=0;return function(a,b) count+=1;return a<b end,function() return count end',
                   'local compare,count=f();local t={3,1,2};table.sort(t,compare);assert(t[1]==1 and t[3]==3 and count()>0)')

    def test_native_callback_from_separate_coroutine(self):
        self.check('local n=0;return function(x) n+=x;coroutine.yield(n);return n end',
                   'local g=f();local a,b=coroutine.create(g),coroutine.create(g);local ok,x=coroutine.resume(a,2);assert(ok and x==2);ok,x=coroutine.resume(b,3);assert(ok and x==5);ok,x=coroutine.resume(a);assert(ok and x==5);ok,x=coroutine.resume(b);assert(ok and x==5)')

    def test_yield_through_virtual_calls_and_pcall(self):
        self.check('local function inner(...) local n=coroutine.yield(...);return n,nil,3 end;local function outer(...) return pcall(inner,...) end;return outer("pause",nil,"tail")',
                   'local c=coroutine.create(f);local r=table.pack(coroutine.resume(c));assert(r.n==4 and r[1] and r[2]=="pause" and r[3]==nil and r[4]=="tail");r=table.pack(coroutine.resume(c,42));assert(r.n==5 and r[1] and r[2] and r[3]==42 and r[4]==nil and r[5]==3)')

    def test_error_objects_preserved_through_nested_invocation_cleanup(self):
        self.check('local marker={};local function fail() error(marker) end;local function test() local ok,e=pcall(fail);return ok,e==marker end;return test',
                   'local test=f();for i=1,100 do local ok,same=test();assert(not ok and same) end')

    def test_xpcall_handler_can_be_virtual_function(self):
        self.check('local ok,e=xpcall(function() error("failure") end,function(e) return "caught:"..tostring(e) end);return ok,e',
                   'local ok,e=f();assert(not ok and e:find("caught:",1,true) and e:find("failure",1,true))')

    def test_call_depth_limit_is_controlled_and_recovers_after_error(self):
        self.check('local function recurse() return recurse() end;return recurse,function() return 42 end',
                   'local bad,good=f();for i=1,2 do local ok,e=pcall(bad);assert(not ok and tostring(e):find("call depth exceeded",1,true));assert(good()==42) end')

    def test_budget_is_shared_across_nested_calls_and_not_swallowable(self):
        self.check('local function infinite() while true do end end;local ok=pcall(infinite);return "must not escape"',
                   'local ok,e=pcall(f);assert(not ok and tostring(e):find("instruction budget exceeded",1,true))')

    def test_budgets_reset_between_independent_callback_invocations(self):
        self.check('return function() local n=0;for i=1,5000 do n+=i end;return n end',
                   'local g=f();for i=1,30 do assert(g()==12502500) end')

    def test_corruption_of_unused_child_stops_before_top_level_user_effects(self):
        source=b'_G.executed=true;return function() return 42 end'
        manifest=vm.make_vm_manifest(vm.compile_program(source));manifest['f'][0]['h']^=1
        with patch.object(vm,'make_vm_manifest',return_value=manifest):payload=vm.obfuscate_vm(source)
        r=vm_tests.VMTests().execute(source,'local ok,e=pcall(f);assert(not ok and tostring(e):find("invalid bytecode",1,true));assert(env._G.executed==nil)',payload=payload)
        self.assertEqual(r.returncode,0,r.stdout+r.stderr)

    def test_randomized_nested_prototypes_match_native_luau(self):
        rng=random.Random(302)
        for i in range(20):
            a,b,c=[rng.randint(1,15) for _ in range(3)]
            source=f'local function make(x) local n={a};return function(y) n+=y;return function(z) x+=z;return x+n end end end;local a=make({b});local b=a({c});local c=a(2);return b(1),c(3),b(2)'
            with self.subTest(i=i):self.differential(source)

    def test_nonvararg_functions_reject_ellipsis_at_its_line(self):
        for source in [b'return function() return ... end',b'local function f(...) return function() return ... end end']:
            with self.subTest(source=source),self.assertRaisesRegex(vm.VMCompileError,'VM subset unsupported'):
                vm.obfuscate_vm(source)

    def test_prototype_and_aggregate_compiler_limits(self):
        with self.assertRaisesRegex(vm.VMCompileError,'VM compiler limit reached'):
            vm.obfuscate_vm(b'local f=function() end;'*vm.MAX_PROTOTYPES)
        with patch.object(vm,'MAX_INSTRUCTIONS',20),self.assertRaises(vm.VMCompileError):
            vm.obfuscate_vm(b'local function a() return 1+2+3+4 end;local function b() return 5+6+7+8 end')


class ClosureWorkerTests(unittest.IsolatedAsyncioTestCase):
    async def test_worker_compiles_functions_but_never_calls_them(self):
        source=b'local function fail() error("NEVER_CALL_DURING_GENERATION") end;fail();return fail'
        r=await run_obfuscation(source,timeout=15)
        self.assertTrue(r.ok,r.status);self.assertIn('VM v7',r.status)
        self.assertNotIn(b'loadstring',r.output);self.assertNotIn(b'NEVER_CALL_DURING_GENERATION',r.output)
        self.assertEqual(len(r.output.splitlines()),1)
