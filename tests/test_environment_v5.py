"""Catalog and stateful service probes; not Roblox engine conformance."""
from pathlib import Path
import asyncio
import sys
import json
import os
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
DUMP = json.loads((ROOT/'core/io/apidump.json').read_text())


class EnvironmentV5Tests(unittest.TestCase):
    def probe(self, source):
        with tempfile.TemporaryDirectory() as td:
            inp,out=Path(td)/'in.lua',Path(td)/'out.lua'
            inp.write_text(source+'\nprint("ENVIRONMENT_V5_OK")\n')
            result=subprocess.run([str(ROOT/'lune'),'run',str(ROOT/'main.luau'),str(inp),str(out)],
                                  cwd=ROOT,env={**os.environ,'CATLOG_HTTP':'off'},capture_output=True,text=True,timeout=35)
            log=result.stdout+result.stderr
            self.assertEqual(result.returncode,0,log)
            for marker in ('COROUTINE ERROR:', 'SIGNAL CALLBACK ERROR:', 'script compilation failed'):
                self.assertNotIn(marker,log,log)
            self.assertIn('ENVIRONMENT_V5_OK',log,log)
            return log,out.read_text()

    def test_all_dump_services_are_discoverable_except_explicit_block(self):
        names=sorted(c['Name'] for c in DUMP['Classes'] if 'Service' in c.get('Tags',[]) and c['Name']!='DebuggerManager')
        values='{'+','.join(json.dumps(n) for n in names)+'}'
        self.probe('''for _,name in ipairs('''+values+''') do
local s=game:GetService(name)
assert(s.ClassName==name,name)
assert(s==game:GetService(name) and s==game:FindService(name),name)
end
assert(not pcall(function() game:GetService("DebuggerManager") end))
''')

    def test_all_declared_service_method_names_are_callable_surfaces(self):
        rows=[]
        for cls in DUMP['Classes']:
            if 'Service' not in cls.get('Tags',[]) or cls['Name']=='DebuggerManager':continue
            names=[m['Name'] for m in cls['Members'] if m['MemberType'] in ('Function','YieldFunction')]
            rows.append('{name='+json.dumps(cls['Name'])+',methods={'+','.join(json.dumps(n) for n in names)+'}}')
        self.probe('''for _,spec in ipairs({'''+','.join(rows)+'''}) do
local service=game:GetService(spec.name)
for _,method in ipairs(spec.methods) do assert(type(service[method])=="function",spec.name..":"..method) end
end
''')

    def test_new_service_queries_do_not_create_before_getservice(self):
        self.probe('''assert(game:FindService("BackendServerStorage")==nil)
local s=game:GetService("BackendServerStorage")
assert(s==game.BackendServerStorage and s.Parent==game)
assert(s==game:FindService("BackendServerStorage"))
''')

    def test_service_validation_and_receiver(self):
        self.probe('''assert(not pcall(function() game:GetService({}) end))
assert(not pcall(function() game:GetService("NotARealService") end))
assert(not pcall(function() game:GetService("Part") end))
assert(not pcall(function() Instance.new("Folder"):GetService("Players") end))
assert(not pcall(function() Instance.new("Folder"):FindService("Players") end))
assert(not pcall(function() Instance.new("BackendServerStorage") end))
''')

    def test_unknown_callback_is_not_executed_and_result_is_not_child(self):
        log,output=self.probe('''local m=game:GetService("MessagingService")
local calls=0
assert(#m:GetChildren()==0)
local r=m:SubscribeAsync("topic",function() calls+=1 end)
assert(calls==0 and #m:GetChildren()==0)
''')
        self.assertIn('UNSUPPORTED MOCK API: MessagingService:SubscribeAsync',log)
        self.assertIn('FUNCTION BODY NOT OBSERVED:',log)
        self.assertIn(':SubscribeAsync(',output)

    def test_unknown_api_preserves_nil_and_nested_callback_arguments(self):
        self.probe('''local s=game:GetService("MessagingService")
local calls=0
s:PublishAsync("topic",{callback=function() calls+=1 end},nil)
assert(calls==0 and #s:GetChildren()==0)
''')

    def test_unknown_yield_function_is_a_method_not_a_child(self):
        self.probe('''local s=game:GetService("AppUpdateService")
assert(type(s.BeginAuthorization)=="function")
local calls=0
s:BeginAuthorization(function() calls+=1 end)
assert(calls==0 and #s:GetChildren()==0)
''')

    def test_physics_default_and_registration(self):
        self.probe('''local p=game:GetService("PhysicsService")
assert(p:GetMaxCollisionGroups()==32 and p:IsCollisionGroupRegistered("Default"))
assert(p:GetCollisionGroupId("Default")==0 and p:GetCollisionGroupName(0)=="Default")
assert(p:GetCollisionGroupName(1)=="")
assert(select("#",p:RegisterCollisionGroup("A"))==0)
assert(p:IsCollisionGroupRegistered("A") and p:GetCollisionGroupId("A")==1)
assert(p:GetCollisionGroupName(1)=="A")
''')

    def test_physics_symmetric_matrix_and_self_collision(self):
        self.probe('''local p=game:GetService("PhysicsService")
p:RegisterCollisionGroup("A");p:RegisterCollisionGroup("B")
assert(p:CollisionGroupsAreCollidable("A","B"))
p:CollisionGroupSetCollidable("A","B",false)
assert(not p:CollisionGroupsAreCollidable("A","B") and not p:CollisionGroupsAreCollidable("B","A"))
assert(p:CollisionGroupsAreCollidable("A","Default"))
p:CollisionGroupSetCollidable("A","A",false)
assert(not p:CollisionGroupsAreCollidable("A","A"))
p:CollisionGroupSetCollidable("B","A",true)
assert(p:CollisionGroupsAreCollidable("A","B"))
assert(p:CollisionGroupsAreCollidable("unknown","A"))
''')

    def test_physics_group_lists_are_copies_and_have_expected_fields(self):
        self.probe('''local p=game:GetService("PhysicsService")
p:RegisterCollisionGroup("A")
local modern=p:GetRegisteredCollisionGroups();local old=p:GetCollisionGroups()
assert(#modern==2 and modern[1].name=="Default" and modern[1].mask==-1 and modern[1].id==nil)
assert(old[1].id==0 and old[2].id==1 and old[2].name=="A")
modern[2].name="bad";old[2].mask=0
assert(p:GetRegisteredCollisionGroups()[2].name=="A" and p:GetCollisionGroups()[2].mask==-1)
''')

    def test_physics_part_assignment_and_deprecated_id_access(self):
        self.probe('''local p=game:GetService("PhysicsService")
local part=Instance.new("Part");local mesh=Instance.new("MeshPart")
assert(part.CollisionGroup=="Default" and mesh.CollisionGroup=="Default" and part.CollisionGroupId==0)
local id=p:CreateCollisionGroup("A")
p:SetPartCollisionGroup(part,"A")
assert(part.CollisionGroup=="A" and part.CollisionGroupId==id)
assert(p:CollisionGroupContainsPart("A",part) and not p:CollisionGroupContainsPart("Default",part))
mesh.CollisionGroupId=id;assert(mesh.CollisionGroup=="A")
mesh.CollisionGroupId=0;assert(mesh.CollisionGroup=="Default")
local copy=part:Clone();assert(copy.CollisionGroup=="A")
assert(not pcall(function() p:SetPartCollisionGroup(Instance.new("Folder"),"A") end))
assert(not pcall(function() p:SetPartCollisionGroup(part,"missing") end))
''')

    def test_physics_rename_keeps_matrix_but_does_not_rename_parts(self):
        self.probe('''local p=game:GetService("PhysicsService")
p:RegisterCollisionGroup("A");local id=p:GetCollisionGroupId("A")
p:CollisionGroupSetCollidable("A","Default",false)
local part=Instance.new("Part");part.CollisionGroup="A"
p:RenameCollisionGroup("A","B")
assert(not p:IsCollisionGroupRegistered("A") and p:GetCollisionGroupId("B")==id)
assert(not p:CollisionGroupsAreCollidable("B","Default"))
assert(part.CollisionGroup=="A")
p:RenameCollisionGroup("missing","ignored");assert(not p:IsCollisionGroupRegistered("ignored"))
''')

    def test_physics_unregister_resets_reused_slot(self):
        self.probe('''local p=game:GetService("PhysicsService")
local old=p:CreateCollisionGroup("A");p:RegisterCollisionGroup("B")
p:CollisionGroupSetCollidable("A","B",false)
p:UnregisterCollisionGroup("A")
assert(not p:IsCollisionGroupRegistered("A") and p:GetCollisionGroupName(old)=="")
local fresh=p:CreateCollisionGroup("C")
assert(fresh==old and p:CollisionGroupsAreCollidable("B","C"))
p:RemoveCollisionGroup("C");p:RemoveCollisionGroup("missing")
assert(not p:IsCollisionGroupRegistered("C"))
''')

    def test_physics_capacity_and_high_bit_mask(self):
        self.probe('''local p=game:GetService("PhysicsService")
for i=1,31 do p:RegisterCollisionGroup("group"..i) end
assert(#p:GetRegisteredCollisionGroups()==32 and p:GetCollisionGroupId("group31")==31)
assert(not pcall(function() p:RegisterCollisionGroup("overflow") end))
p:CollisionGroupSetCollidable("Default","group31",false)
assert(not p:CollisionGroupsAreCollidable("Default","group31"))
assert(p:GetRegisteredCollisionGroups()[1].mask==2147483647)
p:CollisionGroupSetCollidable("group31","Default",true)
assert(p:GetRegisteredCollisionGroups()[1].mask==-1)
''')

    def test_physics_invalid_updates_do_not_mutate(self):
        self.probe('''local p=game:GetService("PhysicsService")
p:RegisterCollisionGroup("A");p:RegisterCollisionGroup("B")
assert(not pcall(function() p:RegisterCollisionGroup("Default") end))
assert(not pcall(function() p:RegisterCollisionGroup("A") end))
assert(not pcall(function() p:RegisterCollisionGroup("") end))
assert(not pcall(function() p:CollisionGroupSetCollidable("A","B",nil) end))
assert(not pcall(function() p:CollisionGroupSetCollidable("A","missing",false) end))
assert(p:CollisionGroupsAreCollidable("A","B"))
assert(not pcall(function() p:RenameCollisionGroup("A","B") end))
assert(p:IsCollisionGroupRegistered("A") and p:IsCollisionGroupRegistered("B"))
assert(not pcall(function() p:UnregisterCollisionGroup("Default") end))
assert(not pcall(function() p:GetCollisionGroupId("missing") end))
assert(not pcall(function() p:GetCollisionGroupName(32) end))
assert(not pcall(function() p:GetCollisionGroupName(0.5) end))
''')


class CatalogTests(unittest.TestCase):
    def test_catalog_covers_every_declared_member_and_enum(self):
        from scripts.build_api_catalog import build_catalog
        result=build_catalog((ROOT/'main.luau').read_text(),DUMP)
        expected={(c['Name'],m['MemberType'],m['Name']) for c in DUMP['Classes'] for m in c['Members']}
        actual={(c['name'],m['kind'],m['name']) for c in result['classes'] for m in c['declared_members']}
        self.assertEqual(actual,expected)
        self.assertEqual({e['name'] for e in result['enums']},{e['Name'] for e in DUMP['Enums']})
        self.assertFalse(result['runtime_conformance_verified'])
        self.assertGreater(result['summary']['function_entries_without_name_match'],0)

    def test_catalog_reproducible_and_separates_compatibility_services(self):
        from scripts.build_api_catalog import build_catalog
        generated=build_catalog((ROOT/'main.luau').read_text(),DUMP)
        installed=json.loads((ROOT/'docs/environment_api_catalog.json').read_text())
        self.assertEqual(installed,generated)
        services={r['name']:r for r in generated['services']}
        self.assertEqual(services['BackendServerStorage']['source'],'api-dump')
        self.assertEqual(services['AuroraService']['source'],'legacy-compatibility')
        self.assertTrue(services['DebuggerManager']['get_service_blocked'])
        self.assertTrue(all(not s['runtime_behavior_verified'] for s in services.values()))

    def test_catalog_preserves_security_and_signatures_without_implementation_claims(self):
        from scripts.build_api_catalog import build_catalog
        generated=build_catalog((ROOT/'main.luau').read_text(),DUMP)
        physics=next(c for c in generated['classes'] if c['name']=='PhysicsService')
        ik=next(m for m in physics['declared_members'] if m['name']=='IkSolve')
        self.assertEqual(ik['security'],'RobloxScriptSecurity')
        self.assertEqual(ik['status'],'no-explicit-named-handler')
        self.assertEqual(ik['parameters'][0]['Name'],'part')
        self.assertIn('return_type',ik)


class ServiceRunnerStatusTests(unittest.IsolatedAsyncioTestCase):
    async def test_physics_simulation_is_partial_not_engine_verified(self):
        from bot.runner import run_job
        result=await run_job(b'''local p=game:GetService("PhysicsService")
p:RegisterCollisionGroup("A");assert(p:IsCollisionGroupRegistered("A"))
print("GROUP_PATH_OBSERVED")''',engine='envlog',timeout=15)
        self.assertFalse(result.ok)
        self.assertEqual(result.status,'an engine service used local simulation; live behavior is not verified')
        self.assertIn(b'GROUP_PATH_OBSERVED',result.output)

    async def test_engine_notice_does_not_hide_later_runtime_error(self):
        from bot.runner import run_job
        result=await run_job(b'''game:GetService("PhysicsService"):GetMaxCollisionGroups()
local missing=nil;if missing<1 then print("unreachable") end''',engine='envlog',timeout=15)
        self.assertFalse(result.ok)
        self.assertIn('script error:',result.status)

    async def test_cli_marks_engine_simulation_incomplete(self):
        with tempfile.TemporaryDirectory() as td:
            inp,out=Path(td)/'in.lua',Path(td)/'out.lua'
            inp.write_text('game:GetService("PhysicsService"):RegisterCollisionGroup("local")')
            run=await asyncio.create_subprocess_exec(
                sys.executable,str(ROOT/'router.py'),str(inp),str(out),'--envlog',
                cwd=ROOT,env={**os.environ,'CATLOG_HTTP':'off'},
                stdout=asyncio.subprocess.PIPE,stderr=asyncio.subprocess.PIPE)
            stdout,stderr=await asyncio.wait_for(run.communicate(),20)
            self.assertNotEqual(run.returncode,0,(stdout+stderr).decode())
            self.assertTrue(out.is_file())

    async def test_physics_state_is_not_shared_between_jobs(self):
        from bot.runner import run_job
        await run_job(b'game:GetService("PhysicsService"):RegisterCollisionGroup("unique")',engine='envlog',timeout=15)
        result=await run_job(b'''assert(not game:GetService("PhysicsService"):IsCollisionGroupRegistered("unique"))
print("ISOLATED_GROUPS")''',engine='envlog',timeout=15)
        self.assertIn(b'ISOLATED_GROUPS',result.output)

if __name__=='__main__':
    unittest.main()
