"""Actual VM execution under Lune; no claim of live executor conformance."""
import copy
import json
from pathlib import Path
import random
import subprocess
import tempfile
import unittest
from unittest.mock import patch

from catlog import vm_obfuscator as vm
from bot.runner import run_obfuscation

ROOT=Path(__file__).resolve().parents[1]
ADAPTER='''local fs=require("@lune/fs")
local luau=require("@lune/luau")
local serde=require("@lune/serde")
local proc=require("@lune/process")
local function makeenv()
 local env=setmetatable({_G={}}, {__index=getfenv()})
 env.game={GetService=function(_,name)
  assert(name=="HttpService");return {JSONDecode=function(_,v) return serde.decode("json",v) end}
 end}
 env.loadstring=function() error("LOADSTRING_FORBIDDEN") end
 env.load=env.loadstring
 return env
end
local env=makeenv()
local f=luau.load(fs.readFile(proc.args[1]),{environment=env})
'''


class VMTests(unittest.TestCase):
    def execute(self,source,tail,*,payload=None):
        if isinstance(source,str):source=source.encode()
        with tempfile.TemporaryDirectory() as td:
            program,driver=Path(td)/'vm.lua',Path(td)/'driver.luau'
            program.write_bytes(vm.obfuscate_vm(source) if payload is None else payload)
            driver.write_text(ADAPTER+tail)
            return subprocess.run([str(ROOT/'lune'),'run',str(driver),str(program)],cwd=td,
                                  capture_output=True,text=True,timeout=15)

    def check(self,source,tail):
        r=self.execute(source,tail)
        self.assertEqual(r.returncode,0,r.stdout+r.stderr)

    def test_arithmetic_precedence_shortcircuit_and_comparisons(self):
        self.check('return -2^2,2^3^2,17//3,17%3,2+3*4,"a".."b"..3,not false, #"abc", 1<2,2<=2,3>2,3>=3,1~=2,1==1, false and error("bad"),true or error("bad")',
                   'local a=table.pack(f());local b={-4,512,5,2,14,"ab3",true,3,true,true,true,true,true,true,false,true};assert(a.n==16);for i=1,16 do assert(a[i]==b[i],tostring(i)) end')

    def test_nil_varargs_and_native_multi_returns(self):
        self.check('local a,b,c,d=...;local x,y,z=string.find("abc","(b)"); return a,b,c,d,x,y,z, select(2,...)',
                   'local r=table.pack(f(17,nil,false,"z"));assert(r.n==10 and r[1]==17 and r[2]==nil and r[3]==false and r[4]=="z" and r[5]==2 and r[6]==2 and r[7]=="b" and r[8]==nil and r[9]==false and r[10]=="z")')

    def test_parallel_assignments_capture_addresses_and_values(self):
        self.check('local i=1;local t={10,20}; i,t[i]=2,30;local a,b=1,2;a,b=b,a;local t0=t;t,t[2]={99},40;return i,t0[1],t0[2],t[1],a,b',
                   'local a,b,c,d,e,g=f();assert(a==2 and b==30 and c==40 and d==99 and e==2 and g==1)')

    def test_local_scopes_shadowing_and_no_assignment_values(self):
        self.check('local x=4;do local x=x+1;_G.a=x end;local a,b;local c,c=1,2;return x,_G.a,a,b,c',
                   'local r=table.pack(f());assert(r.n==5 and r[1]==4 and r[2]==5 and r[3]==nil and r[4]==nil and r[5]==2)')

    def test_loops_continue_break_nested_conditions(self):
        self.check('local s=0;for i=1,8 do if i==2 then continue elseif i==7 then break else s+=i end end;local x=0;while x<10 do x+=1;if x==3 then continue end;if x>5 then break end;s+=x end;for i=3,1,-1 do s+=i;i=100 end;return s,x',
                   'local a,b=f();assert(a==37 and b==6,tostring(a))')

    def test_for_bounds_evaluated_once_and_visible_index_mutation_is_ignored(self):
        self.check('local n=3;local s=0;for i=1,n do n=0;s+=i;i=99 end;return s,n',
                   'local a,b=f();assert(a==6 and b==0)')

    def test_tables_strings_and_method_calls(self):
        self.check('local s="ñ😀--keep";local t={a=s,[2]=9};local a={0,string.byte("AB",1,2)};return t.a,t[2],a[2],a[3],("abc"):sub(2),string.upper "hi"',
                   'local a,b,c,d,e,g=f();assert(a=="ñ😀--keep" and b==9 and c==65 and d==66 and e=="bc" and g=="HI")')

    def test_shorthand_call_chaining(self):
        self.check('return tostring "abc":upper()', 'assert(f()=="ABC")')

    def test_parentheses_collapse_multiple_returns(self):
        self.check('local a={(string.byte("AB",1,2))};return #a,(string.byte("AB",1,2))',
                   'local r=table.pack(f());assert(r.n==2 and r[1]==1 and r[2]==65)')

    def test_native_calls_errors_and_yields(self):
        self.check('local x=coroutine.yield("pause");return x+2',
                   'local c=coroutine.create(f);local ok,v=coroutine.resume(c);assert(ok and v=="pause");ok,v=coroutine.resume(c,40);assert(ok and v==42)')
        self.check('_G.n=(_G.n or 0)+1;error("ORIGINAL_ERROR")',
                   'local ok,e=pcall(f);assert(not ok and tostring(e):find("ORIGINAL_ERROR",1,true) and env._G.n==1)')

    def test_global_writes_and_native_metatables(self):
        self.check('saved=41;return saved+1, nativeObject.value, nativeObject:method(3)',
                   'getfenv(f).nativeObject=setmetatable({}, {__index=function(_,k) if k=="value" then return 7 else return function(self,x) return x+10 end end end});local a,b,c=f();assert(a==42 and b==7 and c==13 and getfenv(f).saved==41)')

    def test_fallthrough_and_empty_return(self):
        for source in ['-- comment only','local x=1','return']:
            with self.subTest(source=source):self.check(source,'assert(table.pack(f()).n==0)')

    def test_byte_string_escapes_long_strings_infinity(self):
        self.check('return "\\000\\255\\x41",[=[\nhello\nworld]=],1e999',
                   'local a,b,c=f();assert(a==string.char(0,255,65) and b=="hello\\nworld" and c==math.huge)')

    def test_differential_benign_programs_against_native_luau(self):
        rng=random.Random(108)
        for i in range(16):
            a,b,c=[rng.randint(1,30) for _ in range(3)]
            source=f'local x={a};local y={b};local t={{x,y}};for i=1,{c} do if i%3==0 then continue end;x+=(i+y)%7 end;t[1],t[2]=t[2],t[1];return x,t[1],t[2],x>{a},x..":"..y'
            with self.subTest(i=i):
                self.check(source,'local native=luau.load('+json.dumps(source)+',{environment=makeenv()});local a=table.pack(f());local b=table.pack(native());assert(a.n==b.n);for i=1,a.n do assert(a[i]==b[i],tostring(i)) end')

    def test_corrupt_instruction_stream_rejected_before_user_code(self):
        manifest=vm.make_vm_manifest(vm.compile_program(b'_G.bad=true;return 42'));manifest['h']^=1
        with patch.object(vm,'make_vm_manifest',return_value=manifest):payload=vm.obfuscate_vm(b'return 42')
        r=self.execute(b'', 'local ok,e=pcall(f);assert(not ok and tostring(e):find("invalid bytecode",1,true));assert(env._G.bad==nil)',payload=payload)
        self.assertEqual(r.returncode,0,r.stdout+r.stderr)

    def test_instruction_budget(self):
        self.check('while true do end','local ok,e=pcall(f);assert(not ok and tostring(e):find("instruction budget exceeded",1,true))')

    def test_one_line_banner_randomized_and_no_source_loader(self):
        source=b'-- private comment\nprint("CATMIO_VM_SENTINEL")'
        a,b=vm.obfuscate_vm(source),vm.obfuscate_vm(source)
        self.assertNotEqual(a,b)
        for output in (a,b):
            self.assertEqual(len(output.splitlines()),1)
            self.assertTrue(output.startswith(b'--[[ this file was generated by catmio'))
            for forbidden in (b'loadstring',b'private comment',b'CATMIO_VM_SENTINEL',b'__cm_'):
                self.assertNotIn(forbidden,output)
            from catlog.generic.lexer import tokenize
            self.assertNotIn('comment',[t.kind for t in tokenize(output.decode())])

    def test_unsupported_syntax_fails_closed_without_fallback(self):
        sources=[
                 'local x:number=1','return `hello`',
                 'return 1::number']
        for source in sources:
            with self.subTest(source=source),self.assertRaises(vm.VMCompileError):vm.obfuscate_vm(source.encode())
        with self.assertRaisesRegex(vm.VMCompileError,'line 3'):
            vm.obfuscate_vm(b'local x=1\n\nlocal y:number=1')

    def test_compiler_limits(self):
        for source in [b'--'+b'x'*vm.MAX_VM_INPUT,b'return '+b'('*100+b'1'+b')'*100]:
            with self.subTest(size=len(source)),self.assertRaises(vm.VMCompileError):vm.obfuscate_vm(source)


class VMWorkerTests(unittest.IsolatedAsyncioTestCase):
    async def test_unsupported_is_explicit_and_produces_no_output(self):
        r=await run_obfuscation(b'local x=1\nlocal y:number=1',timeout=15)
        self.assertFalse(r.ok);self.assertIsNone(r.output)
        self.assertEqual(r.status,'VM subset unsupported at line 2')

    async def test_worker_delivers_vm_not_old_loader(self):
        r=await run_obfuscation(b'local x=3;return x*2',timeout=15)
        self.assertTrue(r.ok,r.status);self.assertIn('VM v7',r.status)
        self.assertNotIn(b'loadstring',r.output);self.assertEqual(len(r.output.splitlines()),1)
