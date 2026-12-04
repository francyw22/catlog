"""Regression tests of explicit local models, not live Roblox conformance."""
from pathlib import Path
import os
import subprocess
import tempfile
import unittest
from bot.runner import run_job

ROOT=Path(__file__).resolve().parents[1]


class StatefulEnvironmentTests(unittest.TestCase):
    def probe(self, source):
        with tempfile.TemporaryDirectory() as td:
            inp,out=Path(td)/'in.lua',Path(td)/'out.lua'
            inp.write_text(source+'\nprint("STATEFUL_ENVIRONMENT_OK")\n')
            run=subprocess.run([str(ROOT/'lune'),'run',str(ROOT/'main.luau'),str(inp),str(out)],
                cwd=ROOT,env={**os.environ,'CATLOG_HTTP':'off'},capture_output=True,text=True,timeout=30)
            log=run.stdout+run.stderr
            self.assertEqual(run.returncode,0,log)
            self.assertNotIn('COROUTINE ERROR:',log,log)
            self.assertNotIn('SIGNAL CALLBACK ERROR:',log,log)
            self.assertIn('STATEFUL_ENVIRONMENT_OK',log)
            return log,out.read_text()

    def test_collection_signal_identity_and_no_fake_registration_event(self):
        self.probe('''local cs=game:GetService("CollectionService")
local a=cs:GetInstanceAddedSignal("tag")
local r=cs:GetInstanceRemovedSignal("tag")
assert(a==cs:GetInstanceAddedSignal("tag"))
assert(r==cs:GetInstanceRemovedSignal("tag") and r~=a)
assert(a~=cs:GetInstanceAddedSignal("different"))
local n=0
a:Connect(function() n+=1 end)
r:Connect(function() n+=1 end)
assert(n==0)
assert(#cs:GetChildren()==0)
''')

    def test_collection_add_remove_and_duplicate_operations(self):
        self.probe('''local cs=game:GetService("CollectionService")
local p=Instance.new("Part",workspace)
local added,removed,seen=0,0,nil
cs:GetInstanceAddedSignal("x"):Connect(function(obj) added+=1; seen=obj end)
cs:GetInstanceRemovedSignal("x"):Connect(function(obj) removed+=1; seen=obj end)
p:AddTag("x")
cs:AddTag(p,"x")
assert(added==1 and removed==0 and seen==p)
cs:RemoveTag(p,"x")
p:RemoveTag("x")
assert(added==1 and removed==1 and seen==p and not p:HasTag("x"))
''')

    def test_collection_detached_tag_and_tree_visibility(self):
        self.probe('''local cs=game:GetService("CollectionService")
local root=Instance.new("Folder")
local p=Instance.new("Part",root)
p:AddTag("x")
local added,removed=0,0
cs:GetInstanceAddedSignal("x"):Connect(function(obj) if obj==p then added+=1 end end)
cs:GetInstanceRemovedSignal("x"):Connect(function(obj) if obj==p then removed+=1 end end)
assert(#cs:GetTagged("x")==0)
root.Parent=workspace
assert(added==1 and #cs:GetTagged("x")==1 and cs:GetTagged("x")[1]==p)
root.Parent=nil
assert(removed==1 and #cs:GetTagged("x")==0 and p:HasTag("x"))
root.Parent=workspace
assert(added==2)
root:Destroy()
assert(removed==2 and #cs:GetTagged("x")==0)
''')

    def test_collection_move_within_datamodel_does_not_reemit(self):
        self.probe('''local cs=game:GetService("CollectionService")
local a=Instance.new("Folder",workspace)
local b=Instance.new("Folder",workspace)
local p=Instance.new("Part",a)
p:AddTag("x")
local n=0
cs:GetInstanceAddedSignal("x"):Connect(function() n+=1 end)
cs:GetInstanceRemovedSignal("x"):Connect(function() n+=1 end)
p.Parent=b
assert(n==0 and #cs:GetTagged("x")==1)
''')

    def test_collection_queries_are_copies_and_clone_tags_are_independent(self):
        self.probe('''local cs=game:GetService("CollectionService")
local p=Instance.new("Part",workspace)
p:AddTag("a");p:AddTag("b")
local result=cs:GetTagged("a");result[1]=nil
assert(#cs:GetTagged("a")==1)
local tags=p:GetTags();tags[1]="modified"
assert(p:HasTag("a") and p:HasTag("b"))
local clone=p:Clone();clone:RemoveTag("b")
assert(p:HasTag("b") and not clone:HasTag("b"))
clone.Parent=workspace
assert(#cs:GetTagged("a")==2 and #cs:GetTagged("b")==1)
assert(#cs:GetAllTags()==2)
''')

    def test_collection_rejects_invalid_tag_types(self):
        self.probe('''local cs=game:GetService("CollectionService")
local p=Instance.new("Part")
assert(not pcall(function() p:AddTag({}) end))
assert(not pcall(function() cs:AddTag(nil,"x") end))
assert(not pcall(function() cs:GetTagged(42) end))
assert(not pcall(function() cs:GetInstanceRemovedSignal(nil) end))
''')

    def test_find_ancestor_which_is_a_uses_full_inheritance(self):
        self.probe('''local outer=Instance.new("Folder");outer.Name="outer"
local model=Instance.new("Model",outer);model.Name="closest"
local nested=Instance.new("Folder",model)
local leaf=Instance.new("Part",nested)
assert(leaf:FindFirstAncestor("closest")==model)
assert(leaf:FindFirstAncestorWhichIsA("PVInstance")==model)
assert(leaf:FindFirstAncestorWhichIsA("Instance")==nested)
assert(leaf:FindFirstAncestorOfClass("PVInstance")==nil)
assert(leaf:FindFirstAncestor("absent")==nil)
assert(outer:FindFirstDescendant("closest")==model)
assert(outer:FindFirstDescendant("absent")==nil)
''')

    def test_actor_and_find_service_do_not_create_placeholders(self):
        self.probe('''local actor=Instance.new("Actor")
local nested=Instance.new("Folder",actor)
local script=Instance.new("LocalScript",nested)
assert(script:GetActor()==actor and actor:GetActor()==actor)
assert(Instance.new("Folder"):GetActor()==nil)
assert(game:FindService("Workspace")==workspace)
assert(game:FindService("DataStoreService")==nil)
local service=game:GetService("DataStoreService")
assert(game:FindService("DataStoreService")==service)
''')

    def test_children_queries_do_not_create_duplicate_services(self):
        self.probe('''local lighting=game:GetService("Lighting")
local a=game:GetChildren()
local b=game:GetChildren()
assert(#a==#b)
local found=0
for _,obj in ipairs(b) do if obj.Name=="Lighting" then assert(obj==lighting);found+=1 end end
assert(found==1 and game:FindFirstChild("Lighting")==lighting)
''')

    def test_descendants_queries_are_nonmutating_for_animate(self):
        self.probe('''local animate=Instance.new("LocalScript");animate.Name="Animate"
assert(#animate:GetDescendants()==0)
assert(#animate:GetDescendants()==0 and #animate:GetChildren()==0)
''')

    def test_native_members_are_not_shadowed_by_child_names(self):
        self.probe('''local part=Instance.new("Part")
local a=Instance.new("Folder",part);a.Name="Position"
local b=Instance.new("Folder",part);b.Name="Destroy"
local c=Instance.new("Folder",part);c.Name="Changed"
assert(typeof(part.Position)=="Vector3")
assert(type(part.Destroy)=="function")
assert(typeof(part.Changed)=="RBXScriptSignal")
assert(part:FindFirstChild("Position")==a)
assert(part:FindFirstChild("Destroy")==b)
assert(part:FindFirstChild("Changed")==c)
''')

    def test_deep_trees_search_and_clone_without_recursive_lua_helpers(self):
        self.probe('''local root=Instance.new("Folder")
local cursor=root
for i=1,300 do cursor=Instance.new("Folder",cursor) end
cursor.Name="DeepLeaf"
assert(root:FindFirstDescendant("DeepLeaf")==cursor)
assert(#root:GetDescendants()==300)
local clone=root:Clone()
local leaf=clone:FindFirstChild("DeepLeaf",true)
assert(leaf~=nil and leaf~=cursor and leaf:IsDescendantOf(clone))
assert(#clone:GetDescendants()==300)
''')

    def test_http_json_invalid_input_raises_instead_of_fabricating_table(self):
        self.probe('''local http=game:GetService("HttpService")
assert(not pcall(function() http:JSONDecode("not json") end))
assert(not pcall(function() http:JSONDecode({}) end))
local value=http:JSONDecode(http:JSONEncode({name="hello",value=false,nested={1,2,3}}))
assert(value.name=="hello" and value.value==false and value.nested[3]==3)
local cycle={};cycle.self=cycle
assert(not pcall(function() http:JSONEncode(cycle) end))
assert(not pcall(function() http:JSONEncode({f=function() end}) end))
''')

    def test_generate_guid_uuid4_variant_and_default_braces(self):
        self.probe('''local http=game:GetService("HttpService")
local wrapped=http:GenerateGUID()
assert(#wrapped==38 and wrapped:sub(1,1)=="{" and wrapped:sub(-1)=="}")
local plain=http:GenerateGUID(false)
assert(#plain==36 and plain:sub(15,15)=="4")
assert(plain:sub(20,20):match("[89ab]"))
assert(plain:sub(9,9)=="-" and plain:sub(14,14)=="-" and plain:sub(19,19)=="-" and plain:sub(24,24)=="-")
assert(not pcall(function() http:GenerateGUID(1) end))
''')

    def test_datastore_name_scope_and_kind_have_stable_isolated_state(self):
        self.probe('''local service=game:GetService("DataStoreService")
local a=service:GetDataStore("A")
assert(a==service:GetDataStore("A","global"))
a:SetAsync("key",123)
assert(a:GetAsync("key")==123)
assert(service:GetDataStore("A","other"):GetAsync("key")==nil)
assert(service:GetDataStore("B"):GetAsync("key")==nil)
assert(service:GetOrderedDataStore("A"):GetAsync("key")==nil)
assert(service:GetGlobalDataStore()==service:GetGlobalDataStore())
''')

    def test_datastore_set_get_do_not_alias_user_tables(self):
        self.probe('''local store=game:GetService("DataStoreService"):GetDataStore("copy")
local value={count=1,nested={x=2}}
local version=store:SetAsync("k",value)
value.nested.x=999
local got,info=store:GetAsync("k")
assert(got.nested.x==2 and type(version)=="string" and version:sub(1,5)=="mock-")
assert(info.Version==version and type(info.CreatedTime)=="number")
assert(next(info:GetMetadata())==nil and #info:GetUserIds()==0)
got.count=999;got.nested.x=999
local again=store:GetAsync("k")
assert(again.count==1 and again.nested.x==2)
''')

    def test_datastore_false_and_missing_values_are_distinct(self):
        self.probe('''local store=game:GetService("DataStoreService"):GetDataStore("bool")
store:SetAsync("k",false)
assert(store:GetAsync("k")==false)
store:UpdateAsync("k",function(old) assert(old==false);return true end)
assert(store:GetAsync("k")==true)
assert(store:GetAsync("missing")==nil)
assert(store:RemoveAsync("k")==true)
assert(store:GetAsync("k")==nil and store:RemoveAsync("k")==nil)
''')

    def test_datastore_update_cancel_and_error_are_atomic(self):
        self.probe('''local store=game:GetService("DataStoreService"):GetDataStore("atomic")
store:SetAsync("k",{n=1})
assert(store:UpdateAsync("k",function(old) old.n=999;return nil end)==nil)
assert(store:GetAsync("k").n==1)
assert(not pcall(function() store:UpdateAsync("k",function(old) old.n=999;error("expected") end) end))
assert(store:GetAsync("k").n==1)
store:UpdateAsync("k",function(old,info) assert(info.Version);return {n=old.n+1} end)
assert(store:GetAsync("k").n==2)
''')

    def test_datastore_transform_cannot_yield(self):
        self.probe('''local store=game:GetService("DataStoreService"):GetDataStore("yield")
store:SetAsync("k",1)
local ok=pcall(function() store:UpdateAsync("k",function() task.wait();return 999 end) end)
assert(not ok and store:GetAsync("k")==1)
''')

    def test_datastore_increment_checks_types_and_does_not_coerce_false(self):
        self.probe('''local store=game:GetService("DataStoreService"):GetDataStore("inc")
assert(store:IncrementAsync("new")==1)
assert(store:IncrementAsync("new",4)==5)
assert(store:IncrementAsync("new",-2)==3)
store:SetAsync("bad",false)
assert(not pcall(function() store:IncrementAsync("bad") end))
assert(store:GetAsync("bad")==false)
assert(not pcall(function() store:IncrementAsync("new",0.5) end))
assert(store:GetAsync("new")==3)
''')

    def test_datastore_rejects_cycles_nonfinite_and_nonserializable_values(self):
        self.probe('''local store=game:GetService("DataStoreService"):GetDataStore("validate")
store:SetAsync("k",9)
local cycle={};cycle.self=cycle
local bad={cycle,math.huge,0/0,function() end,Instance.new("Part"),{[2]="hole"},{[1]="mixed",a=1}}
for _,value in ipairs(bad) do
 assert(not pcall(function() store:SetAsync("k",value) end))
 assert(store:GetAsync("k")==9)
end
assert(not pcall(function() store:SetAsync("k",nil) end))
assert(not pcall(function() store:GetAsync(42) end))
assert(not pcall(function() store:SetAsync("",1) end))
''')

    def test_datastore_unsupported_options_do_not_silently_succeed(self):
        self.probe('''local service=game:GetService("DataStoreService")
assert(not pcall(function() service:GetDataStore("test",nil,{AllScopes=true}) end))
local store=service:GetDataStore("test")
store:SetAsync("k",7)
assert(not pcall(function() store:SetAsync("k",8,{1}) end))
assert(store:GetAsync("k")==7)
assert(not pcall(function() store:GetAsync("k",{}) end))
''')

    def test_datastore_aggregate_value_size_is_bounded_before_serializing(self):
        self.probe('''local store=game:GetService("DataStoreService"):GetDataStore("size")
store:SetAsync("key",7)
local large=string.rep("x",600000)
assert(not pcall(function() store:SetAsync("key",{a=large,b=large}) end))
assert(store:GetAsync("key")==7)
''')

    def test_ordered_store_sorted_filtered_pagination_is_a_snapshot(self):
        self.probe('''local store=game:GetService("DataStoreService"):GetOrderedDataStore("rank")
store:SetAsync("a",4);store:SetAsync("b",1);store:SetAsync("c",3);store:SetAsync("d",2)
local pages=store:GetSortedAsync(true,2,2,4)
local first=pages:GetCurrentPage()
assert(#first==2 and first[1].key=="d" and first[2].key=="c" and not pages.IsFinished)
first[1].value=999
assert(pages:GetCurrentPage()[1].value==2)
store:SetAsync("a",100)
pages:AdvanceToNextPageAsync()
local last=pages:GetCurrentPage()
assert(#last==1 and last[1].key=="a" and last[1].value==4 and pages.IsFinished)
assert(not pcall(function() pages:AdvanceToNextPageAsync() end))
local descending=store:GetSortedAsync(false,10):GetCurrentPage()
assert(descending[1].value==100 and descending[4].value==1)
''')

    def test_ordered_store_empty_and_validation(self):
        self.probe('''local store=game:GetService("DataStoreService"):GetOrderedDataStore("empty")
local pages=store:GetSortedAsync(true,2)
assert(pages.IsFinished and #pages:GetCurrentPage()==0)
assert(not pcall(function() store:SetAsync("bad",{}) end))
assert(not pcall(function() store:SetAsync("bad",1.25) end))
assert(not pcall(function() store:GetSortedAsync(true,0) end))
assert(not pcall(function() store:GetSortedAsync(true,101) end))
assert(not pcall(function() store:GetSortedAsync(true,2,9,1) end))
''')


class SimulatedBackendStatusTests(unittest.IsolatedAsyncioTestCase):
    async def test_backend_state_is_reported_partial_without_stopping_trace(self):
        result=await run_job(b'''local s=game:GetService("DataStoreService"):GetDataStore("test")
s:SetAsync("k",123)
assert(s:GetAsync("k")==123)
print("STORE_PATH_OBSERVED")''',engine='envlog',timeout=15)
        self.assertFalse(result.ok)
        self.assertEqual(result.status,'a backend service used job-local simulation; live behavior is not verified')
        self.assertIn(b'STORE_PATH_OBSERVED',result.output)

    async def test_backend_notice_does_not_hide_later_runtime_error(self):
        result=await run_job(b'''game:GetService("DataStoreService"):GetDataStore("x")
local missing=nil
if missing<1 then print("unreachable") end''',engine='envlog',timeout=15)
        self.assertFalse(result.ok)
        self.assertIn('script error:',result.status)
        self.assertNotIn('job-local simulation',result.status)

    async def test_datastore_state_does_not_survive_between_jobs(self):
        a=await run_job(b'game:GetService("DataStoreService"):GetDataStore("x"):SetAsync("key",42)',
                        engine='envlog',timeout=15)
        b=await run_job(b'''local s=game:GetService("DataStoreService"):GetDataStore("x")
assert(s:GetAsync("key")==nil)
print("ISOLATED_JOB")''',engine='envlog',timeout=15)
        self.assertFalse(a.ok);self.assertFalse(b.ok)
        self.assertIn(b'ISOLATED_JOB',b.output)

if __name__=='__main__': unittest.main()
