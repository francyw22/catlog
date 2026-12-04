"""Demand decoding reduces eager exposure; it does NOT defeat a full dump."""
from pathlib import Path
import subprocess
import tempfile
import unittest
from catlog import vm_obfuscator as vm
from tests import test_vm_obfuscator as vt

SPY='''
local decoded={};local calls={};local frozen={};
env.string=table.clone(string);env.table=table.clone(table);
env.table.concat=function(t,...) local s=table.concat(t,...);table.insert(decoded,s);return s end;
env.table.freeze=function(t) table.insert(frozen,t);return table.freeze(t) end;
env.observe=function(...) table.insert(calls,table.pack(...)) end;
local function count(s) local n=0;for _,v in decoded do if v==s then n+=1 end end;return n end;
'''


class LazyStringTests(unittest.TestCase):
    def execute(self,source,tail):
        if isinstance(source,str):source=source.encode()
        payload=vm.obfuscate_vm(source)
        with tempfile.TemporaryDirectory() as td:
            p=Path(td)/'program.lua';p.write_bytes(payload)
            d=Path(td)/'driver.luau';d.write_text(vt.ADAPTER.replace('local f=luau.load',SPY+'local f=luau.load')+tail)
            r=subprocess.run([str(vt.ROOT/'lune'),'run',str(d),str(p)],capture_output=True,text=True,timeout=20)
        self.assertEqual(r.returncode,0,r.stdout+r.stderr)

    def test_unused_branch_string_exists_in_pool_but_is_not_decoded(self):
        secret=b'UNUSED_BRANCH_SENTINEL_77'
        source=b'local flag=...;if flag then return "'+secret+b'" end;return 7'
        self.assertIn(['str',secret],vm.compile_program(source).constants)
        self.execute(source,'assert(f(false)==7);assert(count("UNUSED_BRANCH_SENTINEL_77")==0)')

    def test_unused_child_strings_are_not_decoded_at_boot(self):
        self.execute(b'local function unused() return "UNUSED_CHILD_SENTINEL_77" end;return 7', 'assert(f()==7);assert(count("UNUSED_CHILD_SENTINEL_77")==0)')

    def test_returned_closure_decodes_only_when_invoked(self):
        self.execute(b'return function() return "DEFERRED_SENTINEL_77" end', 'local g=f();assert(count("DEFERRED_SENTINEL_77")==0);assert(g()=="DEFERRED_SENTINEL_77");assert(count("DEFERRED_SENTINEL_77")==1)')

    def test_repeated_uses_share_only_the_current_invocation_cache(self):
        self.execute(b'for i=1,12 do observe("REPEATED_SENTINEL_77") end', 'f();assert(count("REPEATED_SENTINEL_77")==1);assert(#calls==12);for _,c in calls do assert(c[1]=="REPEATED_SENTINEL_77") end')

    def test_no_cross_invocation_plaintext_constant_cache(self):
        self.execute(b'return function() return "SCOPED_SENTINEL_77" end', 'local g=f();assert(g()=="SCOPED_SENTINEL_77");assert(g()=="SCOPED_SENTINEL_77");assert(count("SCOPED_SENTINEL_77")==2)')

    def test_empty_string_is_a_valid_cached_constant(self):
        self.execute(b'return "",""', 'local a,b=f();assert(a=="" and b=="");assert(count("")==1)')

    def test_nil_false_and_nonstring_constants_are_preserved(self):
        self.execute(b'return nil,false,true,42,"42"', 'local q=table.pack(f());assert(q.n==5 and q[1]==nil and q[2]==false and q[3]==true and q[4]==42 and q[5]=="42");assert(count("42")==1)')

    def test_binary_and_utf8_strings_are_preserved(self):
        self.execute('return "\\000\\255A","mañana"', 'local a,b=f();assert(a==string.char(0,255).."A" and b=="mañana")')

    def test_unused_global_name_and_value_not_eagerly_decoded(self):
        source=b'local flag=...;if flag then UNTOUCHED_GLOBAL_77="UNTOUCHED_VALUE_77" end;return 7'
        self.execute(source,'assert(f(false)==7);assert(count("UNTOUCHED_GLOBAL_77")==0 and count("UNTOUCHED_VALUE_77")==0);assert(rawget(env,"UNTOUCHED_GLOBAL_77")==nil)')

    def test_global_get_set_use_decoded_string_keys_correctly(self):
        self.execute(b'ACTIVE_GLOBAL_77="ACTIVE_VALUE_77";return ACTIVE_GLOBAL_77', 'assert(f()=="ACTIVE_VALUE_77");assert(count("ACTIVE_GLOBAL_77")==1 and count("ACTIVE_VALUE_77")==1)')

    def test_table_keys_values_and_strings_from_arguments_work(self):
        self.execute(b'local k=...;local t={["TABLE_KEY_77"]="TABLE_VALUE_77"};return t[k]', 'assert(f("TABLE_KEY_77")=="TABLE_VALUE_77");assert(count("TABLE_KEY_77")==1 and count("TABLE_VALUE_77")==1)')

    def test_native_api_arguments_remain_visible_to_instrumentation(self):
        self.execute(b'observe("VISIBLE_ARGUMENT_77")', 'f();assert(#calls==1 and calls[1][1]=="VISIBLE_ARGUMENT_77");assert(count("VISIBLE_ARGUMENT_77")==1)')

    def test_old_single_byte_bruteforce_no_longer_recovers_unused_ciphertext(self):
        self.execute(b'if ... then return "DUMP_LIMIT_SENTINEL_77" end;return 7', '''
assert(f(false)==7);assert(count("DUMP_LIMIT_SENTINEL_77")==0);
local found=false;local target="DUMP_LIMIT_SENTINEL_77";
for _,t in frozen do for _,v in t do
 if type(v)=="string" and #v==#target then
  for key=1,255 do
   local out={};for i=1,#v do out[i]=string.char(bit32.bxor(string.byte(v,i),key)) end;
   if table.concat(out)==target then found=true end;
  end;
 end;
end end;assert(not found,"Old single-byte attack unexpectedly recovered the new representation");
''')

    def test_encrypted_constant_tables_remain_frozen(self):
        self.execute(b'if ... then return "FROZEN_SENTINEL_77" end;return 7', 'assert(f(false)==7);for _,t in frozen do assert(table.isfrozen(t));assert(not pcall(rawset,t,"tamper",1)) end')

    def test_recursion_varargs_and_closure_captures_keep_string_semantics(self):
        self.execute(b'local prefix="P";local function g(n,...) if n==0 then return prefix,... end return g(n-1,...) end;return g(3,"S",nil,false)', 'local q=table.pack(f());assert(q.n==4 and q[1]=="P" and q[2]=="S" and q[3]==nil and q[4]==false)')

    def test_revision_is_separate_from_binary_format(self):
        self.assertEqual(vm.ENGINE_REVISION,'7.15')
        self.assertEqual(vm.pack_vm_manifest(vm.make_vm_manifest(vm.compile_program(b'return "x"')))[0],7)
