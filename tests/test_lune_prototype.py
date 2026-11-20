import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
from unittest.mock import patch

from tools import ci_lune_corpus

ROOT = Path(__file__).resolve().parents[1]


class LunePrototypeTests(unittest.TestCase):
    def test_corpus_container_has_no_network_or_privileges(self):
        protocol = {'version': 1, 'status': 'finished', 'events_hex': [], 'chunks_hex': [],
                    'pending_tasks': 0, 'unsupported_values': 0}
        commands = []

        def fake_run(command, **kwargs):
            commands.append(command)
            if command[1] == 'run':
                kwargs['stdout'].write(json.dumps(protocol).encode())
            return subprocess.CompletedProcess(command, 0)

        with patch.object(ci_lune_corpus.subprocess, 'run', side_effect=fake_run):
            result = ci_lune_corpus.run_in_container(Path('/opt/lune'), Path('/tmp/input.lua'), 1)
        cmd = commands[0]
        self.assertEqual(result['status'], 'finished')
        self.assertIn('--network', cmd)
        self.assertEqual(cmd[cmd.index('--network') + 1], 'none')
        self.assertIn('--read-only', cmd)
        self.assertEqual(cmd[cmd.index('--cap-drop') + 1], 'ALL')
        self.assertEqual(cmd[cmd.index('--user') + 1], '65534:65534')
        self.assertNotIn('--privileged', cmd)
        self.assertTrue(all('readonly' in cmd[i + 1] for i, arg in enumerate(cmd) if arg == '--mount'))
        self.assertEqual(commands[1][:3], ['docker', 'rm', '-f'])

    def test_real_lune_driver_when_available(self):
        binary = os.environ.get('TEST_LUNE') or shutil.which('lune')
        if not binary:
            self.skipTest('Lune CLI not installed; real driver is unverified')
        source = '''local part = Instance.new('Part')
assert(part:IsA('BasePart') and part:IsA('Instance'))
assert(typeof(part.Size) == 'Vector3')
assert(not pcall(function() part.Size = 'bad' end))
assert(not pcall(function() part.DefinitelyNotARealProperty = 5 end))
assert(not pcall(function() part.Anchored = 123 end))
assert(not pcall(function() part.Material = Enum.PartType.Block end))
part.Material = Enum.Material.Plastic
part.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.3, 0.5)
assert(typeof(part.CustomPhysicalProperties) == 'PhysicalProperties')
part.CustomPhysicalProperties = nil
assert(part.CustomPhysicalProperties == nil)
part.Size = Vector3.new(2, 3, 4)
assert(typeof(part.Size) == 'Vector3')
local clonedPart = part:Clone()
clonedPart.Position = Vector3.new(7, 8, 9)
assert((clonedPart.CFrame.Position - clonedPart.Position).Magnitude < 0.001)
assert((part.Position - clonedPart.Position).Magnitude > 0.001)
local clonedHumanoid = Instance.new('Humanoid'):Clone()
clonedHumanoid.MaxHealth = 25
clonedHumanoid.Health = 80
assert(clonedHumanoid.Health == 25)
local frameChanged, positionChanged = 0, 0
part:GetPropertyChangedSignal('CFrame'):Connect(function() frameChanged += 1 end)
part:GetPropertyChangedSignal('Position'):Connect(function() positionChanged += 1 end)
part.Position = Vector3.new(10, 20, 30)
assert((part.CFrame.Position - part.Position).Magnitude < 0.001)
part.CFrame = CFrame.new(4, 5, 6) * CFrame.Angles(0, 1, 0)
assert((part.Position - Vector3.new(4, 5, 6)).Magnitude < 0.001)
assert(frameChanged == 2 and positionChanged == 2)
local rotation = part.CFrame.Rotation
part.Position = Vector3.new(3, 2, 1)
assert(part.CFrame.Rotation == rotation)
assert(game:GetService('RunService'):IsClient())
assert(typeof(Rect.new(0, 0, 2, 3)) == 'Rect')
assert(typeof(NumberSequence.new(0.5)) == 'NumberSequence')
local model = Instance.new('Model')
local added = 0
model.DescendantAdded:Connect(function() added += 1 end)
local folder = Instance.new('Folder', model)
assert(added == 1)
task.delay(0.05, function() local child = Instance.new('Folder'); child.Name = 'Future'; child.Parent = folder end)
assert(folder:WaitForChild('Future', 1) == folder.Future)
assert(folder:WaitForChild('Missing', 0.05) == nil)
assert(not pcall(function() model.PrimaryPart = folder end))
local part2 = Instance.new('Part', folder)
model.PrimaryPart = part2
assert(part2:FindFirstAncestorWhichIsA('PVInstance') == model)
part2.Size = Vector3.new(4, 2, 6)
part2.CFrame = CFrame.new(10, 5, 2) * CFrame.Angles(0, math.pi / 2, 0)
local box, boxSize = model:GetBoundingBox()
assert((box.Position - part2.Position).Magnitude < 0.001)
assert((boxSize - part2.Size).Magnitude < 0.001)
model.PrimaryPart = nil
box, boxSize = model:GetBoundingBox()
assert((boxSize - Vector3.new(6, 2, 4)).Magnitude < 0.001)
local other = Instance.new('Part', model)
other.Size = Vector3.new(2, 2, 2)
other.Position = Vector3.new(20, 5, 2)
box, boxSize = model:GetBoundingBox()
assert((box.Position - Vector3.new(14, 5, 2)).Magnitude < 0.001)
assert((boxSize - Vector3.new(14, 2, 4)).Magnitude < 0.001)
assert(part.GetBoundingBox == nil)
local firstBefore = part2.CFrame
local otherBefore = other.CFrame
local pivotBefore = model:GetPivot()
local target = CFrame.new(-5, 6, 7) * CFrame.Angles(0, 0.5, 0)
model:PivotTo(target)
local delta = target * pivotBefore:Inverse()
assert((part2.Position - (delta * firstBefore).Position).Magnitude < 0.001)
assert((other.Position - (delta * otherBefore).Position).Magnitude < 0.001)
assert((model:GetPivot().Position - target.Position).Magnitude < 0.001)
model:TranslateBy(Vector3.new(1, 2, 3))
assert((model:GetPivot().Position - (target.Position + Vector3.new(1, 2, 3))).Magnitude < 0.001)
assert((model:GetExtentsSize() - select(2, model:GetBoundingBox())).Magnitude < 0.001)
local scaleModel = Instance.new('Model')
local scalePart = Instance.new('Part', scaleModel)
scalePart.Size = Vector3.new(2, 4, 6)
scalePart.CFrame = CFrame.new(10, 20, 30) * CFrame.Angles(0, 0.3, 0)
scaleModel.PrimaryPart = scalePart
local scaleOther = Instance.new('Part', scaleModel)
scaleOther.Size = Vector3.new(1, 1, 1)
scaleOther.Position = Vector3.new(14, 20, 30)
local initialFrame = scalePart.CFrame
assert(scaleModel:GetScale() == 1)
scaleModel:ScaleTo(2)
assert(scaleModel:GetScale() == 2 and (scalePart.Size - Vector3.new(4, 8, 12)).Magnitude < 0.001)
assert((scalePart.Position - initialFrame.Position).Magnitude < 0.001)
assert((scaleOther.Position - Vector3.new(18, 20, 30)).Magnitude < 0.001)
assert((scaleOther.Size - Vector3.new(2, 2, 2)).Magnitude < 0.001)
assert(scaleModel:Clone():GetScale() == 2)
scaleModel:ScaleTo(1)
assert((scalePart.Size - Vector3.new(2, 4, 6)).Magnitude < 0.001)
assert((scaleOther.Position - Vector3.new(14, 20, 30)).Magnitude < 0.001)
assert(not pcall(function() scaleModel:ScaleTo(0) end))
local attachment = Instance.new('Attachment', scalePart)
assert(not pcall(function() scaleModel:ScaleTo(3) end))
assert(scaleModel:GetScale() == 1 and (scalePart.Size - Vector3.new(2, 4, 6)).Magnitude < 0.001)
attachment:Destroy()
local anchor = Instance.new('Part')
anchor.CFrame = CFrame.new(10, 2, 3) * CFrame.Angles(0, math.pi / 2, 0)
local mount = Instance.new('Attachment', anchor)
mount.Position = Vector3.new(1, 2, 3)
assert((mount.WorldPosition - anchor.CFrame:PointToWorldSpace(mount.Position)).Magnitude < 0.001)
assert((mount.Axis - mount.CFrame.XVector).Magnitude < 0.001)
assert((mount.WorldSecondaryAxis - mount.WorldCFrame.YVector).Magnitude < 0.001)
mount.Orientation = Vector3.new(10, 20, 30)
assert((mount.Orientation - Vector3.new(10, 20, 30)).Magnitude < 0.01)
local targetFrame = CFrame.new(20, 30, 40) * CFrame.Angles(0.1, 0.2, 0.3)
mount.WorldCFrame = targetFrame
assert((mount.WorldPosition - targetFrame.Position).Magnitude < 0.001)
assert((mount.CFrame.Position - anchor.CFrame:PointToObjectSpace(targetFrame.Position)).Magnitude < 0.001)
mount.WorldPosition = Vector3.new(-5, 6, 7)
assert((mount.WorldPosition - Vector3.new(-5, 6, 7)).Magnitude < 0.001)
mount.WorldOrientation = Vector3.new(-15, 25, 35)
assert((mount.WorldOrientation - Vector3.new(-15, 25, 35)).Magnitude < 0.01)
local copiedMount = mount:Clone()
assert((copiedMount.CFrame.Position - mount.CFrame.Position).Magnitude < 0.001)
local nested = Instance.new('Attachment', mount)
nested.Position = Vector3.new(1, 0, 0)
assert((nested.WorldPosition - mount.WorldCFrame:PointToWorldSpace(nested.Position)).Magnitude < 0.001)
anchor.Position = Vector3.new(100, 0, 0)
assert((nested.WorldPosition - mount.WorldCFrame:PointToWorldSpace(nested.Position)).Magnitude < 0.001)
assert(not pcall(function() mount.Axis = Vector3.new(0, 1, 0) end))
assert(not pcall(function() mount.WorldPosition = 'bad' end))
local terrain = workspace.Terrain
assert(terrain:IsA('Terrain') and terrain.Parent == workspace and workspace.Terrain == terrain)
assert(not pcall(function() workspace.Terrain = nil end))
assert(not pcall(Instance.new, 'Terrain'))
local gui = Instance.new('ScreenGui')
local parentFrame = Instance.new('Frame', gui)
parentFrame.Size = UDim2.fromOffset(200, 100)
parentFrame.Position = UDim2.fromOffset(30, 40)
local nestedFrame = Instance.new('Frame', parentFrame)
nestedFrame.Size = UDim2.new(0.5, 10, 0.5, 0)
nestedFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
nestedFrame.AnchorPoint = Vector2.new(0.5, 0.5)
assert((parentFrame.AbsoluteSize - Vector2.new(200, 100)).Magnitude < 0.001)
assert((nestedFrame.AbsoluteSize - Vector2.new(110, 50)).Magnitude < 0.001)
assert((nestedFrame.AbsolutePosition - Vector2.new(75, 65)).Magnitude < 0.001)
assert(not pcall(function() nestedFrame.AbsoluteSize = Vector2.new(5, 5) end))
local camera = workspace.CurrentCamera
assert(camera and camera.Parent == workspace and workspace.CurrentCamera == camera)
camera.CFrame = CFrame.new(3, 4, 5) * CFrame.Angles(0.1, 0.2, 0.3)
assert(camera:GetRenderCFrame() == camera.CFrame and part.GetRenderCFrame == nil)
assert(camera.NearPlaneZ < 0 and not pcall(function() camera.NearPlaneZ = 1 end))
assert(typeof(camera.ViewportSize) == 'Vector2' and camera.ViewportSize.Y > 0)
camera.CFrame = CFrame.new()
camera.FieldOfView = 70
local midpoint = camera.ViewportSize / 2
local projected, visible = camera:WorldToViewportPoint(Vector3.new(0, 0, -10))
assert(visible and (Vector2.new(projected.X, projected.Y) - midpoint).Magnitude < 0.001 and projected.Z == 10)
local _, behind = camera:WorldToScreenPoint(Vector3.new(0, 0, 10))
assert(not behind)
local ray = camera:ViewportPointToRay(midpoint.X, midpoint.Y)
assert(typeof(ray) == 'Ray' and (ray.Direction - Vector3.new(0, 0, -1)).Magnitude < 0.001)
camera.FieldOfView = 400
assert(camera.FieldOfView == 120)
camera.FieldOfView = -10
assert(camera.FieldOfView == 1)
assert(not pcall(function() workspace.CurrentCamera = part end))
local spatialFolder = Instance.new('Folder', workspace)
local spatialPart = Instance.new('Part', spatialFolder)
spatialPart.Size = Vector3.new(4, 2, 6)
spatialPart.CFrame = CFrame.new(500, 0, 0) * CFrame.Angles(0, math.pi / 2, 0)
local hit = workspace:Raycast(Vector3.new(500, 10, 0), Vector3.new(0, -20, 0))
assert(typeof(hit) == 'RaycastResult' and hit.Instance == spatialPart)
assert(math.abs(hit.Distance - 9) < 0.001 and (hit.Normal - Vector3.new(0, 1, 0)).Magnitude < 0.001)
assert(not pcall(function() hit.Distance = 10 end))
assert(workspace:Raycast(Vector3.new(500, 10, 0), Vector3.zero) == nil)
local rayParams = RaycastParams.new()
assert(typeof(rayParams) == 'RaycastParams')
rayParams.FilterDescendantsInstances = {spatialFolder}
assert(workspace:Raycast(Vector3.new(500, 10, 0), Vector3.new(0, -20, 0), rayParams) == nil)
rayParams.FilterType = Enum.RaycastFilterType.Include
assert(workspace:Raycast(Vector3.new(500, 10, 0), Vector3.new(0, -20, 0), rayParams).Instance == spatialPart)
local copy = rayParams.FilterDescendantsInstances
copy[1] = workspace
assert(rayParams.FilterDescendantsInstances[1] == spatialFolder)
assert(not pcall(function() rayParams.FilterType = Enum.Material.Plastic end))
assert(not pcall(function() workspace:Raycast(Vector3.zero, Vector3.new(1, 0, 0), OverlapParams.new()) end))
rayParams.CollisionGroup = 'not-supported'
assert(not pcall(function() workspace:Raycast(Vector3.zero, Vector3.new(1, 0, 0), rayParams) end))
rayParams.CollisionGroup = 'Default'
spatialPart.CanCollide = false
spatialPart.CanQuery = false
assert(workspace:Raycast(Vector3.new(500, 10, 0), Vector3.new(0, -20, 0), rayParams) == nil)
spatialPart.CanQuery = true
spatialPart.CanCollide = true
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include
overlap.FilterDescendantsInstances = {spatialFolder}
local inside = workspace:GetPartBoundsInBox(CFrame.new(500, 0, 0), Vector3.new(1, 1, 1), overlap)
assert(#inside == 1 and inside[1] == spatialPart)
assert(#workspace:GetPartBoundsInBox(CFrame.new(510, 0, 0), Vector3.new(1, 1, 1), overlap) == 0)
assert(#workspace:GetPartBoundsInRadius(Vector3.new(500, 0, 0), 0.1, overlap) == 1)
assert(#workspace:GetPartBoundsInRadius(Vector3.new(510, 0, 0), 1, overlap) == 0)
assert(not pcall(function() workspace:GetPartBoundsInRadius(Vector3.zero, -1) end))
local queryPart = Instance.new('Part')
queryPart.Size = Vector3.new(1, 1, 1)
queryPart.Position = Vector3.new(500, 0, 0)
assert(workspace:GetPartsInPart(queryPart, overlap)[1] == spatialPart)
queryPart.Position = Vector3.new(510, 0, 0)
assert(#workspace:GetPartsInPart(queryPart, overlap) == 0)
queryPart:Destroy()
spatialFolder:Destroy()
local button = Instance.new('TextButton')
assert(button:IsA('GuiButton'))
assert(typeof(button.MouseButton1Click) == 'RBXScriptSignal')
assert(button.MouseButton1Click == button.MouseButton1Click)
local inputConnection = button.MouseButton1Click:Connect(function() error('no input was injected') end)
assert(inputConnection.Connected)
assert(not pcall(function() button.MouseButton1Click = 3 end))
inputConnection:Disconnect()
assert(not inputConnection.Connected)
assert(Instance.new('Frame').MouseButton1Click == nil)
local remote = Instance.new('RemoteEvent')
assert(typeof(remote.OnClientEvent) == 'RBXScriptSignal' and typeof(remote.OnServerEvent) == 'RBXScriptSignal')
assert(remote.OnClientEvent ~= remote.OnServerEvent)
local remoteConnection = remote.OnClientEvent:Connect(function() error('network is disabled') end)
remote:FireServer('record only')
assert(remoteConnection.Connected)
remote:Destroy()
assert(not remoteConnection.Connected)
local assembly = Instance.new('Folder', workspace)
local jointA = Instance.new('Part', assembly)
local jointB = Instance.new('Part', assembly)
local jointC = Instance.new('Part', assembly)
assert(jointA.Material == Enum.Material.Plastic and jointA:GetMass() > 0)
jointA.Size = Vector3.new(2, 3, 4)
jointA.Material = Enum.Material.Wood
local woodDensity = PhysicalProperties.new(Enum.Material.Wood).Density
assert(math.abs(jointA:GetMass() - 24 * woodDensity) < 0.001)
jointA.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.3, 0.5)
assert(math.abs(jointA:GetMass() - 24 * 0.7) < 0.001)
jointA.Shape = Enum.PartType.Ball
assert(math.abs(jointA:GetMass() - 24 * 0.7 * math.pi / 6) < 0.001)
jointA.Shape = Enum.PartType.Cylinder
assert(math.abs(jointA:GetMass() - 24 * 0.7 * math.pi / 4) < 0.001)
local weld1 = Instance.new('Weld', assembly)
weld1.Part0, weld1.Part1 = jointA, jointB
local weld2 = Instance.new('Weld', assembly)
weld2.Part0, weld2.Part1 = jointB, jointC
assert(not pcall(function() weld1.Part0 = assembly end))
assert(#jointA:GetJoints() == 1 and jointA:GetJoints()[1] == weld1)
assert(#jointA:GetConnectedParts() == 1 and jointA:GetConnectedParts()[1] == jointB)
local recursive = jointA:GetConnectedParts(true)
assert(#recursive == 2 and table.find(recursive, jointB) and table.find(recursive, jointC))
weld2.Part1 = nil
assert(#jointA:GetConnectedParts(true) == 1)
weld1:Destroy()
assert(#jointA:GetConnectedParts(true) == 0)
local constraint = Instance.new('WeldConstraint', assembly)
constraint.Part0, constraint.Part1 = jointA, jointC
assert(jointA:GetConnectedParts()[1] == jointC)
constraint.Enabled = false
assert(#jointA:GetConnectedParts() == 0)
constraint.Enabled = true
jointC.Parent = nil
assert(#jointA:GetConnectedParts() == 0)
assert(Instance.new('Folder').GetConnectedParts == nil)
assembly:Destroy()
local attributeOwner = Instance.new('Folder')
local attrValue = Vector3.new(1, 2, 3)
attributeOwner:SetAttribute('example.name-1', attrValue)
assert(attributeOwner:GetAttribute('example.name-1') == attrValue)
assert(not pcall(function() attributeOwner:SetAttribute('invalid key', 5) end))
assert(not pcall(function() attributeOwner:SetAttribute('RBXReserved', 5) end))
assert(not pcall(function() attributeOwner:SetAttribute('table', {}) end))
assert(not pcall(function() attributeOwner:SetAttribute('instance', part) end))
assert(attributeOwner:GetAttribute('table') == nil)
local root = Instance.new('Folder')
local firstChild = Instance.new('Folder', root)
local nested = Instance.new('Part', firstChild)
local secondChild = Instance.new('Folder', root)
local removed = 0
root.ChildRemoved:Connect(function() removed += 1 end)
root:ClearAllChildren()
assert(#root:GetChildren() == 0 and removed == 2)
assert(firstChild.Parent == nil and nested.Parent == nil and secondChild.Parent == nil)
assert(not pcall(function() nested.Parent = root end))
assert(root.Parent == nil)
local image = Instance.new('ImageLabel')
image.ImageTransparency = 2
assert(image.ImageTransparency == 1)
image.ImageTransparency = -1
assert(image.ImageTransparency == 0)
local doomed = Instance.new('Part', workspace)
game:GetService('Debris'):AddItem(doomed, 0.1)
task.wait(0.2)
assert(doomed.Parent == nil and not pcall(function() doomed.Parent = workspace end))
local lighting = game:GetService('Lighting')
lighting:SetMinutesAfterMidnight(720)
assert(lighting.ClockTime == 12 and lighting:GetMinutesAfterMidnight() == 720)
lighting.ClockTime = 25
assert(lighting.ClockTime == 1)
local http = game:GetService('HttpService')
local decoded = http:JSONDecode(http:JSONEncode({text='hello', value=17, flag=true}))
assert(decoded.text == 'hello' and decoded.value == 17 and decoded.flag)
assert(not pcall(function() http:JSONDecode('not json') end))
assert(http:UrlEncode('hello world/?a=é') == 'hello%20world%2F%3Fa%3D%C3%A9')
assert(http:UrlEncode('abc-._~') == 'abc-._~')
assert(not pcall(function() http:UrlEncode(10) end))
assert(part.JSONEncode == nil and part.UrlEncode == nil)
local players = game:GetService('Players')
local localPlayer = players.LocalPlayer
localPlayer.UserId = 12345
assert(players:GetPlayerByUserId(12345) == localPlayer)
assert(players:GetPlayerByUserId(-987654) == nil)
local character = Instance.new('Model')
localPlayer.Character = character
assert(players:GetPlayerFromCharacter(character) == localPlayer)
assert(players:GetPlayerFromCharacter(Instance.new('Model')) == nil)
assert(not pcall(function() players:GetPlayerFromCharacter(part) end))
local collection = game:GetService('CollectionService')
collection:AddTag(part2, 'test')
assert(part2:HasTag('test') and collection:HasTag(part2, 'test'))
local tagged_added, tagged_removed = 0, 0
collection:GetInstanceAddedSignal('test'):Connect(function(obj) if obj == part2 then tagged_added += 1 end end)
collection:GetInstanceRemovedSignal('test'):Connect(function(obj) if obj == part2 then tagged_removed += 1 end end)
model.Parent = workspace
assert(tagged_added == 1 and table.find(collection:GetTagged('test'), part2))
model.Parent = nil
assert(tagged_removed == 1 and not table.find(collection:GetTagged('test'), part2))
local attribute
part2.AttributeChanged:Connect(function(name) attribute = name end)
part2:SetAttribute('x', 1)
assert(attribute == 'x')
local humanoid = Instance.new('Humanoid', model)
local observed_health
humanoid.HealthChanged:Connect(function(value) observed_health = value end)
humanoid:TakeDamage(25)
assert(humanoid.Health == 75 and observed_health == 75)
local oldState = humanoid:GetState()
local previousState, currentState
humanoid.StateChanged:Connect(function(old, new) previousState, currentState = old, new end)
humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
assert(previousState == oldState and currentState == Enum.HumanoidStateType.Jumping)
assert(humanoid:GetState() == currentState)
assert(not pcall(function() humanoid:ChangeState(Enum.Material.Plastic) end))
assert(humanoid:Clone():GetState() == currentState)
assert(humanoid:GetStateEnabled(Enum.HumanoidStateType.Jumping))
humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
assert(not humanoid:GetStateEnabled(Enum.HumanoidStateType.Jumping))
assert(humanoid:Clone():GetStateEnabled(Enum.HumanoidStateType.Jumping) == false)
humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
assert(humanoid:GetStateEnabled(Enum.HumanoidStateType.Jumping))
assert(not pcall(function() humanoid:SetStateEnabled(Enum.Material.Plastic, false) end))
assert(not pcall(function() humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, 1) end))
local shield = Instance.new('ForceField', model)
humanoid:TakeDamage(5)
assert(humanoid.Health == 75)
shield:Destroy()
local intvalue = Instance.new('IntValue')
intvalue.Value = 3.7
assert(intvalue.Value == 3)
local reference = Instance.new('ObjectValue')
assert(not pcall(function() reference.Value = 'invalid' end))
reference.Value = part
assert(reference.Value == part)
local bindable = Instance.new('BindableFunction')
bindable.OnInvoke = function(a, b) return a + b, a * b end
local sum, product = bindable:Invoke(6, 7)
assert(sum == 13 and product == 42)
local wrapped_done = false
coroutine.wrap(function() task.wait(0.05); wrapped_done = true end)()
local fired = false
task.delay(0.05, function() fired = true end)
task.wait(0.1)
assert(fired and wrapped_done)
shared = 17
assert(getfenv().shared == 17 and _G.shared == 17)
assert(loadstring('assert(shared == 17); shared = 18'))()
assert(shared == 18)
print('lune smoke')
'''
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / 'smoke.luau'
            path.write_text(source, encoding='utf-8')
            proc = subprocess.run([binary, 'run', str(ROOT / 'lune_envlogger/run.luau'), str(path)],
                                  cwd=ROOT, capture_output=True, timeout=20)
        self.assertEqual(proc.returncode, 0, proc.stderr.decode('utf-8', 'replace'))
        result = json.loads(proc.stdout)
        self.assertEqual(result['status'], 'finished', bytes.fromhex(result['error_hex']).decode('utf-8', 'replace'))
        self.assertIn('print("lune smoke")', [bytes.fromhex(v).decode() for v in result['events_hex']])

    def test_real_lune_tweens_when_available(self):
        binary = os.environ.get('TEST_LUNE') or shutil.which('lune')
        if not binary:
            self.skipTest('Lune CLI not installed')
        source = '''
local service = game:GetService('TweenService')
local info = TweenInfo.new(0.2, Enum.EasingStyle.Linear, Enum.EasingDirection.In)
assert(typeof(info) == 'TweenInfo' and info.Time == 0.2 and info.RepeatCount == 0)
assert(not pcall(function() info.Time = 5 end))
assert(not pcall(function() TweenInfo.new(-1) end))
assert(not pcall(function() TweenInfo.new(1, Enum.Material.Plastic) end))
assert(not pcall(function() TweenInfo.new(1, false) end))
assert(math.abs(service:GetValue(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In) - 0.25) < 0.001)
assert(math.abs(service:GetValue(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out) - 0.75) < 0.001)
local current, speed = 0, 0
for _ = 1, 240 do
    local nextValue, nextSpeed = service:SmoothDamp(current, 10, speed, 0.2, math.huge, 1/60)
    assert(nextValue >= current and nextValue <= 10)
    current, speed = nextValue, nextSpeed
end
assert(math.abs(current - 10) < 0.01)
local capped = service:SmoothDamp(0, 10, 0, 0.2, 1, 1)
assert(capped > 0 and capped <= 1)
local vectorValue, vectorVelocity = service:SmoothDamp(Vector3.zero, Vector3.new(10, 0, 0), Vector3.zero, 0.2, math.huge, 1/60)
assert(vectorValue.X > 0 and vectorValue.X < 10 and vectorVelocity.X > 0)
local untouched, untouchedVelocity = service:SmoothDamp(1, 10, 2, 1, 10, 0)
assert(untouched == 1 and untouchedVelocity == 2)
assert(not pcall(function() service:SmoothDamp(0, 1, 'bad', 0.2) end))
assert(not pcall(function() service:SmoothDamp(0, 1, 0, 0.2, -1) end))
local holder = Instance.new('NumberValue')
holder.Value = 0
local tw = service:Create(holder, info, {Value=100})
assert(typeof(tw) == 'Instance' and tw:IsA('TweenBase') and tw.TweenInfo == info)
assert(not pcall(function() tw.PlaybackState = Enum.PlaybackState.Completed end))
assert(not pcall(function() service:Create(holder, info, {Value='wrong'}) end))
assert(not pcall(function() service:Create(workspace.CurrentCamera, info, {NearPlaneZ=5}) end))
local vectorPart = Instance.new('Part')
local vectorTween = service:Create(vectorPart, TweenInfo.new(0.1, Enum.EasingStyle.Linear),
    {Position=Vector3.new(10, 4, 2)})
vectorTween:Play(); task.wait(0.2)
assert((vectorPart.Position - Vector3.new(10, 4, 2)).Magnitude < 0.001)
assert((vectorPart.CFrame.Position - vectorPart.Position).Magnitude < 0.001)
local completed
local changes = 0
tw.Completed:Connect(function(state) completed = state end)
tw:GetPropertyChangedSignal('PlaybackState'):Connect(function() changes += 1 end)
tw:Play()
task.wait(0.1)
assert(holder.Value > 0 and holder.Value < 100)
tw:Pause()
local paused = holder.Value
task.wait(0.2)
assert(holder.Value == paused and tw.PlaybackState == Enum.PlaybackState.Paused)
tw:Play()
task.wait(0.2)
assert(math.abs(holder.Value - 100) < 0.001 and tw.PlaybackState == Enum.PlaybackState.Completed)
assert(completed == Enum.PlaybackState.Completed and changes >= 3)
local cancel = service:Create(holder, TweenInfo.new(5, Enum.EasingStyle.Linear), {Value=0})
local result
cancel.Completed:Connect(function(state) result = state end)
cancel:Play()
task.wait(0.1)
cancel:Cancel()
local stopped = holder.Value
task.wait(0.1)
assert(holder.Value == stopped and result == Enum.PlaybackState.Cancelled)
local repeatTween = service:Create(holder, TweenInfo.new(0.1, Enum.EasingStyle.Linear,
    Enum.EasingDirection.In, 1, true), {Value=50})
local before = holder.Value
repeatTween:Play()
task.wait(0.5)
assert(repeatTween.PlaybackState == Enum.PlaybackState.Completed and math.abs(holder.Value-before) < 0.001)
local first = service:Create(holder, TweenInfo.new(1, Enum.EasingStyle.Linear), {Value=25})
local second = service:Create(holder, TweenInfo.new(0.1, Enum.EasingStyle.Linear), {Value=75})
first:Play(); task.wait(); second:Play()
assert(first.PlaybackState == Enum.PlaybackState.Cancelled)
task.wait(0.2)
assert(math.abs(holder.Value-75) < 0.001)
local endless = service:Create(holder, TweenInfo.new(0, Enum.EasingStyle.Linear,
    Enum.EasingDirection.In, -1), {Value=1})
endless:Play(); task.wait(); endless:Cancel()
assert(endless.PlaybackState == Enum.PlaybackState.Cancelled)
print('tween regression passed')
'''
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / 'tweens.luau'
            path.write_text(source, encoding='utf-8')
            proc = subprocess.run([binary, 'run', str(ROOT / 'lune_envlogger/run.luau'), str(path)],
                                  cwd=ROOT, capture_output=True, timeout=20)
        self.assertEqual(proc.returncode, 0, proc.stderr.decode('utf-8', 'replace'))
        result = json.loads(proc.stdout)
        self.assertEqual(result['status'], 'finished', bytes.fromhex(result['error_hex']).decode('utf-8', 'replace'))
        self.assertEqual(result['callback_errors'], 0)
        self.assertEqual(result['pending_tasks'], 0)
        self.assertIn('print("tween regression passed")', [bytes.fromhex(v).decode() for v in result['events_hex']])

    def test_portable_core_contract(self):
        binary = Path(os.environ.get('TEST_LUAU', ROOT / '.luau-local' / 'luau'))
        if not binary.is_file():
            self.skipTest('Luau CLI not installed; see lune_envlogger/README.md')
        result = subprocess.run([str(binary), str(ROOT / 'lune_envlogger/spec.luau')],
                                capture_output=True, text=True, timeout=15)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('core tests passed', result.stdout)

    def test_driver_compiles_when_luau_available(self):
        compiler = ROOT / '.luau-local' / 'luau-compile'
        if not compiler.is_file():
            self.skipTest('Luau compiler not installed')
        for file in ('logger.luau', 'spatial.luau', 'tween.luau', 'joints.luau', 'run.luau'):
            result = subprocess.run([str(compiler), str(ROOT / 'lune_envlogger' / file)],
                                    capture_output=True, timeout=15)
            self.assertEqual(result.returncode, 0, result.stderr.decode('utf-8', 'replace'))
