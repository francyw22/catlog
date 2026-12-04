"""Actual Lune/job-runner probes of bounded queue/timer models, not live Roblox."""
from pathlib import Path
import os
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]


class EnvironmentV4Tests(unittest.TestCase):
    def probe(self, source):
        with tempfile.TemporaryDirectory() as td:
            inp, out = Path(td)/'input.lua', Path(td)/'output.lua'
            inp.write_text(source+'\nprint("ENVIRONMENT_V4_OK")\n')
            run = subprocess.run([str(ROOT/'lune'), 'run', str(ROOT/'main.luau'), str(inp), str(out)],
                                 cwd=ROOT, env={**os.environ, 'CATLOG_HTTP':'off'},
                                 capture_output=True, text=True, timeout=35)
            log = run.stdout + run.stderr
            self.assertEqual(run.returncode, 0, log)
            for marker in ('COROUTINE ERROR:', 'SIGNAL CALLBACK ERROR:', 'script compilation failed'):
                self.assertNotIn(marker, log, log)
            self.assertIn('ENVIRONMENT_V4_OK', log, log)
            return log, out.read_text()

    def test_queue_handles_share_items_but_not_invisibility_configuration(self):
        self.probe('''local m=game:GetService("MemoryStoreService")
local a=m:GetQueue("shared",1);local b=m:GetQueue("shared",5)
assert(a==m:GetQueue("shared",1) and a~=b)
a:AddAsync(7,60)
local r,id=b:ReadAsync(1,false,0);assert(r[1]==7)
assert(a:GetSizeAsync()==1 and a:GetSizeAsync(true)==0)
task.wait(1);assert(a:GetSizeAsync(true)==0)
task.wait(4);assert(a:GetSizeAsync(true)==1)
assert(m:GetQueue("other"):GetSizeAsync()==0)
assert(m:GetHashMap("shared"):GetAsync("k")==nil)
''')

    def test_queue_priority_and_fifo_ties(self):
        self.probe('''local q=game:GetService("MemoryStoreService"):GetQueue("order")
assert(select("#",q:AddAsync("low",60,-1))==0)
q:AddAsync("first",60,5);q:AddAsync("second",60,5);q:AddAsync("middle",60)
local r,id=q:ReadAsync(100,false,0)
assert(#r==4 and r[1]=="first" and r[2]=="second" and r[3]=="middle" and r[4]=="low")
assert(type(id)=="string" and select("#",q:ReadAsync(1,false,0))==2)
assert(q:GetSizeAsync()==4 and q:GetSizeAsync(true)==0)
assert(select("#",q:RemoveAsync(id))==0 and q:GetSizeAsync()==0)
''')

    def test_queue_copies_tables_and_preserves_false(self):
        self.probe('''local q=game:GetService("MemoryStoreService"):GetQueue("copies",1)
local v={nested={n=1}};q:AddAsync(v,60);v.nested.n=99
q:AddAsync(false,60)
local r,id=q:ReadAsync(2,true,0)
assert(#r==2 and r[1].nested.n==1 and r[2]==false)
r[1].nested.n=88;task.wait(1)
local again=q:ReadAsync(1,false,0);assert(again[1].nested.n==1)
''')

    def test_queue_all_or_nothing_empty_reads_do_not_reserve(self):
        self.probe('''local q=game:GetService("MemoryStoreService"):GetQueue("atomic")
q:AddAsync("one",60)
local r,id=q:ReadAsync(2,true,0)
assert(#r==0 and id==nil and q:GetSizeAsync(true)==1)
local got,receipt=q:ReadAsync(1,true,0)
assert(#got==1 and got[1]=="one" and type(receipt)=="string")
local none,noid=q:ReadAsync(1,false,0);assert(#none==0 and noid==nil)
''')

    def test_queue_expiration_affects_visible_and_invisible_items(self):
        self.probe('''local q=game:GetService("MemoryStoreService"):GetQueue("expiration",30)
q:AddAsync("zero",0);assert(q:GetSizeAsync()==0)
q:AddAsync("hidden",1);local r,id=q:ReadAsync(1,false,0)
assert(r[1]=="hidden" and q:GetSizeAsync()==1)
task.wait(1);assert(q:GetSizeAsync()==0)
q:RemoveAsync(id);assert(q:GetSizeAsync()==0)
''')

    def test_queue_stale_receipt_cannot_delete_a_new_reservation(self):
        self.probe('''local q=game:GetService("MemoryStoreService"):GetQueue("receipts",1)
q:AddAsync("value",60)
local r,old=q:ReadAsync(1,false,0);task.wait(1)
local r2,current=q:ReadAsync(1,false,0)
assert(old~=current and r2[1]=="value")
q:RemoveAsync(old);assert(q:GetSizeAsync()==1)
q:RemoveAsync(current);assert(q:GetSizeAsync()==0)
q:RemoveAsync(current);q:RemoveAsync("unknown")
''')

    def test_queue_receipts_cannot_remove_a_different_queue(self):
        self.probe('''local m=game:GetService("MemoryStoreService")
local a=m:GetQueue("a");local b=m:GetQueue("b")
a:AddAsync(1,60);b:AddAsync(2,60)
local _,aid=a:ReadAsync(1,false,0);local _,bid=b:ReadAsync(1,false,0)
assert(aid~=bid);a:RemoveAsync(bid);b:RemoveAsync(aid)
assert(a:GetSizeAsync()==1 and b:GetSizeAsync()==1)
a:RemoveAsync(aid);b:RemoveAsync(bid)
assert(a:GetSizeAsync()==0 and b:GetSizeAsync()==0)
''')

    def test_queue_zero_invisibility_allows_immediate_reread(self):
        self.probe('''local q=game:GetService("MemoryStoreService"):GetQueue("zero",0)
q:AddAsync(1,60);local r,id=q:ReadAsync(1,false,0)
assert(r[1]==1 and q:GetSizeAsync(true)==1)
q:RemoveAsync(id);assert(q:GetSizeAsync()==1)
assert(q:ReadAsync(1,false,0)[1]==1)
''')

    def test_queue_finite_wait_observes_delayed_producer(self):
        self.probe('''local q=game:GetService("MemoryStoreService"):GetQueue("waiting")
task.delay(1,function() q:AddAsync("produced",60) end)
local r,id=q:ReadAsync(1,false,4)
assert(#r==1 and r[1]=="produced" and type(id)=="string")
q:RemoveAsync(id);assert(q:GetSizeAsync()==0)
''')

    def test_queue_finite_wait_all_or_nothing_and_timeout(self):
        self.probe('''local q=game:GetService("MemoryStoreService"):GetQueue("waiting-all")
q:AddAsync(1,60)
local r,id=q:ReadAsync(2,true,0.25)
assert(#r==0 and id==nil and q:GetSizeAsync(true)==1)
task.delay(1,function() q:AddAsync(2,60) end)
local both,receipt=q:ReadAsync(2,true,3)
assert(#both==2 and both[1]==1 and both[2]==2)
q:RemoveAsync(receipt)
local empty,none=q:ReadAsync(1,false,1);assert(#empty==0 and none==nil)
''')

    def test_queue_finite_wait_inside_delayed_task(self):
        self.probe('''local q=game:GetService("MemoryStoreService"):GetQueue("task-reader")
local seen=false
task.defer(function()
 local r,id=q:ReadAsync(1,false,4)
 assert(r[1]=="task-value");q:RemoveAsync(id);seen=true
end)
task.delay(1,function() q:AddAsync("task-value",60) end)
task.wait(5);assert(seen and q:GetSizeAsync()==0)
''')

    def test_queue_unbounded_wait_is_rejected_without_fake_success(self):
        self.probe('''local q=game:GetService("MemoryStoreService"):GetQueue("unbounded")
assert(not pcall(function() q:ReadAsync(1) end))
assert(q:GetSizeAsync()==0)
q:AddAsync(1,60);assert(q:ReadAsync(1)[1]==1)
''')

    def test_queue_invalid_arguments_are_atomic(self):
        self.probe('''local m=game:GetService("MemoryStoreService")
local q=m:GetQueue("validation")
assert(not pcall(function() m:GetQueue("validation",-1) end))
assert(not pcall(function() q:AddAsync(nil,60) end))
assert(not pcall(function() q:AddAsync(1,0.5) end))
assert(not pcall(function() q:AddAsync(1,60,math.huge) end))
assert(not pcall(function() q:AddAsync(string.rep("x",32769),60) end))
local cycle={};cycle.self=cycle
assert(not pcall(function() q:AddAsync(cycle,60) end))
q:AddAsync(1,60)
for _,n in ipairs({0,101,1.5}) do assert(not pcall(function() q:ReadAsync(n,false,0) end)) end
assert(not pcall(function() q:ReadAsync(1,1,0) end))
assert(not pcall(function() q:ReadAsync(1,false,61) end))
assert(not pcall(function() q:ReadAsync(1,false,-2) end))
assert(not pcall(function() q:GetSizeAsync(1) end))
assert(not pcall(function() q:RemoveAsync(nil) end))
assert(q:GetSizeAsync(true)==1)
''')

    def test_queue_budget_is_shared_with_maps_and_reclaimed(self):
        self.probe('''local m=game:GetService("MemoryStoreService")
local h=m:GetHashMap("budget");local q=m:GetQueue("budget")
h:SetAsync("k",true,60)
for i=1,4095 do q:AddAsync(i,1) end
assert(q:GetSizeAsync()==4095)
assert(not pcall(function() q:AddAsync(4096,60) end))
local r,id=q:ReadAsync(1,false,0);q:RemoveAsync(id)
q:AddAsync(4096,1);assert(q:GetSizeAsync()==4095)
task.wait(1);assert(q:GetSizeAsync()==0 and h:GetAsync("k")==true)
q:AddAsync("reclaimed",60);assert(q:GetSizeAsync()==1)
''')

    def test_queue_handle_limit_preserves_existing_handles(self):
        self.probe('''local m=game:GetService("MemoryStoreService")
local first=m:GetQueue("handle-1")
for i=2,256 do m:GetQueue("handle-"..i) end
assert(not pcall(function() m:GetQueue("overflow") end))
assert(not pcall(function() m:GetQueue("handle-1",1) end))
assert(m:GetQueue("handle-1")==first)
first:AddAsync(1,60);assert(first:GetSizeAsync()==1)
''')

    def test_queue_remove_trace_uses_receipt_variable(self):
        _, output=self.probe('''local q=game:GetService("MemoryStoreService"):GetQueue("trace")
q:AddAsync("x",60);local r,id=q:ReadAsync(1,false,0);q:RemoveAsync(id)
''')
        self.assertRegex(output,r':RemoveAsync\(queueReceipt\w*\)')
        self.assertNotIn('mock-queue-receipt-',output)

    def test_debris_default_lifetime_and_no_yield(self):
        self.probe('''local d=game:GetService("Debris")
local p=Instance.new("Part",workspace)
assert(select("#",d:AddItem(p))==0 and p.Parent==workspace)
task.wait(9);assert(p.Parent==workspace)
task.wait(1);assert(p.Parent==nil)
assert(not pcall(function() p.Parent=workspace end))
''')

    def test_debris_destroys_subtree_and_disconnects_signals(self):
        self.probe('''local d=game:GetService("Debris")
local f=Instance.new("Folder",workspace);local p=Instance.new("Part",f)
local destroyed=0
local a=f.Destroying:Connect(function() destroyed+=1 end)
local b=p.Destroying:Connect(function() destroyed+=1 end)
d:AddItem(f,1);assert(destroyed==0)
task.wait(1)
assert(destroyed==2 and f.Parent==nil and p.Parent==nil and not a.Connected and not b.Connected)
assert(not pcall(function() p.Parent=workspace end))
''')

    def test_debris_same_deadline_is_processed_before_user_task(self):
        self.probe('''local d=game:GetService("Debris")
local p=Instance.new("Part",workspace)
local seen=false
task.delay(1,function() assert(p.Parent==nil);seen=true end)
d:AddItem(p,1);task.wait(1);assert(seen)
''')

    def test_debris_uses_due_time_not_insertion_order(self):
        self.probe('''local d=game:GetService("Debris")
local a=Instance.new("Folder",workspace);local b=Instance.new("Folder",workspace)
d:AddItem(a,3);d:AddItem(b,1)
task.wait(1);assert(a.Parent==workspace and b.Parent==nil)
task.wait(2);assert(a.Parent==nil)
''')

    def test_debris_zero_negative_and_legacy_alias(self):
        self.probe('''local d=game:GetService("Debris")
local a=Instance.new("Folder",workspace);local b=Instance.new("Folder",workspace)
d:AddItem(a,0);d:addItem(b,-1)
task.wait();assert(a.Parent==nil and b.Parent==nil)
''')

    def test_debris_manual_destroy_and_duplicate_schedule_are_idempotent(self):
        self.probe('''local d=game:GetService("Debris")
local p=Instance.new("Folder",workspace);local count=0
p.Destroying:Connect(function() count+=1 end)
d:AddItem(p,1);d:AddItem(p,2);p:Destroy()
task.wait(3);assert(count==1)
d:AddItem(p,0);task.wait();assert(count==1)
''')

    def test_debris_timers_outlive_originating_script_instance(self):
        self.probe('''local d=game:GetService("Debris")
local owner=Instance.new("Script",workspace)
local p=Instance.new("Folder",workspace)
d:AddItem(p,1);owner:Destroy();task.wait(1)
assert(p.Parent==nil)
''')

    def test_debris_engine_timers_do_not_consume_user_task_quota(self):
        log,_=self.probe('''local d=game:GetService("Debris")
local nodes={}
for i=1,60 do nodes[i]=Instance.new("Folder",workspace);d:AddItem(nodes[i],1) end
task.wait(1)
for _,p in ipairs(nodes) do assert(p.Parent==nil) end
''')
        self.assertNotIn('TASK LIMIT REACHED:',log)

    def test_debris_hard_limit_evicts_oldest_and_maxitems_is_readonly(self):
        self.probe('''local d=game:GetService("Debris")
assert(d.MaxItems==1000)
assert(not pcall(function() d.MaxItems=2000 end))
local oldest=Instance.new("Folder",workspace);d:AddItem(oldest,100)
for i=1,1000 do local p=Instance.new("Folder",workspace);d:AddItem(p,100) end
assert(oldest.Parent==nil)
''')

    def test_debris_invalid_items_and_lifetimes_do_not_schedule(self):
        self.probe('''local d=game:GetService("Debris")
local p=Instance.new("Folder",workspace)
for _,value in ipairs({{},false,function() end,workspace,game,Vector3.new()}) do
 assert(not pcall(function() d:AddItem(value,0) end))
end
for _,value in ipairs({math.huge,-math.huge,0/0,"1"}) do
 assert(not pcall(function() d:AddItem(p,value) end))
end
task.wait(1);assert(p.Parent==workspace)
''')

    def test_debris_long_lifetime_is_drained_after_main_finishes(self):
        log,_=self.probe('''local p=Instance.new("Folder",workspace)
p.Destroying:Connect(function() print("LONG_DEBRIS_DESTROYED") end)
game:GetService("Debris"):AddItem(p,200)
''')
        self.assertIn('LONG_DEBRIS_DESTROYED',log)


class EnvironmentV4RunnerTests(unittest.IsolatedAsyncioTestCase):
    async def test_queue_is_partial_with_live_behavior_unverified(self):
        from bot.runner import run_job
        result=await run_job(b'''local q=game:GetService("MemoryStoreService"):GetQueue("x")
q:AddAsync(false,60);local r,id=q:ReadAsync(1,false,0);assert(r[1]==false)
q:RemoveAsync(id);print("QUEUE_PATH_OBSERVED")''',engine='envlog',timeout=15)
        self.assertFalse(result.ok)
        self.assertEqual(result.status,'a backend service used job-local simulation; live behavior is not verified')
        self.assertIn(b'QUEUE_PATH_OBSERVED',result.output)

    async def test_queue_state_is_isolated_between_jobs(self):
        from bot.runner import run_job
        await run_job(b'game:GetService("MemoryStoreService"):GetQueue("isolation"):AddAsync(1,60)',engine='envlog',timeout=15)
        result=await run_job(b'''local q=game:GetService("MemoryStoreService"):GetQueue("isolation")
assert(q:GetSizeAsync()==0);print("ISOLATED_QUEUE")''',engine='envlog',timeout=15)
        self.assertIn(b'ISOLATED_QUEUE',result.output)

    async def test_debris_output_preserves_only_catmio_banner_comment(self):
        from bot.runner import run_job
        result=await run_job(b'''local p=Instance.new("Part",workspace)
game:GetService("Debris"):AddItem(p,1)
task.wait(1);assert(p.Parent==nil);print("inside--string")''',engine='envlog',timeout=15)
        self.assertIn(b'catmio',result.output.lower())
        self.assertIn(b'inside--string',result.output)
        comments=[line for line in result.output.splitlines() if line.lstrip().startswith(b'--')]
        self.assertEqual(len(comments),1)
        self.assertIn(b'catmio',comments[0].lower())

if __name__=='__main__':
    unittest.main()
