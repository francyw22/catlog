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
assert(part.JSONEncode == nil)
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
        for file in ('logger.luau', 'spatial.luau', 'run.luau'):
            result = subprocess.run([str(compiler), str(ROOT / 'lune_envlogger' / file)],
                                    capture_output=True, timeout=15)
            self.assertEqual(result.returncode, 0, result.stderr.decode('utf-8', 'replace'))
