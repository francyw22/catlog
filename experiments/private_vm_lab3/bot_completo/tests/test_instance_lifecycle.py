"""Instance-graph regression tests through the actual envlogger, not Roblox.

These assert the explicitly implemented immediate-signal subset. They are not
conformance certification for Roblox's deferred events or native engine.
"""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
import asyncio
from bot.runner import run_job

ROOT=Path(__file__).resolve().parents[1]
LUNE=ROOT/'lune'


class InstanceLifecycleTests(unittest.TestCase):
    def probe(self, source):
        with tempfile.TemporaryDirectory() as td:
            inp,out=Path(td)/'input.lua',Path(td)/'output.lua'
            inp.write_text(source+'\nprint("LIFECYCLE_PROBE_OK")\n')
            result=subprocess.run([str(LUNE),'run',str(ROOT/'main.luau'),str(inp),str(out)],
                cwd=ROOT,env={**os.environ,'CATLOG_HTTP':'off'},capture_output=True,text=True,timeout=25)
            log=result.stdout+result.stderr
            self.assertEqual(result.returncode,0,log)
            self.assertNotIn('COROUTINE ERROR',log,log)
            self.assertNotIn('script compilation failed',log,log)
            self.assertIn('LIFECYCLE_PROBE_OK',log,log)
            self.assertTrue(out.is_file(),log)
            return out.read_text()

    def test_ancestry_uses_real_parent_chain_not_constant_true(self):
        self.probe('''
local root=Instance.new("Folder")
local child=Instance.new("Folder",root)
local leaf=Instance.new("Part",child)
local other=Instance.new("Folder")
assert(leaf:IsDescendantOf(root) and leaf:IsDescendantOf(child))
assert(root:IsAncestorOf(leaf) and child:IsAncestorOf(leaf))
assert(not root:IsDescendantOf(root) and not root:IsAncestorOf(root))
assert(not leaf:IsDescendantOf(other) and not other:IsAncestorOf(leaf))
assert(not leaf:IsDescendantOf(nil) and not root:IsAncestorOf(nil))
child.Parent=other
assert(not leaf:IsDescendantOf(root) and leaf:IsDescendantOf(other))
assert(not pcall(function() other.Parent=leaf end))
''')

    def test_signals_are_not_children(self):
        self.probe('''
local f=Instance.new("Folder")
local a=f.ChildAdded
local b=f.Changed
local c=f:GetPropertyChangedSignal("Name")
local d=f:GetAttributeChangedSignal("count")
assert(#f:GetChildren()==0 and #f:GetDescendants()==0)
local child=Instance.new("Folder",f)
assert(#f:GetChildren()==1 and f:GetChildren()[1]==child)
''')

    def test_parent_events_only_on_actual_transition(self):
        self.probe('''
local a=Instance.new("Folder")
local b=Instance.new("Folder")
local c=Instance.new("Folder")
local added,removed,ancestry=0,0,0
local seenChild,seenParent
local add=a.ChildAdded:Connect(function(v) added+=1; seenChild=v end)
a.ChildRemoved:Connect(function(v) removed+=1; seenChild=v end)
c.AncestryChanged:Connect(function(v,p) ancestry+=1; seenChild=v; seenParent=p end)
assert(added==0 and removed==0 and ancestry==0)
c.Parent=a
assert(added==1 and removed==0 and ancestry==1 and seenChild==c and seenParent==a)
c.Parent=a
assert(added==1 and removed==0 and ancestry==1)
c.Parent=b
assert(added==1 and removed==1 and ancestry==2 and seenParent==b)
add:Disconnect()
c.Parent=a
assert(added==1 and ancestry==3)
''')

    def test_descendant_events_follow_subtree_move(self):
        self.probe('''
local root=Instance.new("Folder")
local a=Instance.new("Folder",root)
local b=Instance.new("Folder",root)
local child=Instance.new("Folder",a)
local leaf=Instance.new("Part",child)
local removed,added,common,ancestry=0,0,0,0
a.DescendantRemoving:Connect(function(v) if v==child or v==leaf then removed+=1 end end)
b.DescendantAdded:Connect(function(v) if v==child or v==leaf then added+=1 end end)
root.DescendantRemoving:Connect(function() common+=1 end)
root.DescendantAdded:Connect(function() common+=1 end)
leaf.AncestryChanged:Connect(function(v,p) if v==leaf and p==child then ancestry+=1 end end)
child.Parent=b
assert(removed==2 and added==2 and common==0 and ancestry==1)
''')

    def test_clone_tree_archivable_and_reference_remapping(self):
        self.probe('''
local model=Instance.new("Model")
model.Name="Original"
local a=Instance.new("Part",model); a.Name="A"
local b=Instance.new("Part",model); b.Name="B"
model.PrimaryPart=a
local ref=Instance.new("ObjectValue",model); ref.Name="Link"; ref.Value=b
local excluded=Instance.new("Folder",model); excluded.Name="Skip"; excluded.Archivable=false
local hidden=Instance.new("Folder",excluded); hidden.Name="Hidden"
model:SetAttribute("score",7)
model:AddTag("OriginalTag")
local changed=0
model:GetAttributeChangedSignal("score"):Connect(function() changed+=1 end)
local copy=model:Clone()
assert(copy~=model and copy.Parent==nil and copy.Name=="Original")
assert(#copy:GetChildren()==3 and copy:FindFirstChild("Skip")==nil)
assert(copy.PrimaryPart==copy:FindFirstChild("A") and copy.PrimaryPart~=a)
assert(copy:FindFirstChild("Link").Value==copy:FindFirstChild("B"))
assert(copy:FindFirstChild("A").Parent==copy)
copy:SetAttribute("score",99)
assert(model:GetAttribute("score")==7 and changed==0)
copy:RemoveTag("OriginalTag")
assert(model:HasTag("OriginalTag") and not copy:HasTag("OriginalTag"))
copy.Name="Copy"
assert(model.Name=="Original")
model.Archivable=false
assert(model:Clone()==nil)
''')

    def test_clone_preserves_external_reference(self):
        self.probe('''
local external=Instance.new("Part")
local root=Instance.new("Folder")
local ref=Instance.new("ObjectValue",root); ref.Name="Ref"; ref.Value=external
local copy=root:Clone()
assert(copy.Ref.Value==external and copy.Ref~=ref)
''')

    def test_recursive_destroy_locks_descendants_and_disconnects(self):
        self.probe('''
local root=Instance.new("Folder")
local child=Instance.new("Folder",root)
local leaf=Instance.new("Part",child)
local target=Instance.new("Folder")
local destroyed=0
local first=root.Destroying:Connect(function() destroyed+=1 end)
local second=child.Destroying:Once(function() destroyed+=1 end)
local third=leaf.Changed:Connect(function() end)
local fourth=leaf:GetAttributeChangedSignal("x"):Connect(function() end)
local fifth=leaf:GetPropertyChangedSignal("Name"):Connect(function() end)
root:Destroy()
assert(destroyed==2)
assert(root.Parent==nil and child.Parent==nil and leaf.Parent==nil)
assert(#root:GetChildren()==0 and #child:GetChildren()==0)
assert(not first.Connected and not second.Connected and not third.Connected)
assert(not fourth.Connected and not fifth.Connected)
assert(not pcall(function() root.Parent=target end))
assert(not pcall(function() child.Parent=target end))
assert(not pcall(function() leaf.Parent=target end))
root:Destroy()
assert(destroyed==2)
''')

    def test_clear_all_children_destroys_but_keeps_parent_usable(self):
        self.probe('''
local root=Instance.new("Folder")
local child=Instance.new("Folder",root)
local leaf=Instance.new("Part",child)
local target=Instance.new("Folder")
root:ClearAllChildren()
assert(#root:GetChildren()==0 and child.Parent==nil and leaf.Parent==nil)
assert(not pcall(function() child.Parent=target end))
assert(not pcall(function() leaf.Parent=target end))
local replacement=Instance.new("Folder",root)
assert(#root:GetChildren()==1 and root:GetChildren()[1]==replacement)
root.Parent=target
assert(root.Parent==target)
''')

    def test_remove_detaches_without_destroying(self):
        self.probe('''
local root=Instance.new("Folder",workspace)
local child=Instance.new("Folder",root)
local changes=0
local conn=child.Changed:Connect(function() changes+=1 end)
root:Remove()
assert(root.Parent==nil and child.Parent==root and conn.Connected)
root.Parent=workspace
child.Name="StillAlive"
assert(root.Parent==workspace and changes==1)
''')

    def test_parent_property_signal_is_once_per_transition(self):
        self.probe('''local root=Instance.new("Folder")
local child=Instance.new("Folder")
local changes,props=0,0
child.Changed:Connect(function(name) if name=="Parent" then changes+=1 end end)
child:GetPropertyChangedSignal("Parent"):Connect(function() props+=1 end)
child.Parent=root
child.Parent=root
assert(changes==1 and props==1)
child.Parent=nil
assert(changes==2 and props==2)
''')

    def test_connect_after_destroy_never_activates(self):
        self.probe('''local f=Instance.new("Folder")
local signal=f.ChildAdded
f:Destroy()
local fired=0
local a=signal:Connect(function() fired+=1 end)
local b=f.Destroying:Connect(function() fired+=1 end)
local c=f:GetPropertyChangedSignal("Name"):Connect(function() fired+=1 end)
local d=f:GetAttributeChangedSignal("x"):Once(function() fired+=1 end)
assert(not a.Connected and not b.Connected and not c.Connected and not d.Connected)
f.Name="After"
f:SetAttribute("x",1)
assert(fired==0)
''')

    def test_signal_invalid_callbacks_are_rejected(self):
        self.probe('''local f=Instance.new("Folder")
assert(not pcall(function() f.ChildAdded:Connect(nil) end))
assert(not pcall(function() f.ChildAdded:Connect(42) end))
assert(not pcall(function() f.ChildAdded:Once({}) end))
''')

    def test_destroy_prevents_callback_after_disconnect_during_emit(self):
        self.probe('''local f=Instance.new("Folder")
local seen=0
local second
f.ChildAdded:Connect(function() second:Disconnect() end)
second=f.ChildAdded:Connect(function() seen+=1 end)
local child=Instance.new("Folder",f)
assert(seen==0 and not second.Connected)
''')


class TraceBoundaryTests(unittest.IsolatedAsyncioTestCase):
    async def test_callback_failure_is_partial_and_other_handlers_continue(self):
        source=b'''local event=Instance.new("BindableEvent")
event.Event:Connect(function() error("private failure") end)
event.Event:Connect(function() print("OTHER_HANDLER_OBSERVED") end)
event:Fire()
print("MAIN_CONTINUED")'''
        result=await run_job(source,engine='envlog',timeout=15)
        self.assertFalse(result.ok)
        self.assertEqual(result.status,'an event callback failed; the trace is incomplete')
        self.assertIn(b'OTHER_HANDLER_OBSERVED',result.output)
        self.assertIn(b'MAIN_CONTINUED',result.output)
        self.assertNotIn('private failure',result.status)

    async def test_unknown_native_method_is_partial_not_a_spoofed_success(self):
        result=await run_job(b'game:GetService("MemoryStoreService"):GetDistributedCounter("test")',
                             engine='envlog',timeout=15)
        self.assertFalse(result.ok)
        self.assertEqual(result.status,'an unimplemented Roblox API was approximated; the trace is incomplete')
        self.assertIn(b'GetDistributedCounter',result.output)


class CommandSurfaceTests(unittest.TestCase):
    def test_no_static_command_or_alias_in_bot(self):
        source=(ROOT/'bot/main.py').read_text()
        self.assertIn('@b.command(name="l")',source)
        self.assertNotIn('aliases=["static"]',source)
        self.assertNotIn('@b.command(name="static"',source)
        self.assertNotIn("invoked_with', '').lower() == 'static'",source)

if __name__=='__main__': unittest.main()
