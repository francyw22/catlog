"""Stateful messaging and team/player graph tests against local Lune only."""
from pathlib import Path
import os
import subprocess
import tempfile
import unittest

ROOT=Path(__file__).resolve().parents[1]


class EnvironmentV6Tests(unittest.TestCase):
    def probe(self,source):
        with tempfile.TemporaryDirectory() as td:
            inp,out=Path(td)/'in.lua',Path(td)/'out.lua'
            inp.write_text(source+'\nprint("ENVIRONMENT_V6_OK")\n')
            run=subprocess.run([str(ROOT/'lune'),'run',str(ROOT/'main.luau'),str(inp),str(out)],
                cwd=ROOT,env={**os.environ,'CATLOG_HTTP':'off'},capture_output=True,text=True,timeout=30)
            log=run.stdout+run.stderr
            self.assertEqual(run.returncode,0,log)
            self.assertNotIn('COROUTINE ERROR:',log,log)
            self.assertNotIn('script compilation failed',log,log)
            self.assertIn('ENVIRONMENT_V6_OK',log,log)
            return log,out.read_text()

    def test_message_registration_is_nonexecuting_and_connection_is_real_local_state(self):
        log,_=self.probe('''local m=game:GetService("MessagingService")
local n=0
local c=m:SubscribeAsync("x",function() n+=1 end)
assert(n==0 and c.Connected and typeof(c)=="RBXScriptConnection")
assert(#m:GetChildren()==0)
c:Disconnect();c:Disconnect();assert(not c.Connected and n==0)
''')
        self.assertIn('SIMULATED BACKEND API: MessagingService',log)
        self.assertIn('FUNCTION BODY NOT OBSERVED:',log)

    def test_message_delivery_topic_routing_and_false(self):
        self.probe('''local m=game:GetService("MessagingService")
local n,other,data=0,0,nil
m:SubscribeAsync("x",function(message) n+=1;data=message.Data;assert(type(message.Sent)=="number") end)
m:SubscribeAsync("y",function() other+=1 end)
assert(select("#",m:PublishAsync("x",false))==0)
assert(n==1 and other==0 and data==false)
m:PublishAsync("unused",9);assert(n==1)
''')

    def test_message_subscribers_receive_independent_copies(self):
        self.probe('''local m=game:GetService("MessagingService")
local payload={nested={n=1}};local seen
m:SubscribeAsync("x",function(message) message.Data.nested.n=9 end)
m:SubscribeAsync("x",function(message) seen=message.Data.nested.n end)
m:PublishAsync("x",payload)
assert(payload.nested.n==1 and seen==1)
''')

    def test_message_disconnect_prevents_future_and_pending_delivery(self):
        self.probe('''local m=game:GetService("MessagingService")
local second;local n=0
m:SubscribeAsync("x",function() second:Disconnect() end)
second=m:SubscribeAsync("x",function() n+=1 end)
m:PublishAsync("x",1);m:PublishAsync("x",2)
assert(n==0 and not second.Connected)
''')

    def test_message_nested_publish_is_queued_and_uses_subscription_snapshot(self):
        self.probe('''local m=game:GetService("MessagingService")
local order={};local first
first=m:SubscribeAsync("x",function(message)
 table.insert(order,"outer")
 m:SubscribeAsync("x",function(child) table.insert(order,child.Data) end)
 m:PublishAsync("x","child")
 first:Disconnect();table.insert(order,"after")
end)
m:PublishAsync("x","root")
assert(#order==3 and order[1]=="outer" and order[2]=="after" and order[3]=="child")
''')

    def test_message_sent_uses_job_epoch_plus_virtual_time(self):
        self.probe('''local m=game:GetService("MessagingService")
local times={}
m:SubscribeAsync("x",function(message) table.insert(times,message.Sent) end)
m:PublishAsync("x",1);task.wait(5);m:PublishAsync("x",2)
assert(times[1]>1000000000 and times[2]-times[1]==5)
''')

    def test_message_errors_do_not_stop_other_subscribers_or_leak_details(self):
        log,_=self.probe('''local m=game:GetService("MessagingService")
local n=0
m:SubscribeAsync("x",function() error("private callback detail") end)
m:SubscribeAsync("x",function() n+=1 end)
m:PublishAsync("x",1);assert(n==1)
''')
        self.assertIn('SIGNAL CALLBACK ERROR:',log)
        self.assertNotIn('private callback detail',log)

    def test_message_yielding_callback_is_closed_not_resumed(self):
        log,_=self.probe('''local m=game:GetService("MessagingService")
local n=0
m:SubscribeAsync("x",function() coroutine.yield();n+=1 end)
m:PublishAsync("x",1);task.wait(1);assert(n==0)
''')
        self.assertIn('SIGNAL CALLBACK ERROR:',log)

    def test_message_validation_happens_before_delivery(self):
        self.probe('''local m=game:GetService("MessagingService")
local n=0
m:SubscribeAsync("x",function() n+=1 end)
assert(not pcall(function() m:SubscribeAsync("",function() end) end))
assert(not pcall(function() m:SubscribeAsync("x",nil) end))
assert(not pcall(function() m:PublishAsync(string.rep("x",81),1) end))
assert(not pcall(function() m:PublishAsync("x",nil) end))
assert(not pcall(function() m:PublishAsync("x",string.rep("x",1025)) end))
local cycle={};cycle.self=cycle
assert(not pcall(function() m:PublishAsync("x",cycle) end))
assert(not pcall(function() m:PublishAsync("x",{f=function() n+=1 end}) end))
assert(n==0)
m:PublishAsync("x",1);assert(n==1)
''')

    def test_message_active_subscription_limit_and_recovery(self):
        self.probe('''local m=game:GetService("MessagingService")
local first=m:SubscribeAsync("x",function() end)
for i=2,128 do m:SubscribeAsync("x",function() end) end
assert(not pcall(function() m:SubscribeAsync("x",function() end) end))
first:Disconnect()
local recovered=m:SubscribeAsync("x",function() end)
assert(recovered.Connected)
''')

    def test_message_publish_budget_is_bounded(self):
        self.probe('''local m=game:GetService("MessagingService")
for i=1,1024 do m:PublishAsync("unused",i) end
assert(not pcall(function() m:PublishAsync("unused",1025) end))
''')

    def test_getteams_filters_direct_children_and_returns_copies(self):
        self.probe('''local teams=game:GetService("Teams")
assert(#teams:GetTeams()==0)
local a=Instance.new("Team",teams);local folder=Instance.new("Folder",teams)
local b=Instance.new("Team",folder)
local list=teams:GetTeams();assert(#list==1 and list[1]==a)
list[1]=nil;assert(#teams:GetTeams()==1)
b.Parent=teams;assert(#teams:GetTeams()==2)
a:Destroy();assert(#teams:GetTeams()==1 and teams:GetTeams()[1]==b)
''')

    def test_getplayers_uses_graph_without_fabricating_users(self):
        self.probe('''local players=game:GetService("Players")
local localPlayer=players.LocalPlayer
local before=players:GetPlayers();assert(#before==1 and before[1]==localPlayer)
local p=Instance.new("Player",players);p.UserId=987
local folder=Instance.new("Folder",players);local nested=Instance.new("Player",folder)
assert(#players:GetPlayers()==2)
local list=players:GetPlayers();list[1]=nil;assert(#players:GetPlayers()==2)
p.Parent=nil;assert(#players:GetPlayers()==1)
localPlayer.Parent=nil;assert(#players:GetPlayers()==0 and #players:GetPlayers()==0)
''')

    def test_team_getplayers_and_neutral_keeps_team_reference(self):
        self.probe('''local players=game:GetService("Players");local teams=game:GetService("Teams")
local p=players.LocalPlayer;local a=Instance.new("Team",teams)
assert(#a:GetPlayers()==0 and p.Team==nil and p.Neutral)
p.Team=a;assert(p.Team==a and not p.Neutral and #a:GetPlayers()==1 and a:GetPlayers()[1]==p)
p.Neutral=true;assert(p.Team==a and p.Neutral and #a:GetPlayers()==0)
p.Neutral=false;assert(#a:GetPlayers()==1)
p.Team=nil;assert(p.Team==nil and p.Neutral and #a:GetPlayers()==0)
''')

    def test_team_playeradded_removed_only_on_membership_transition(self):
        self.probe('''local p=game:GetService("Players").LocalPlayer
local teams=game:GetService("Teams");local a=Instance.new("Team",teams);local b=Instance.new("Team",teams)
local added,removed,other=0,0,0
a.PlayerAdded:Connect(function(player) assert(player==p);added+=1 end)
a.PlayerRemoved:Connect(function(player) assert(player==p);removed+=1 end)
b.PlayerAdded:Connect(function(player) assert(player==p);other+=1 end)
assert(added==0 and removed==0 and other==0)
p.Team=a;p.Team=a;assert(added==1 and removed==0)
p.Neutral=true;p.Neutral=true;assert(removed==1)
p.Neutral=false;assert(added==2)
p.Team=b;assert(removed==2 and other==1)
''')

    def test_team_color_assignment_selects_matching_registered_team(self):
        self.probe('''local p=game:GetService("Players").LocalPlayer;local teams=game:GetService("Teams")
local red=Instance.new("Team",teams);red.TeamColor=BrickColor.new("Bright red")
local blue=Instance.new("Team",teams);blue.TeamColor=BrickColor.new("Bright blue")
p.Team=red;assert(p.TeamColor==red.TeamColor)
p.TeamColor=blue.TeamColor;assert(p.Team==blue and not p.Neutral and #blue:GetPlayers()==1 and #red:GetPlayers()==0)
p.TeamColor=BrickColor.new("Bright green");assert(p.Team==nil and p.Neutral)
''')

    def test_team_parent_changes_of_player_update_membership_events(self):
        self.probe('''local players=game:GetService("Players");local team=Instance.new("Team",game:GetService("Teams"))
local p=Instance.new("Player");p.Team=team
local a,r=0,0
team.PlayerAdded:Connect(function() a+=1 end);team.PlayerRemoved:Connect(function() r+=1 end)
p.Parent=players;assert(a==1 and #team:GetPlayers()==1)
p.Parent=nil;assert(r==1 and #team:GetPlayers()==0)
p.Parent=players;p:Destroy();assert(a==2 and r==2 and #team:GetPlayers()==0)
''')

    def test_team_property_signals_cover_synchronized_values(self):
        self.probe('''local p=game:GetService("Players").LocalPlayer
local team=Instance.new("Team",game:GetService("Teams"));team.TeamColor=BrickColor.new("Bright red")
local a,b,c=0,0,0
p:GetPropertyChangedSignal("Team"):Connect(function() a+=1 end)
p:GetPropertyChangedSignal("TeamColor"):Connect(function() b+=1 end)
p:GetPropertyChangedSignal("Neutral"):Connect(function() c+=1 end)
p.Team=team;assert(a==1 and b==1 and c==1)
p.Team=team;assert(a==1 and b==1 and c==1)
p.Neutral=true;assert(a==1 and b==1 and c==2)
''')

    def test_team_invalid_writes_are_atomic(self):
        self.probe('''local p=game:GetService("Players").LocalPlayer
local team=Instance.new("Team",game:GetService("Teams"));p.Team=team
assert(not pcall(function() team.TeamColor="red" end))
assert(not pcall(function() p.Team=Instance.new("Folder") end))
assert(not pcall(function() p.TeamColor="red" end))
assert(not pcall(function() p.Neutral=1 end))
assert(p.Team==team and not p.Neutral)
''')

    def test_player_lookup_uses_identity_and_does_not_create_results(self):
        self.probe('''local players=game:GetService("Players");local p=players.LocalPlayer
local n=#players:GetPlayers()
assert(players:GetPlayerByUserId(p.UserId)==p and players:GetPlayerByUserId(9999999)==nil)
assert(players:GetPlayerFromCharacter(p.Character)==p)
assert(players:GetPlayerFromCharacter(Instance.new("Model"))==nil)
assert(#players:GetPlayers()==n)
local other=Instance.new("Player",players);other.UserId=567
local model=Instance.new("Model");other.Character=model
assert(players:GetPlayerByUserId(567)==other and players:GetPlayerFromCharacter(model)==other)
other:Destroy();assert(players:GetPlayerByUserId(567)==nil and players:GetPlayerFromCharacter(model)==nil)
''')


class EnvironmentV6RunnerTests(unittest.IsolatedAsyncioTestCase):
    async def test_messaging_is_reported_partial_and_output_is_preserved(self):
        from bot.runner import run_job
        result=await run_job(b'''local m=game:GetService("MessagingService")
m:SubscribeAsync("x",function(message) print("DELIVERED",message.Data) end)
m:PublishAsync("x","hello")''',engine='envlog',timeout=15)
        self.assertFalse(result.ok)
        self.assertEqual(result.status,'a function body was not observed; the trace is incomplete')
        self.assertIn(b'DELIVERED',result.output)

    async def test_messaging_state_is_not_shared_between_jobs(self):
        from bot.runner import run_job
        await run_job(b'game:GetService("MessagingService"):SubscribeAsync("x",function() print("OLD_SUBSCRIBER") end)',engine='envlog',timeout=15)
        result=await run_job(b'game:GetService("MessagingService"):PublishAsync("x",1);print("FRESH_JOB")',engine='envlog',timeout=15)
        self.assertFalse(result.ok)
        self.assertIn(b'FRESH_JOB',result.output)
        self.assertNotIn(b'OLD_SUBSCRIBER',result.output)

    async def test_subscribed_function_notice_does_not_hide_runtime_error(self):
        from bot.runner import run_job
        result=await run_job(b'''game:GetService("MessagingService"):SubscribeAsync("x",function() end)
local bad=nil;if bad<1 then print("unreachable") end''',engine='envlog',timeout=15)
        self.assertFalse(result.ok)
        self.assertIn('script error:',result.status)

    async def test_messaging_notice_does_not_hide_runtime_error(self):
        from bot.runner import run_job
        result=await run_job(b'''game:GetService("MessagingService"):PublishAsync("x",1)
local bad=nil;if bad<1 then print("unreachable") end''',engine='envlog',timeout=15)
        self.assertFalse(result.ok)
        self.assertIn('script error:',result.status)

if __name__=='__main__':
    unittest.main()
