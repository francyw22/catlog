"""Bounded RunService frame-clock probes, not native scheduler conformance."""
from pathlib import Path
import os
import subprocess
import tempfile
import unittest

ROOT=Path(__file__).resolve().parents[1]


class RunServiceEnvironmentTests(unittest.TestCase):
    def probe(self,source):
        with tempfile.TemporaryDirectory() as td:
            inp,out=Path(td)/'in.lua',Path(td)/'out.lua'
            inp.write_text(source+'\nprint("ENVIRONMENT_V7_OK")\n')
            run=subprocess.run([str(ROOT/'lune'),'run',str(ROOT/'main.luau'),str(inp),str(out)],
                cwd=ROOT,env={**os.environ,'CATLOG_HTTP':'off'},capture_output=True,text=True,timeout=30)
            log=run.stdout+run.stderr
            self.assertEqual(run.returncode,0,log)
            self.assertNotIn('COROUTINE ERROR:',log,log)
            self.assertNotIn('script compilation failed',log,log)
            self.assertIn('ENVIRONMENT_V7_OK',log,log)
            return log,out.read_text()

    def test_render_registration_does_not_execute_and_unbind_before_wait_prevents_calls(self):
        self.probe('''local r=game:GetService("RunService")
local n=0
assert(select("#",r:BindToRenderStep("a",100,function() n+=1 end))==0)
assert(n==0)
r:UnbindFromRenderStep("a");r:UnbindFromRenderStep("missing")
task.wait(1);assert(n==0)
''')

    def test_render_priorities_are_low_first_and_same_priority_is_stable_locally(self):
        self.probe('''local r=game:GetService("RunService");local order={}
r:BindToRenderStep("b",20,function(dt) assert(math.abs(dt-1/60)<1e-9);table.insert(order,"b") end)
r:BindToRenderStep("a",10,function() table.insert(order,"a") end)
r:BindToRenderStep("c",20,function() table.insert(order,"c") end)
r.Heartbeat:Wait()
assert(table.concat(order,"")=="abc")
''')

    def test_render_rebinding_replaces_instead_of_accumulating(self):
        self.probe('''local r=game:GetService("RunService");local old,new=0,0
r:BindToRenderStep("a",1,function() old+=1 end)
r:BindToRenderStep("a",2,function() new+=1 end)
r.Heartbeat:Wait();assert(old==0 and new==1)
''')

    def test_unbind_and_rebind_during_dispatch_skip_old_snapshot(self):
        self.probe('''local r=game:GetService("RunService");local old,new=0,0
r:BindToRenderStep("first",1,function()
 r:UnbindFromRenderStep("second")
 r:BindToRenderStep("second",2,function() new+=1 end)
 r:UnbindFromRenderStep("first")
end)
r:BindToRenderStep("second",2,function() old+=1 end)
r.Heartbeat:Wait();assert(old==0 and new==0)
r.Heartbeat:Wait();assert(old==0 and new==1)
''')

    def test_seven_frame_signals_are_not_fired_at_registration(self):
        self.probe('''local r=game:GetService("RunService");local n=0
for _,name in ipairs({"PreRender","RenderStepped","PreAnimation","Stepped","PreSimulation","PostSimulation","Heartbeat"}) do
 r[name]:Connect(function() n+=1 end)
end
assert(n==0)
r.Heartbeat:Wait();assert(n==7)
''')

    def test_local_phase_order_and_stepped_arity(self):
        self.probe('''local r=game:GetService("RunService");local order={}
for _,name in ipairs({"PreRender","RenderStepped","PreAnimation","PreSimulation","PostSimulation","Heartbeat"}) do
 r[name]:Connect(function(dt) assert(math.abs(dt-1/60)<1e-9);table.insert(order,name) end)
end
r.Stepped:Connect(function(time,dt) assert(time>0 and math.abs(dt-1/60)<1e-9);table.insert(order,"Stepped") end)
r:BindToRenderStep("bound",100,function() table.insert(order,"bound") end)
r.Heartbeat:Wait()
assert(table.concat(order,",")=="PreRender,bound,RenderStepped,PreAnimation,Stepped,PreSimulation,PostSimulation,Heartbeat")
''')

    def test_signal_wait_returns_dt_and_stepped_returns_time_dt(self):
        self.probe('''local r=game:GetService("RunService")
local dt=r.Heartbeat:Wait();assert(math.abs(dt-1/60)<1e-9)
assert(select("#",r.PreRender:Wait())==1)
local time,step=r.Stepped:Wait()
assert(math.abs(time-3/60)<1e-9 and math.abs(step-1/60)<1e-9)
''')

    def test_fixed_bindings_return_disconnectable_connections_and_default_to_30hz(self):
        self.probe('''local r=game:GetService("RunService");local n=0
local c=r:BindToSimulation(function(dt) assert(math.abs(dt-1/30)<1e-9);n+=1 end)
assert(c.Connected and typeof(c)=="RBXScriptConnection" and n==0)
r.Heartbeat:Wait();assert(n==0)
r.Heartbeat:Wait();assert(n==1)
c:Disconnect();c:Disconnect();r.Heartbeat:Wait();r.Heartbeat:Wait()
assert(n==1 and not c.Connected)
''')

    def test_all_fixed_frequencies_fire_expected_counts(self):
        self.probe('''local r=game:GetService("RunService");local counts={}
local rates={Hz60=60,Hz30=30,Hz15=15,Hz10=10,Hz5=5,Hz1=1}
for name,rate in pairs(rates) do
 counts[name]=0
 r:BindToSimulation(function(dt) assert(math.abs(dt-1/rate)<1e-9);counts[name]+=1 end,Enum.StepFrequency[name])
end
task.wait(1)
for name,rate in pairs(rates) do assert(counts[name]==rate,name..":"..counts[name]) end
''')

    def test_fixed_animation_precedes_fixed_simulation_and_orders_priorities(self):
        self.probe('''local r=game:GetService("RunService");local order={}
r:BindToSimulation(function() table.insert(order,"simulation") end,Enum.StepFrequency.Hz60,1)
r:BindToAnimation(function() table.insert(order,"animation-late") end,Enum.StepFrequency.Hz60,10)
r:BindToAnimation(function() table.insert(order,"animation-early") end,Enum.StepFrequency.Hz60,1)
r.Heartbeat:Wait()
assert(table.concat(order,",")=="animation-early,animation-late,simulation")
''')

    def test_new_fixed_binding_during_frame_is_deferred(self):
        self.probe('''local r=game:GetService("RunService");local n=0
r:BindToRenderStep("a",1,function()
 r:BindToSimulation(function() n+=1 end,Enum.StepFrequency.Hz60)
 r:UnbindFromRenderStep("a")
end)
r.Heartbeat:Wait();assert(n==0)
r.Heartbeat:Wait();assert(n==1)
''')

    def test_callbacks_can_disconnect_another_due_fixed_binding(self):
        self.probe('''local r=game:GetService("RunService");local n=0;local second
r:BindToSimulation(function() second:Disconnect() end,Enum.StepFrequency.Hz60,1)
second=r:BindToSimulation(function() n+=1 end,Enum.StepFrequency.Hz60,2)
r.Heartbeat:Wait();assert(n==0)
''')

    def test_frame_once_and_disconnect_use_real_connection_state(self):
        self.probe('''local r=game:GetService("RunService");local n=0;local m=0
local once=r.Heartbeat:Once(function() n+=1 end)
local c=r.Heartbeat:Connect(function() m+=1 end)
r.Heartbeat:Wait();assert(n==1 and m==1 and not once.Connected)
c:Disconnect();r.Heartbeat:Wait();assert(n==1 and m==1)
''')

    def test_frame_callback_errors_do_not_stop_other_bindings(self):
        log,_=self.probe('''local r=game:GetService("RunService");local n=0
r:BindToRenderStep("bad",1,function() error("private detail") end)
r:BindToRenderStep("good",2,function() n+=1 end)
r.Heartbeat:Wait();assert(n==1)
''')
        self.assertIn('SIGNAL CALLBACK ERROR:',log)
        self.assertNotIn('private detail',log)

    def test_yielding_frame_callback_is_closed_without_resumption(self):
        log,_=self.probe('''local r=game:GetService("RunService");local n=0
r:BindToRenderStep("a",1,function() coroutine.yield();n+=1 end)
r.Heartbeat:Wait();r:UnbindFromRenderStep("a");task.wait(1)
assert(n==0)
''')
        self.assertIn('SIGNAL CALLBACK ERROR:',log)

    def test_frame_wait_inside_frame_callback_errors_without_leaking_waiter(self):
        log,_=self.probe('''local r=game:GetService("RunService");local n=0
r:BindToRenderStep("a",1,function() r.Heartbeat:Wait();n+=1 end)
r.Heartbeat:Wait();r:UnbindFromRenderStep("a");assert(n==0)
''')
        self.assertIn('SIGNAL CALLBACK ERROR:',log)

    def test_waiter_inside_non_yielding_transform_is_pruned_after_close(self):
        self.probe('''local r=game:GetService("RunService")
local d=game:GetService("DataStoreService"):GetDataStore("waiters")
assert(not pcall(function() d:UpdateAsync("k",function() r.Heartbeat:Wait();return 1 end) end))
r.Heartbeat:Wait()
assert(d:GetAsync("k")==nil)
''')

    def test_closed_transform_waiters_do_not_exhaust_future_valid_waits(self):
        self.probe('''local r=game:GetService("RunService")
local d=game:GetService("DataStoreService"):GetDataStore("closed-waiters")
for i=1,130 do
 assert(not pcall(function() d:UpdateAsync("key",function() r.Heartbeat:Wait();return 1 end) end))
end
assert(r.Heartbeat:Wait()>0)
''')

    def test_frame_wait_from_deferred_task_resumes_correctly(self):
        self.probe('''local r=game:GetService("RunService");local done=false
task.defer(function() local dt=r.Heartbeat:Wait();assert(dt>0);done=true end)
task.wait(0.1);assert(done)
''')

    def test_binding_without_wait_does_not_keep_scheduler_alive_after_main(self):
        log,_=self.probe('''local r=game:GetService("RunService")
r:BindToRenderStep("a",1,function() print("UNWANTED_FRAME") end)
''')
        self.assertNotIn('UNWANTED_FRAME',log)
        self.assertNotIn('ENGINE STEP LIMIT REACHED:',log)

    def test_idle_clock_restarts_after_long_wait_without_backfill(self):
        self.probe('''local r=game:GetService("RunService");local n=0
task.wait(100)
r:BindToRenderStep("a",1,function() n+=1 end)
r.Heartbeat:Wait();assert(n==1)
''')

    def test_frame_deadline_is_processed_before_same_deadline_user_task(self):
        self.probe('''local r=game:GetService("RunService");local n=0
r:BindToRenderStep("a",1,function() n+=1 end)
local checked=false
task.delay(1/60,function() assert(n==1);checked=true end)
r.Heartbeat:Wait();assert(checked)
''')

    def test_invalid_bindings_do_not_replace_existing(self):
        self.probe('''local r=game:GetService("RunService");local n=0
r:BindToRenderStep("a",1,function() n+=1 end)
assert(not pcall(function() r:BindToRenderStep("a",math.huge,function() end) end))
assert(not pcall(function() r:BindToRenderStep("a",1,nil) end))
assert(not pcall(function() r:BindToRenderStep("",1,function() end) end))
assert(not pcall(function() r:BindToSimulation(function() end,Enum.KeyCode.A) end))
assert(not pcall(function() r:BindToAnimation(function() end,nil,0.5) end))
r.Heartbeat:Wait();assert(n==1)
''')

    def test_binding_limit_and_disconnected_fixed_slot_recovery(self):
        self.probe('''local r=game:GetService("RunService")
local first=r:BindToSimulation(function() end)
for i=2,256 do r:BindToRenderStep("b"..i,i,function() end) end
assert(not pcall(function() r:BindToRenderStep("overflow",1,function() end) end))
first:Disconnect()
local recovered=r:BindToAnimation(function() end)
assert(recovered.Connected)
''')

    def test_long_wait_hits_explicit_frame_budget_and_continues_main(self):
        log,_=self.probe('''local r=game:GetService("RunService");local n=0
r:BindToRenderStep("a",1,function() n+=1 end)
task.wait(10)
assert(n==240)
assert(not pcall(function() r.Heartbeat:Wait() end))
''')
        self.assertIn('ENGINE STEP LIMIT REACHED:',log)

    def test_callback_budget_is_separate_and_explicit(self):
        log,_=self.probe('''local r=game:GetService("RunService");local n=0
for i=1,256 do r:BindToRenderStep("binding"..i,i,function() n+=1 end) end
task.wait(1);assert(n==4096)
''')
        self.assertIn('ENGINE STEP LIMIT REACHED:',log)

    def test_pending_delayed_task_advances_frames_without_synthetic_100_second_tail(self):
        log,_=self.probe('''local r=game:GetService("RunService");local n=0
r:BindToRenderStep("a",1,function() n+=1 end)
task.delay(0.05,function() assert(n==3);print("DELAYED_FRAME_CHECK") end)
''')
        self.assertIn('DELAYED_FRAME_CHECK',log)
        self.assertNotIn('ENGINE STEP LIMIT REACHED:',log)

    def test_isresimulating_is_false_in_local_nonrollback_profile(self):
        self.probe('''assert(game:GetService("RunService"):IsResimulating()==false)''')


class RunServiceRunnerTests(unittest.IsolatedAsyncioTestCase):
    async def test_frame_budget_is_partial_not_a_successful_complete_run(self):
        from bot.runner import run_job
        result=await run_job(b'''local r=game:GetService("RunService")
r:BindToRenderStep("a",1,function() end)
task.wait(10);print("MAIN_CONTINUED")''',engine='envlog',timeout=15)
        self.assertFalse(result.ok)
        self.assertEqual(result.status,'the virtual engine step limit was reached; the trace is incomplete')
        self.assertIn(b'MAIN_CONTINUED',result.output)

    async def test_later_script_error_overrides_frame_budget_diagnostic(self):
        from bot.runner import run_job
        result=await run_job(b'''local r=game:GetService("RunService")
r:BindToRenderStep("a",1,function() end);task.wait(10)
local bad=nil;if bad<1 then print("unreachable") end''',engine='envlog',timeout=15)
        self.assertFalse(result.ok)
        self.assertIn('script error:',result.status)

    async def test_frame_signal_only_is_reported_as_engine_simulation(self):
        from bot.runner import run_job
        result=await run_job(b'''local r=game:GetService("RunService")
local n=0;r.Heartbeat:Connect(function() n+=1 end)
r.Heartbeat:Wait();assert(n==1);print("HEARTBEAT_OBSERVED")''',engine='envlog',timeout=15)
        self.assertFalse(result.ok)
        self.assertEqual(result.status,'an engine service used local simulation; live behavior is not verified')
        self.assertIn(b'HEARTBEAT_OBSERVED',result.output)

if __name__=='__main__':unittest.main()
