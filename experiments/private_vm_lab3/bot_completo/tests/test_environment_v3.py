"""Job-local regression probes; these are not live Roblox conformance tests."""
from pathlib import Path
import os
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]


class EnvironmentV3Tests(unittest.TestCase):
    def probe(self, source):
        with tempfile.TemporaryDirectory() as td:
            inp, out = Path(td)/'input.lua', Path(td)/'output.lua'
            inp.write_text(source+'\nprint("ENVIRONMENT_V3_OK")\n')
            run = subprocess.run([str(ROOT/'lune'), 'run', str(ROOT/'main.luau'), str(inp), str(out)],
                                 cwd=ROOT, env={**os.environ, 'CATLOG_HTTP':'off'},
                                 capture_output=True, text=True, timeout=30)
            log = run.stdout + run.stderr
            self.assertEqual(run.returncode, 0, log)
            self.assertNotIn('COROUTINE ERROR:', log, log)
            self.assertNotIn('SIGNAL CALLBACK ERROR:', log, log)
            self.assertIn('ENVIRONMENT_V3_OK', log, log)
            return log, out.read_text()

    def test_memory_handle_identity_and_namespace_isolation(self):
        self.probe('''local m=game:GetService("MemoryStoreService")
local h=m:GetHashMap("x")
assert(h==m:GetHashMap("x"))
assert(h~=m:GetHashMap("y") and h~=m:GetSortedMap("x"))
assert(h:SetAsync("key",false,60)==false)
assert(h:GetAsync("key")==false)
assert(m:GetHashMap("y"):GetAsync("key")==nil)
assert(m:GetSortedMap("x"):GetAsync("key")==nil)
assert(h:SetAsync("key",true,60)==true)
assert(select("#",h:GetAsync("key"))==1)
assert(select("#",h:RemoveAsync("key"))==0)
assert(h:GetAsync("key")==nil)
''')

    def test_memory_values_are_copies(self):
        self.probe('''local h=game:GetService("MemoryStoreService"):GetHashMap("x")
local value={nested={count=1}}
h:SetAsync("k",value,60);value.nested.count=99
local read=h:GetAsync("k");read.nested.count=3
assert(h:GetAsync("k").nested.count==1)
local updated=h:UpdateAsync("k",function(old)
old.nested.count+=1;return old end,60)
updated.nested.count=100
assert(h:GetAsync("k").nested.count==2)
''')

    def test_memory_ttl_expiration_and_refresh(self):
        self.probe('''local h=game:GetService("MemoryStoreService"):GetHashMap("ttl")
h:SetAsync("zero",1,0);assert(h:GetAsync("zero")==nil)
h:SetAsync("a",1,2);task.wait(1)
assert(h:GetAsync("a")==1)
assert(h:SetAsync("a",2,2)==true)
task.wait(1);assert(h:GetAsync("a")==2)
task.wait(1);assert(h:GetAsync("a")==nil)
assert(h:SetAsync("a",3,1)==false)
''')

    def test_memory_updates_cancel_error_and_yield_are_atomic(self):
        self.probe('''local h=game:GetService("MemoryStoreService"):GetHashMap("update")
h:SetAsync("k",{n=1},60)
local calls=0
assert(h:UpdateAsync("k",function(old,extra)
 calls+=1;assert(extra==nil);old.n=8;return nil end,60)==nil)
assert(calls==1 and h:GetAsync("k").n==1)
assert(not pcall(function() h:UpdateAsync("k",function(old) old.n=9;error("bad") end,60) end))
assert(h:GetAsync("k").n==1)
assert(not pcall(function() h:UpdateAsync("k",function() coroutine.yield();return 2 end,60) end))
assert(h:GetAsync("k").n==1)
assert(h:UpdateAsync("new",function(old) assert(old==nil);return false end,60)==false)
''')

    def test_memory_sorted_values_return_sort_key(self):
        self.probe('''local s=game:GetService("MemoryStoreService"):GetSortedMap("x")
assert(select("#",s:GetAsync("missing"))==2)
assert(s:SetAsync("a",{n=1},60,3)==false)
local v,k=s:GetAsync("a");assert(v.n==1 and k==3)
v.n=8;assert(s:GetAsync("a").n==1)
local value,key=s:UpdateAsync("a",function(old,oldKey)
assert(old.n==1 and oldKey==3);return {n=2},"sort" end,60)
assert(value.n==2 and key=="sort" and s:GetSizeAsync()==1)
s:RemoveAsync("a");assert(s:GetSizeAsync()==0)
''')

    def test_memory_sorted_order_and_range_bounds(self):
        self.probe('''local s=game:GetService("MemoryStoreService"):GetSortedMap("range")
s:SetAsync("b",2,60,1);s:SetAsync("a",1,60,1)
s:SetAsync("c",3,60,2);s:SetAsync("d",4,60,"x");s:SetAsync("e",5,60)
local r=s:GetRangeAsync(Enum.SortDirection.Ascending,200)
assert(#r==5 and r[1].key=="a" and r[2].key=="b" and r[3].key=="c" and r[4].key=="d" and r[5].key=="e")
local d=s:GetRangeAsync(Enum.SortDirection.Descending,2)
assert(#d==2 and d[1].key=="e" and d[2].key=="d")
local bounded=s:GetRangeAsync(Enum.SortDirection.Ascending,20,{sortKey=1},{sortKey="x"})
assert(#bounded==1 and bounded[1].key=="c")
local ties=s:GetRangeAsync(Enum.SortDirection.Ascending,20,{sortKey=1,key="a"},{sortKey=2,key="c"})
assert(#ties==1 and ties[1].key=="b")
r[1].value=9;assert(s:GetAsync("a")==1)
''')

    def test_memory_pages_snapshot_and_deep_copy(self):
        self.probe('''local h=game:GetService("MemoryStoreService"):GetHashMap("pages")
h:SetAsync("c",{n=3},60);h:SetAsync("a",{n=1},60);h:SetAsync("b",{n=2},60)
local pages=h:ListItemsAsync(2)
assert(not pages.IsFinished)
local first=pages:GetCurrentPage()
assert(#first==2 and first[1].key=="a" and first[2].key=="b")
first[1].value.n=99
assert(pages:GetCurrentPage()[1].value.n==1)
h:RemoveAsync("c");pages:AdvanceToNextPageAsync()
local last=pages:GetCurrentPage()
assert(pages.IsFinished and #last==1 and last[1].key=="c" and last[1].value.n==3)
assert(not pcall(function() pages:AdvanceToNextPageAsync() end))
local empty=game:GetService("MemoryStoreService"):GetHashMap("empty"):ListItemsAsync(1)
assert(empty.IsFinished and #empty:GetCurrentPage()==0)
''')

    def test_memory_invalid_arguments_do_not_mutate(self):
        self.probe('''local h=game:GetService("MemoryStoreService"):GetHashMap("validation")
h:SetAsync("k",1,60)
for _,ttl in ipairs({-1,0.5,3888001,math.huge}) do
 assert(not pcall(function() h:SetAsync("k",9,ttl) end))
end
assert(not pcall(function() h:SetAsync("k",nil,60) end))
assert(not pcall(function() h:SetAsync("",9,60) end))
assert(not pcall(function() h:SetAsync("k",9,60,1) end))
assert(not pcall(function() h:SetAsync("k",string.rep("a",32769),60) end))
local cyclic={};cyclic.a=cyclic
assert(not pcall(function() h:SetAsync("k",cyclic,60) end))
assert(not pcall(function() h:ListItemsAsync(0) end))
assert(h:GetAsync("k")==1)
local s=game:GetService("MemoryStoreService"):GetSortedMap("validation")
assert(not pcall(function() s:SetAsync("k",1,60,math.huge) end))
assert(not pcall(function() s:GetRangeAsync(Enum.SortDirection.Ascending,201) end))
assert(not pcall(function() s:GetRangeAsync(Enum.SortDirection.Ascending,1,{}) end))
''')

    def test_memory_rejected_function_result_is_not_executed(self):
        self.probe('''local h=game:GetService("MemoryStoreService"):GetHashMap("callbacks")
local calls=0
assert(not pcall(function() h:UpdateAsync("k",function()
 return function() calls+=1 end end,60) end))
assert(calls==0 and h:GetAsync("k")==nil)
''')

    def test_memory_state_does_not_leak_between_jobs(self):
        self.probe('''game:GetService("MemoryStoreService"):GetHashMap("isolated"):SetAsync("k",1,60)''')
        self.probe('''assert(game:GetService("MemoryStoreService"):GetHashMap("isolated"):GetAsync("k")==nil)''')

    def test_memory_backend_notice_is_truthful(self):
        log, _ = self.probe('''game:GetService("MemoryStoreService"):GetHashMap("x"):SetAsync("a",1,60)''')
        self.assertIn('SIMULATED BACKEND API: MemoryStore', log)

    def test_cas_binding_does_not_execute_callback_or_invent_button(self):
        log, output = self.probe('''local c=game:GetService("ContextActionService")
local n=0
assert(select("#",c:BindAction("jump",function() n+=1 end,true,Enum.KeyCode.Space,Enum.UserInputType.MouseButton1))==0)
assert(n==0 and c:GetButton("jump")==nil)
local info=c:GetBoundActionInfo("jump")
assert(info.priorityLevel==2000 and info.createTouchButton==true and #info.inputTypes==2)
assert(info.inputTypes[1]==Enum.KeyCode.Space and info.inputTypes[2]==Enum.UserInputType.MouseButton1)
assert(n==0)
''')
        self.assertIn('FUNCTION BODY NOT OBSERVED', log)
        self.assertIn('Enum.KeyCode.Space', output)
        self.assertIn('Enum.UserInputType.MouseButton1', output)

    def test_cas_queries_are_copies_and_rebinding_replaces(self):
        self.probe('''local c=game:GetService("ContextActionService")
c:BindAction("a",function() end,false,Enum.KeyCode.A)
c:BindActionAtPriority("b",function() end,false,3000,Enum.KeyCode.B)
local info=c:GetBoundActionInfo("b")
assert(info.priorityLevel==3000 and info.stackOrder>c:GetBoundActionInfo("a").stackOrder)
info.inputTypes[1]=Enum.KeyCode.C;info.priorityLevel=1
local all=c:GetAllBoundActionInfo();all.b.inputTypes[1]=Enum.KeyCode.C;all.a=nil
assert(c:GetBoundActionInfo("b").inputTypes[1]==Enum.KeyCode.B)
assert(c:GetBoundActionInfo("b").priorityLevel==3000 and c:GetAllBoundActionInfo().a~=nil)
c:BindAction("a",function() end,true,Enum.KeyCode.D)
assert(c:GetBoundActionInfo("a").inputTypes[1]==Enum.KeyCode.D)
assert(c:GetBoundActionInfo("a").stackOrder>info.stackOrder)
c:UnbindAction("a");assert(next(c:GetBoundActionInfo("a"))==nil)
c:UnbindAllActions();assert(next(c:GetAllBoundActionInfo())==nil)
''')

    def test_cas_description_and_desktop_touch_customization(self):
        self.probe('''local c=game:GetService("ContextActionService")
c:BindActionToInputTypes("a",function() end,true,Enum.KeyCode.A)
c:SetDescription("a","description")
c:SetTitle("a","title");c:SetImage("a","image");c:SetPosition("a",UDim2.new())
local info=c:GetBoundActionInfo("a")
assert(info.description=="description" and info.title==nil and info.image==nil)
assert(c:GetButton("a")==nil and c:GetButton("missing")==nil)
c:SetTitle("missing","ignored");c:UnbindAction("missing")
''')

    def test_cas_invalid_binding_does_not_replace_existing(self):
        self.probe('''local c=game:GetService("ContextActionService")
c:BindAction("a",function() end,false,Enum.KeyCode.A)
assert(not pcall(function() c:BindAction("a",nil,false) end))
assert(not pcall(function() c:BindAction("a",function() end,"no") end))
assert(not pcall(function() c:BindAction("a",function() end,false,"A") end))
assert(not pcall(function() c:BindActionAtPriority("a",function() end,false,math.huge) end))
assert(c:GetBoundActionInfo("a").inputTypes[1]==Enum.KeyCode.A)
''')

    def test_attribute_validation_and_removal(self):
        self.probe('''local p=Instance.new("Part")
p:SetAttribute("value",false);assert(p:GetAttribute("value")==false)
p:SetAttribute("value",nil);assert(p:GetAttribute("value")==nil)
p:SetAttribute("vector",Vector3.new(1,2,3));assert(p:GetAttribute("vector")==Vector3.new(1,2,3))
for _,value in ipairs({{},function() end,Instance.new("Part")}) do
 assert(not pcall(function() p:SetAttribute("bad",value) end))
end
assert(not pcall(function() p:SetAttribute("",1) end))
assert(not pcall(function() p:GetAttribute(3) end))
''')

    def test_property_signal_rejects_nonproperties(self):
        self.probe('''local p=Instance.new("Part")
assert(p:GetPropertyChangedSignal("Position")==p:GetPropertyChangedSignal("Position"))
assert(not pcall(function() p:GetPropertyChangedSignal("NotAProperty") end))
assert(not pcall(function() p:GetPropertyChangedSignal("Destroy") end))
''')

class EnvironmentV3RunnerStatusTests(unittest.IsolatedAsyncioTestCase):
    async def test_memory_store_reports_partial_and_preserves_output(self):
        from bot.runner import run_job
        result = await run_job(b'''local h=game:GetService("MemoryStoreService"):GetHashMap("runner")
h:SetAsync("k",false,60);assert(h:GetAsync("k")==false)
print("MEMORY_PATH_OBSERVED")''', engine='envlog', timeout=15)
        self.assertFalse(result.ok)
        self.assertEqual(result.status, 'a backend service used job-local simulation; live behavior is not verified')
        self.assertIn(b'MEMORY_PATH_OBSERVED', result.output)

    async def test_memory_simulation_notice_does_not_hide_runtime_error(self):
        from bot.runner import run_job
        result = await run_job(b'''game:GetService("MemoryStoreService"):GetHashMap("runner")
local missing=nil
if missing<1 then print("unreachable") end''', engine='envlog', timeout=15)
        self.assertFalse(result.ok)
        self.assertIn('script error:', result.status)

    async def test_unobserved_bound_callback_is_not_reported_complete(self):
        from bot.runner import run_job
        result = await run_job(b'''local n=0
game:GetService("ContextActionService"):BindAction("a",function() n+=1 end,false,Enum.KeyCode.A)
assert(n==0);print("BIND_ONLY")''', engine='envlog', timeout=15)
        self.assertFalse(result.ok)
        self.assertEqual(result.status, 'a function body was not observed; the trace is incomplete')
        self.assertIn(b'BIND_ONLY', result.output)


if __name__ == '__main__':
    unittest.main()
