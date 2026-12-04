"""Client-side mutation detection is not an authenticity/security boundary."""
from pathlib import Path
import re
import subprocess
import tempfile
import unittest
from unittest.mock import patch
from catlog import vm_obfuscator as vm
from tests import test_vm_obfuscator as vt

CAPTURE='''
local saved={};local frozen={};
env.buffer=table.clone(buffer);env.table=table.clone(table);env.string=table.clone(string);
env.buffer.fromstring=function(s) local b=buffer.fromstring(s);table.insert(saved,b);return b end;
env.table.freeze=function(t) table.insert(frozen,t);return table.freeze(t) end;
'''


class IntegrityTests(unittest.TestCase):
    def execute(self,source,setup,tail):
        if isinstance(source,str):source=source.encode()
        transformed=vm.scatter_program(vm.fuse_program(vm.compile_program(source)))
        if '@NEXT@' in setup:
            offset=([i for i,x in enumerate(transformed.instructions) if x[0]=='CALL'][0]+1)*13
            setup=setup.replace('@NEXT@',str(offset))
        with patch.object(vm,'scatter_program',return_value=transformed):payload=vm.obfuscate_vm(source)
        with tempfile.TemporaryDirectory() as td:
            program=Path(td)/'program.lua';program.write_bytes(payload)
            driver=Path(td)/'driver.luau'
            adapter=vt.ADAPTER.replace('local f=luau.load',CAPTURE+setup+'\nlocal f=luau.load')
            driver.write_text(adapter+tail)
            r=subprocess.run([str(vt.ROOT/'lune'),'run',str(driver),str(program)],capture_output=True,text=True,timeout=15)
        self.assertEqual(r.returncode,0,r.stdout+r.stderr)

    def test_current_next_instruction_modification_rejected_before_its_execution(self):
        source=b'mutate();_G.after=true;return 7'
        offset='@NEXT@'
        setup=f'env.mutate=function() buffer.writeu8(saved[1],{offset},bit32.bxor(buffer.readu8(saved[1],{offset}),1)) end;'
        self.execute(source,setup,'local ok,e=pcall(f);assert(not ok and tostring(e):find("invalid bytecode",1,true),tostring(e));assert(env._G.after==nil)')

    def test_operand_mutation_rejected_even_when_opcode_untouched(self):
        source=b'mutate();_G.after=true;return 7'
        offset='@NEXT@'
        # Flip every byte of the next record so this includes operand slots under any layout.
        setup=f'env.mutate=function() for i={offset},{offset}+12 do buffer.writeu8(saved[1],i,bit32.bxor(buffer.readu8(saved[1],i),255)) end end;'
        self.execute(source,setup,'local ok,e=pcall(f);assert(not ok and tostring(e):find("invalid bytecode",1,true),tostring(e));assert(env._G.after==nil)')

    def test_child_mutation_is_caught_at_entry_even_at_unreachable_tail(self):
        source=b'local function g() _G.bad=true;return 3 end;mutate();return g()'
        setup='env.mutate=function() local b=saved[2];local i=buffer.len(b)-1;buffer.writeu8(b,i,bit32.bxor(buffer.readu8(b,i),1)) end;'
        self.execute(source,setup,'local ok,e=pcall(f);assert(not ok and tostring(e):find("invalid bytecode",1,true),tostring(e));assert(env._G.bad==nil)')

    def test_all_own_metadata_tables_given_to_freeze_are_frozen(self):
        self.execute(b'local x=1;local function g() x+=1;return x end;return g(),g()', '', 'local a,b=f();assert(a==2 and b==3);assert(#frozen>=15);for _,t in frozen do assert(table.isfrozen(t));assert(not pcall(rawset,t,"TAMPER_TEST",true)) end')

    def test_user_tables_and_capture_cells_remain_mutable_by_design(self):
        self.execute(b'local t={n=0};local function g() t.n+=1;return t end;g();g();return t', '', 'local t=f();assert(t.n==2 and not table.isfrozen(t));t.n=8;assert(t.n==8)')

    def test_own_tables_do_not_freeze_host_libraries(self):
        self.execute(b'return 3', '', 'assert(f()==3);assert(not table.isfrozen(env.buffer));assert(not table.isfrozen(env.table));assert(not table.isfrozen(env.string));assert(not table.isfrozen(env._G))')

    def test_captured_primitives_survive_later_host_library_replacement(self):
        setup='env.mutate=function() env.buffer={};env.string={};env.table={} end;'
        self.execute(b'mutate();local n=0;for i=1,10 do n+=i end;return n',setup,'assert(f()==55)')

    def test_missing_freeze_fails_explicitly_not_unprotected_fallback(self):
        self.execute(b'_G.bad=true;return 1','env.table.freeze=nil;', 'local ok,e=pcall(f);assert(not ok and tostring(e):find("table.freeze required",1,true),tostring(e));assert(env._G.bad==nil)')

    def test_snapshot_requires_exact_equality_not_adler_collision(self):
        # Adler-neutral changes of three interior bytes (+1,-2,+1); checksum remains equal.
        source=b'local function g() _G.bad=true;return 3 end;mutate();return g()'
        setup='''env.mutate=function()
 local b=saved[2];local found=false;
 for i=0,buffer.len(b)-3 do
  local a,c,d=buffer.readu8(b,i),buffer.readu8(b,i+1),buffer.readu8(b,i+2);
  if a<255 and c>=2 and d<255 then buffer.writeu8(b,i,a+1);buffer.writeu8(b,i+1,c-2);buffer.writeu8(b,i+2,d+1);found=true;break end;
 end;assert(found);
 end;'''
        self.execute(source,setup,'local ok,e=pcall(f);assert(not ok and tostring(e):find("invalid bytecode",1,true),tostring(e));assert(env._G.bad==nil)')

    def test_valid_yield_resume_preserves_snapshots_and_captures(self):
        self.execute(b'local n=4;local function g() n+=1;coroutine.yield(n);n+=1;return n end;return g()', '', 'local c=coroutine.create(f);local ok,a=coroutine.resume(c);assert(ok and a==5);local yes,b=coroutine.resume(c);assert(yes and b==6)')

    def test_returned_closures_stay_valid_after_chunk_exits(self):
        self.execute(b'local x=0;return function(n) x+=n;return x end','', 'local g=f();assert(g(2)==2 and g(5)==7);for _,t in frozen do assert(table.isfrozen(t)) end')

    def test_mutation_between_returned_closure_calls_detected(self):
        self.execute(b'local x=0;return function() _G.bad=true;x+=1;return x end','', 'local g=f();local b=saved[2];local i=buffer.len(b)-1;buffer.writeu8(b,i,bit32.bxor(buffer.readu8(b,i),1));local ok,e=pcall(g);assert(not ok and tostring(e):find("invalid bytecode",1,true),tostring(e));assert(env._G.bad==nil)')

    def test_all_bytes_of_each_executed_record_are_compared(self):
        source=b'mutate();_G.after=true;return 7'
        for j in range(13):
            with self.subTest(byte=j):
                offset=f'@NEXT@+{j}'
                self.execute(source,f'env.mutate=function() local b=saved[1];buffer.writeu8(b,{offset},bit32.bxor(buffer.readu8(b,{offset}),1)) end;', 'local ok,e=pcall(f);assert(not ok and tostring(e):find("invalid bytecode",1,true),tostring(e));assert(env._G.after==nil)')

    def test_dispatch_structure_and_host_methods_are_real(self):
        source=b'local n=1;while n<4 do n+=1 end;return n'
        code=vm.obfuscate_vm(source).decode().split(']] ',1)[1]
        self.assertTrue(code.startswith('return getfenv(1)['))
        self.assertGreaterEqual(code.count('=function('),4)
        self.assertRegex(code,r'\},\{\}\):[A-Za-z]{2,4}\(\)\(\.\.\.\);$')
        self.assertIn('<=',code)
        self.assertNotIn('__cm_',code)
        self.assertEqual(len(code.splitlines()),1)

    def test_compaction_preserves_comment_like_string_contents(self):
        self.execute(b'return "-- a -- b", "1..2", "x y"','', 'local a,b,c=f();assert(a=="-- a -- b" and b=="1..2" and c=="x y")')

    def test_compactor_keeps_lexically_distinct_tokens(self):
        self.assertEqual(vm.compact_tokens(['local','x','=','1','..','2']), 'local x=1 ..2')
        self.assertEqual(vm.compact_tokens(['return','-','-','1']), 'return- -1')

    def test_identifier_generator_has_no_named_api_collisions(self):
        used=set()
        for _ in range(3000):
            name=vm.short_identifier(used);self.assertRegex(name,r'^[A-Za-z]{2,4}$');self.assertNotIn(name,used|vm._LUA_KEYWORDS|vm._GLOBALS|vm._OWN_FIELDS|{'getfenv'});used.add(name)
