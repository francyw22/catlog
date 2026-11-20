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
local runService = game:GetService('RunService')
assert(runService:IsClient() and runService:IsRunning() and not runService:IsStudio())
assert(not runService:IsRunMode() and not runService:IsResimulating())
local teams = game:GetService('Teams')
local team = Instance.new('Team', teams)
local otherChild = Instance.new('Folder', teams)
assert(#teams:GetTeams() == 1 and teams:GetTeams()[1] == team)
team.Parent = nil
assert(#teams:GetTeams() == 0)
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
local constraint = Instance.new('BallSocketConstraint', anchor)
constraint.Attachment0, constraint.Attachment1 = mount, nested
local snapshot = mount:GetConstraints()
assert(#snapshot == 1 and snapshot[1] == constraint and nested:GetConstraints()[1] == constraint)
constraint.Attachment0 = nil
assert(#mount:GetConstraints() == 0 and #snapshot == 1)
assert(not pcall(function() constraint.Attachment0 = anchor end))
constraint:Destroy()
assert(#nested:GetConstraints() == 0)
nested.Position = Vector3.new(1, 0, 0)
assert((nested.WorldPosition - mount.WorldCFrame:PointToWorldSpace(nested.Position)).Magnitude < 0.001)
anchor.Position = Vector3.new(100, 0, 0)
assert((nested.WorldPosition - mount.WorldCFrame:PointToWorldSpace(nested.Position)).Magnitude < 0.001)
assert(not pcall(function() mount.Axis = Vector3.new(0, 1, 0) end))
assert(not pcall(function() mount.WorldPosition = 'bad' end))
local curve = Instance.new('RotationCurve')
assert(curve:GetValueAtTime(0) == CFrame.new())
local linear = Enum.KeyInterpolationMode.Linear
local key0 = RotationCurveKey.new(0, CFrame.new(3, 4, 5), linear)
local key1 = RotationCurveKey.new(1, CFrame.Angles(0, math.pi, 0), linear)
assert(typeof(key0) == 'RotationCurveKey' and key0.Value.Position == Vector3.zero)
local inserted = curve:InsertKey(key1)
assert(inserted[1] and inserted[2] == 1)
inserted = curve:InsertKey(key0)
assert(inserted[1] and inserted[2] == 1)
key0.Time = 5
assert(curve:GetKeyAtIndex(1).Time == 0)
local copyKey = curve:GetKeys()[1]
copyKey.Time = 10
assert(curve:GetKeyAtIndex(1).Time == 0)
local mid = curve:GetValueAtTime(0.5)
assert(math.abs(mid.LookVector.X) > 0.99 and mid.Position == Vector3.zero)
assert(curve:GetKeyIndicesAtTime(0.5)[1] == 1 and curve:GetKeyIndicesAtTime(0.5)[2] == 2)
local clonedCurve = curve:Clone()
assert(#clonedCurve:GetKeys() == 2)
assert(curve:RemoveKeyAtIndex(2) == 1 and #curve:GetKeys() == 1)
assert(#clonedCurve:GetKeys() == 2)
local constant = RotationCurveKey.new(0, CFrame.new(), Enum.KeyInterpolationMode.Constant)
assert(not pcall(function() constant.RightTangent = 3 end))
assert(clonedCurve:SetKeys({key1, constant, key1}) == 2)
assert(clonedCurve:GetValueAtTime(0.5) == CFrame.new())
local cubic = RotationCurveKey.new(0, CFrame.new())
cubic.RightTangent = 2
cubic.Interpolation = linear
assert(cubic.RightTangent == nil)
cubic.Interpolation = Enum.KeyInterpolationMode.Cubic
clonedCurve:SetKeys({cubic, key1})
assert(not pcall(function() clonedCurve:GetValueAtTime(0.5) end))
assert(not pcall(function() curve:InsertKey('bad') end))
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
camera.CameraType = Enum.CameraType.Scriptable
camera:SetRoll(0.5)
assert(camera:GetRoll() == 0.5)
assert(camera:GetRenderCFrame() == camera.CFrame * CFrame.Angles(0, 0, 0.5))
assert(camera:Clone():GetRoll() == 0.5)
camera.CameraType = Enum.CameraType.Custom
assert(camera:GetRoll() == 0 and camera:GetRenderCFrame() == camera.CFrame)
assert(not pcall(function() camera:SetRoll(1) end))
assert(camera.NearPlaneZ < 0 and not pcall(function() camera.NearPlaneZ = 1 end))
assert(typeof(camera.ViewportSize) == 'Vector2' and camera.ViewportSize.Y > 0)
camera.CFrame = CFrame.new()
camera.FieldOfView = 70
local aspect = camera.ViewportSize.X / camera.ViewportSize.Y
local expectedDiagonal = math.deg(2 * math.atan(math.tan(math.rad(70) / 2) * math.sqrt(1 + aspect * aspect)))
assert(math.abs(camera.DiagonalFieldOfView - expectedDiagonal) < 0.001)
assert(camera.MaxAxisFieldOfView > camera.FieldOfView)
camera.MaxAxisFieldOfView = 80
assert(math.abs(camera.MaxAxisFieldOfView - 80) < 0.001)
camera.DiagonalFieldOfView = 90
assert(math.abs(camera.DiagonalFieldOfView - 90) < 0.001)
assert(not pcall(function() camera.DiagonalFieldOfView = 'bad' end))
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
local oldGravity = workspace.Gravity
workspace.Gravity = 10
local fall = Instance.new('Part', workspace)
fall.CanCollide = false
fall.Position = Vector3.new(1000, 100, 0)
fall.AssemblyLinearVelocity = Vector3.new(2, 0, 0)
assert(fall.Velocity == fall.AssemblyLinearVelocity)
fall.AssemblyAngularVelocity = Vector3.new(0, 0, math.pi / 2)
assert(fall.RotVelocity == fall.AssemblyAngularVelocity)
local positionChanges = 0
fall:GetPropertyChangedSignal('Position'):Connect(function() positionChanges += 1 end)
local fixed = Instance.new('Part', workspace)
fixed.Anchored = true
fixed.CanCollide = false
fixed.Position = Vector3.new(1010, 100, 0)
local collide = Instance.new('Part', workspace)
collide.CanCollide = true
collide.Position = Vector3.new(1020, 100, 0)
local joined = Instance.new('Part', workspace)
joined.CanCollide = false
joined.Position = Vector3.new(1030, 100, 0)
local connection = Instance.new('WeldConstraint', joined)
connection.Part0, connection.Part1 = joined, fixed
task.wait(0.2)
assert((fall.Position - Vector3.new(1000.4, 99.8, 0)).Magnitude < 0.001)
assert((fall.AssemblyLinearVelocity - Vector3.new(2, -2, 0)).Magnitude < 0.001)
assert((fall.CFrame.RightVector - Vector3.new(math.cos(math.pi / 10), math.sin(math.pi / 10), 0)).Magnitude < 0.001)
assert(fall.Velocity == fall.AssemblyLinearVelocity and positionChanges == 0)
assert(fixed.Position.Y == 100 and collide.Position.Y == 100 and joined.Position.Y == 100)
fall.Anchored = true
task.wait(0.2)
assert(math.abs(fall.Position.Y - 99.8) < 0.001)
fall:Destroy(); fixed:Destroy(); collide:Destroy(); joined:Destroy()
workspace.Gravity = oldGravity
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
local physics = game:GetService('PhysicsService')
assert(physics:GetMaxCollisionGroups() == 32 and physics:IsCollisionGroupRegistered('Default'))
assert(not physics:IsCollisionGroupRegistered('RayTeam'))
physics:RegisterCollisionGroup('RayTeam')
physics:RegisterCollisionGroup('ObjectTeam')
assert(not pcall(function() physics:RegisterCollisionGroup('RayTeam') end))
assert(not pcall(function() spatialPart.CollisionGroup = 'unknown' end))
spatialPart.CollisionGroup = 'ObjectTeam'
assert(physics:CollisionGroupsAreCollidable('RayTeam', 'ObjectTeam'))
physics:CollisionGroupSetCollidable('RayTeam', 'ObjectTeam', false)
assert(not physics:CollisionGroupsAreCollidable('ObjectTeam', 'RayTeam'))
rayParams.CollisionGroup = 'RayTeam'
assert(workspace:Raycast(Vector3.new(500, 10, 0), Vector3.new(0, -20, 0), rayParams) == nil)
overlap.CollisionGroup = 'RayTeam'
assert(#workspace:GetPartBoundsInBox(CFrame.new(500, 0, 0), Vector3.new(1, 1, 1), overlap) == 0)
physics:RenameCollisionGroup('ObjectTeam', 'RenamedTeam')
assert(spatialPart.CollisionGroup == 'RenamedTeam' and not physics:CollisionGroupsAreCollidable('RayTeam', 'RenamedTeam'))
physics:CollisionGroupSetCollidable('RayTeam', 'RenamedTeam', true)
assert(workspace:Raycast(Vector3.new(500, 10, 0), Vector3.new(0, -20, 0), rayParams).Instance == spatialPart)
assert(#physics:GetRegisteredCollisionGroups() == 3)
physics:UnregisterCollisionGroup('RenamedTeam')
assert(spatialPart.CollisionGroup == 'Default' and not physics:IsCollisionGroupRegistered('RenamedTeam'))
assert(not pcall(function() physics:UnregisterCollisionGroup('Default') end))
physics:UnregisterCollisionGroup('RayTeam')
for i = 1, 31 do physics:RegisterCollisionGroup('Limit' .. i) end
assert(#physics:GetRegisteredCollisionGroups() == 32)
assert(not pcall(function() physics:RegisterCollisionGroup('OverLimit') end))
physics:UnregisterCollisionGroup('Limit1')
physics:RegisterCollisionGroup('Reused')
assert(physics:CollisionGroupsAreCollidable('Reused', 'Default'))
physics:UnregisterCollisionGroup('Reused')
for i = 2, 31 do physics:UnregisterCollisionGroup('Limit' .. i) end
spatialFolder:Destroy()
local starter = game:GetService('StarterGui')
local changedCore = {}
starter.CoreGuiChangedSignal:Connect(function(kind, enabled) changedCore[kind] = enabled end)
assert(starter:GetCoreGuiEnabled(Enum.CoreGuiType.Chat))
starter:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, false)
assert(not starter:GetCoreGuiEnabled(Enum.CoreGuiType.Chat) and changedCore[Enum.CoreGuiType.Chat] == false)
starter:SetCoreGuiEnabled(Enum.CoreGuiType.All, true)
assert(starter:GetCoreGuiEnabled(Enum.CoreGuiType.Chat) and starter:GetCoreGuiEnabled(Enum.CoreGuiType.All))
assert(changedCore[Enum.CoreGuiType.Chat] == true)
assert(not pcall(function() starter:SetCoreGuiEnabled(Enum.Material.Plastic, true) end))
starter:SetCore('ChatActive', false)
assert(starter:GetCore('ChatActive') == false)
starter:SetCore('ChatActive', true)
assert(starter:GetCore('ChatActive') == true)
assert(not pcall(function() starter:SetCore('ChatActive', 1) end))
assert(not pcall(function() starter:SetCore('UnsupportedSetting', true) end))
do
local lighting = game:GetService('Lighting')
local oldTime, oldLatitude = lighting.ClockTime, lighting.GeographicLatitude
lighting.GeographicLatitude = 23.5
lighting.ClockTime = 6
local sunrise = lighting:GetSunDirection()
assert((sunrise - Vector3.new(1, 0, 0)).Magnitude < 0.0001)
lighting.ClockTime = 12
local noon = lighting:GetSunDirection()
assert((noon - Vector3.new(0, 1, 0)).Magnitude < 0.0001)
assert((lighting:GetMoonDirection() + noon).Magnitude < 0.0001)
lighting.ClockTime, lighting.GeographicLatitude = oldTime, oldLatitude
assert(lighting:GetMoonPhase() == 0.75)
local socket = Instance.new('BallSocketConstraint')
assert(socket.MaxFrictionTorque == 0)
socket.MaxFrictionTorque = 7
assert(socket.MaxFrictionTorque == 7)
local oldInsertPoint = workspace.InsertPoint
assert(typeof(oldInsertPoint) == 'Vector3')
workspace.InsertPoint = Vector3.new(3, 5, 7)
assert(workspace.InsertPoint == Vector3.new(3, 5, 7))
workspace.InsertPoint = oldInsertPoint
end
do
local textService = game:GetService('TextService')
local measure = function(text, width) return textService:GetTextSize(text, 14, Enum.Font.SourceSans, Vector2.new(width, 500)) end
local narrow, wide = measure('iiii', 1000), measure('WWWW', 1000)
assert(narrow.X > 0 and wide.X > narrow.X and narrow.Y == 14)
assert(measure('hello world', 35).Y > measure('hello world', 1000).Y)
assert(measure('WWWWWW', 20).Y > measure('WWWWWW', 1000).Y)
assert(measure('hello\\nworld', 1000).Y == 28)
assert(measure('', 1000) == Vector2.zero)
assert(not pcall(function() textService:GetTextSize('abc', 14, Enum.Font.Code, Vector2.new(100, 100)) end))
end
local stats = game:GetService('Stats')
assert(stats.MemoryTrackingEnabled == false)
assert(stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.Instances) == 0)
assert(not pcall(function() stats.MemoryTrackingEnabled = true end))
assert(not pcall(function() stats:GetMemoryUsageMbForTag(Enum.Material.Plastic) end))
local guiService = game:GetService('GuiService')
local insetArea = guiService:GetInsetArea(Enum.ScreenInsets.None)
assert(insetArea.Min == Vector2.zero and insetArea.Max == Vector2.new(800, 600))
assert(not pcall(function() guiService:GetInsetArea(Enum.Material.Plastic) end))
guiService:CloseInspectMenu()
do
local playerGui = game:GetService('Players').LocalPlayer:FindFirstChildOfClass('PlayerGui')
assert(playerGui)
local screen = Instance.new('ScreenGui', playerGui)
local panel = Instance.new('Frame', screen)
panel.Size = UDim2.fromOffset(300, 300)
local high = Instance.new('TextButton', panel)
high.Size = UDim2.fromOffset(50, 50)
high.SelectionOrder = 5
local low = Instance.new('TextButton', panel)
low.Size = UDim2.fromOffset(50, 50)
low.SelectionOrder = 2
local gained, lost = 0, 0
low.SelectionGained:Connect(function() gained += 1 end)
low.SelectionLost:Connect(function() lost += 1 end)
guiService:Select(panel)
assert(guiService.SelectedObject == low and gained == 1)
low.Visible = false
guiService:Select(panel)
assert(guiService.SelectedObject == high and lost == 1)
assert(not pcall(function() guiService.SelectedObject = Instance.new('Part') end))
guiService.SelectedObject = nil
screen:Destroy()
end
local displayed, dismissed = 0, 0
local notification = guiService:SendNotification({Title='Alert', Text='Example',
    OnDisplay=function() displayed += 1 end, OnDismiss=function() dismissed += 1 end})
assert(type(notification) == 'string' and notification ~= '' and displayed == 1)
assert(guiService:DismissNotification(notification) and dismissed == 1)
assert(not guiService:DismissNotification(notification) and dismissed == 1)
assert(not pcall(function() guiService:SendNotification({Title=1}) end))
do
local localization = game:GetService('LocalizationService')
assert(#localization:GetCorescriptLocalizations() == 0 and #localization:GetTableEntries(nil) == 0)
local parentTable = Instance.new('LocalizationTable', localization)
parentTable:SetEntries({{Key='greeting', Source='Hello {name}', Values={es='Hola {name}'}}})
local translator = parentTable:GetTranslator('es-es')
assert(translator.LocaleId == 'es-es' and translator:FormatByKey('greeting', {name='Luna'}) == 'Hola Luna')
assert(not pcall(function() translator:FormatByKey('greeting') end))
assert(not pcall(function() translator.LocaleId = 'en-us' end))
local playerTranslator = localization:GetTranslatorForPlayer(game:GetService('Players').LocalPlayer)
assert(playerTranslator:FormatByKey('greeting', {name='Alex'}) == 'Hello Alex')
assert(not pcall(function() playerTranslator:FormatByKey('missing') end))
local childTable = Instance.new('LocalizationTable', parentTable)
childTable:SetEntries({{Key='goodbye', Source='Bye', Values={es='Adiós'}}})
local entries = localization:GetTableEntries(nil)
assert(#entries == 2 and entries[1][1].Key == 'goodbye' and entries[2][1].Values.es == 'Hola {name}')
entries[2][1].Values.es = 'changed'
assert(parentTable:GetEntries()[1].Values.es == 'Hola {name}')
local clone = parentTable:Clone()
parentTable:SetEntries({})
assert(clone:GetEntries()[1].Values.es == 'Hola {name}')
assert(not pcall(function() childTable:SetEntries({{Key='x'}, {Key='x'}}) end))
parentTable:Destroy()
end
do
local chat = game:GetService('Chat')
assert(game.Chat == chat)
local chatKind = Enum.ChatCallbackType.OnClientFormattingMessage
assert(not pcall(function() chat:InvokeChatCallback(chatKind) end))
chat:RegisterChatCallback(chatKind, function(message, extra) return message .. extra, 42 end)
local formatted, second = chat:InvokeChatCallback(chatKind, 'hi', '!')
assert(formatted == 'hi!' and second == 42)
assert(not pcall(function() chat:RegisterChatCallback(Enum.ChatCallbackType.OnServerReceivingMessage, function() end) end))
local chatted
chat.Chatted:Connect(function(part, message, color) chatted = {part, message, color} end)
local chatPart = Instance.new('Part')
chat:Chat(chatPart, 'hello')
assert(chatted[1] == chatPart and chatted[2] == 'hello' and chatted[3] == Enum.ChatColor.Blue)
chat:SetBubbleChatSettings({TextSize=18})
end
local input = game:GetService('UserInputService')
assert(input.MouseBehavior == Enum.MouseBehavior.Default and input.MouseDeltaSensitivity == 1 and input.MouseIconEnabled)
input.MouseBehavior = Enum.MouseBehavior.LockCenter
assert(input.MouseBehavior == Enum.MouseBehavior.LockCenter)
assert(input:GetLastInputType() == Enum.UserInputType.None)
input:RecenterUserHeadCFrame()
assert(input:GetLastInputType() == Enum.UserInputType.None)
assert(input:GetStringForKeyCode(Enum.KeyCode.A) == 'A')
assert(input:GetStringForKeyCode(Enum.KeyCode.Five) == '5')
assert(not pcall(function() input:GetStringForKeyCode(Enum.Material.Plastic) end))
assert(not pcall(function() input:GetStringForKeyCode(Enum.KeyCode.ButtonA) end))
local pressed = input:GetKeysPressed()
table.insert(pressed, 'local copy')
assert(#input:GetKeysPressed() == 0 and #input:GetMouseButtonsPressed() == 0)
assert(not input:IsKeyDown(Enum.KeyCode.A))
assert(not input:IsMouseButtonPressed(Enum.UserInputType.MouseButton1))
assert(#input:GetConnectedGamepads() == 0 and not input:GetGamepadConnected(Enum.UserInputType.Gamepad1))
assert(#input:GetGamepadState(Enum.UserInputType.Gamepad1) == 0)
local codes = input:GetSupportedGamepadKeyCodes(Enum.UserInputType.Gamepad1)
table.insert(codes, Enum.KeyCode.ButtonA)
assert(#input:GetSupportedGamepadKeyCodes(Enum.UserInputType.Gamepad1) == 0)
assert(not input:GamepadSupports(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonA))
assert(not pcall(function() input:GamepadSupports(Enum.UserInputType.Keyboard, Enum.KeyCode.A) end))
assert(not pcall(function() input:GamepadSupports(Enum.UserInputType.Gamepad1, Enum.Material.Plastic) end))
local scroll = Instance.new('ScrollingFrame')
assert(scroll:GetScrollVelocity() == Vector2.zero)
scroll:ResetScrollVelocity()
assert(scroll:GetScrollVelocity() == Vector2.zero)
assert(Instance.new('Frame').GetScrollVelocity == nil)
input:SetNavigationGamepad(Enum.UserInputType.Gamepad1, true)
assert(input:IsNavigationGamepad(Enum.UserInputType.Gamepad1) and #input:GetNavigationGamepads() == 0)
input:SetNavigationGamepad(Enum.UserInputType.Gamepad1, false)
assert(not input:IsNavigationGamepad(Enum.UserInputType.Gamepad1))
assert(not input:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonA))
assert(input:GetMouseLocation() == Vector2.zero and input:GetMouseDelta() == Vector2.zero)
assert(not pcall(function() input:IsKeyDown(Enum.Material.Plastic) end))
assert(not pcall(function() input:GetGamepadState(Enum.UserInputType.Keyboard) end))
local actions = game:GetService('ContextActionService')
local callbackCount = 0
local function callback() callbackCount += 1 end
actions:BindActivate(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonR2, Enum.KeyCode.ButtonA)
actions:UnbindActivate(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonR2)
actions:UnbindActivate(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonA)
assert(not pcall(function() actions:BindActivate(Enum.UserInputType.MouseMovement, Enum.KeyCode.A) end))
assert(not pcall(function() actions:UnbindActivate(Enum.UserInputType.Keyboard, Enum.Material.Plastic) end))
actions:BindAction('Jump', callback, false, Enum.KeyCode.Space, Enum.UserInputType.Keyboard)
actions:BindActionAtPriority('Other', callback, true, 3000, Enum.KeyCode.A)
local info = actions:GetBoundActionInfo('Jump')
assert(info.priorityLevel == 2000 and info.createTouchButton == false and info.inputTypes[1] == Enum.KeyCode.Space)
info.inputTypes[1] = Enum.KeyCode.A
assert(actions:GetBoundActionInfo('Jump').inputTypes[1] == Enum.KeyCode.Space)
assert(actions:GetBoundActionInfo('Other').priorityLevel == 3000)
actions:SetDescription('Jump', 'jump over obstacles')
assert(actions:GetAllBoundActionInfo().Jump.description == 'jump over obstacles')
assert(actions:GetButton('Other') == nil)
actions:SetTitle('Other', 'Title')
actions:SetImage('Other', 'rbxassetid://1')
actions:SetPosition('Other', UDim2.fromOffset(10, 20))
assert(callbackCount == 0)
assert(not pcall(function() actions:BindAction('invalid', callback, false, Enum.Material.Plastic) end))
actions:UnbindAction('Jump')
assert(actions:GetBoundActionInfo('Jump') == nil and actions:GetBoundActionInfo('Other') ~= nil)
actions:UnbindAllActions()
assert(next(actions:GetAllBoundActionInfo()) == nil)
local text1, text2 = Instance.new('TextBox'), Instance.new('TextBox')
assert(text1.CursorPosition == -1 and text1.SelectionStart == -1)
assert(Instance.new('ScreenGui').IgnoreGuiInset == false)
assert(Instance.new('BillboardGui').DistanceStep == 0)
assert(Instance.new('UICorner').CornerRadius == UDim.new(0, 8))
local focused, lost, entered = 0, 0, nil
text1.Focused:Connect(function() focused += 1 end)
text1.FocusLost:Connect(function(enterPressed) lost += 1; entered = enterPressed end)
text1:CaptureFocus()
assert(text1:IsFocused() and input:GetFocusedTextBox() == text1 and focused == 1)
text1:CaptureFocus()
assert(focused == 1)
text2:CaptureFocus()
assert(not text1:IsFocused() and text2:IsFocused() and lost == 1 and entered == false)
text1:CaptureFocus()
text1:ReleaseFocus(true)
assert(input:GetFocusedTextBox() == nil and lost == 2 and entered == true)
text1:CaptureFocus()
text1:Destroy()
assert(input:GetFocusedTextBox() == nil and lost == 3 and entered == false)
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
local log = game:GetService('LogService')
log:ClearOutput()
local logMessages = {}
log.MessageOut:Connect(function(message, level) table.insert(logMessages, {message, level}) end)
print('Hello', 7)
warn('Warning')
log:Info('player {name}', {name='Ada'})
log:Log(Enum.MessageType.MessageOutput, 'event')
local history = log:GetLogHistory()
assert(#history == 4 and history[1].message == 'Hello\\t7')
assert(history[1].messageType == Enum.MessageType.MessageOutput)
assert(history[2].messageType == Enum.MessageType.MessageWarning)
assert(history[3].message == 'player Ada' and history[3].context.name == 'Ada')
assert(history[4].message == 'event' and #logMessages == 4)
history[3].context.name = 'changed'
assert(log:GetLogHistory()[3].context.name == 'Ada')
local ok, err = pcall(function() log:Error('bad {count}', {count=3}) end)
assert(not ok and tostring(err) == 'bad 3' and err.context.count == 3)
assert(log:GetLogHistory()[5].messageType == Enum.MessageType.MessageError)
log:ClearOutput()
assert(#log:GetLogHistory() == 0)
assert(not pcall(function() log:Log(Enum.Material.Plastic, 'bad') end))
local sound = Instance.new('Sound')
assert(sound.TimeLength == 0 and sound.IsLoaded == false and sound.IsPaused and not sound.IsPlaying)
assert(not pcall(function() sound.TimeLength = 10 end))
local soundEvents = {}
sound.Played:Connect(function() table.insert(soundEvents, 'played') end)
sound.Paused:Connect(function() table.insert(soundEvents, 'paused') end)
sound.Resumed:Connect(function() table.insert(soundEvents, 'resumed') end)
sound.Stopped:Connect(function() table.insert(soundEvents, 'stopped') end)
sound.TimePosition = 3
sound:Play()
assert(sound.Playing and sound.IsPlaying and not sound.IsPaused and sound.TimePosition == 3)
task.wait(0.1)
assert(sound.TimePosition == 3 and sound.TimeLength == 0 and not sound.IsLoaded)
sound:Pause()
assert(not sound.Playing and sound.IsPaused and sound.TimePosition == 3)
sound:Resume()
assert(sound.Playing and sound.TimePosition == 3)
sound:Stop()
assert(not sound.Playing and sound.TimePosition == 0)
assert(table.concat(soundEvents, ',') == 'played,paused,resumed,stopped')
assert(not pcall(function() sound.TimePosition = -1 end))
local http = game:GetService('HttpService')
local guids = {}
for i = 1, 1000 do
    local guid = http:GenerateGUID(false)
    assert(#guid == 36 and string.match(guid, '^%x%x%x%x%x%x%x%x%-%x%x%x%x%-4%x%x%x%-[89ab]%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x$'))
    assert(not guids[guid]); guids[guid] = true
end
local wrappedGuid = http:GenerateGUID()
assert(#wrappedGuid == 38 and string.sub(wrappedGuid, 1, 1) == '{' and string.sub(wrappedGuid, -1) == '}')
assert(not pcall(function() http:GenerateGUID(1) end))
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
assert(#character:GetPersistentPlayers() == 0)
character:AddPersistentPlayer(localPlayer)
character:AddPersistentPlayer(localPlayer)
assert(#character:GetPersistentPlayers() == 1 and character:GetPersistentPlayers()[1] == localPlayer)
assert(#character:Clone():GetPersistentPlayers() == 0)
character:RemovePersistentPlayer(localPlayer)
assert(#character:GetPersistentPlayers() == 0)
assert(not pcall(function() character:AddPersistentPlayer(part) end))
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
assert(humanoid.Sit == false and humanoid.Jump == false and humanoid.PlatformStand == false)
assert(humanoid.CameraOffset == Vector3.zero and humanoid.WalkToPoint == Vector3.zero and humanoid.TargetPoint == Vector3.zero)
humanoid.Sit = true
assert(humanoid.Sit == true)
local players = game:GetService('Players')
local localPlayer = players.LocalPlayer
local previousCharacter = localPlayer.Character
local character = Instance.new('Model', workspace)
localPlayer.Character = character
local backpack = Instance.new('Backpack', localPlayer)
local toolHumanoid = Instance.new('Humanoid', character)
local head = Instance.new('Part', character)
head.Name = 'Head'
head.CFrame = CFrame.new(1, 4, 3)
assert(toolHumanoid:GetLimb(head) == Enum.Limb.Head and toolHumanoid:GetBodyPartR15(head) == Enum.BodyPartR15.Head)
local leftFoot = Instance.new('Part', character)
leftFoot.Name = 'LeftFoot'
assert(toolHumanoid:GetLimb(leftFoot) == Enum.Limb.LeftLeg and toolHumanoid:GetBodyPartR15(leftFoot) == Enum.BodyPartR15.LeftFoot)
local outsider = Instance.new('Part')
assert(toolHumanoid:GetBodyPartR15(outsider) == Enum.BodyPartR15.Unknown)
assert(not pcall(function() toolHumanoid:GetLimb(outsider) end))
local headAttach = Instance.new('Attachment', head)
headAttach.Name = 'HatAttachment'
headAttach.CFrame = CFrame.new(0, 1, 0)
local accessory = Instance.new('Accessory')
local handle = Instance.new('Part', accessory)
handle.Name = 'Handle'
local hatAttach = Instance.new('Attachment', handle)
hatAttach.Name = 'HatAttachment'
hatAttach.CFrame = CFrame.new(0, -1, 0)
toolHumanoid:AddAccessory(accessory)
local accessoryWeld = handle:FindFirstChild('AccessoryWeld')
assert(accessory.Parent == character and accessoryWeld.Part0 == head and accessoryWeld.Part1 == handle)
assert(handle.CFrame == head.CFrame * headAttach.CFrame * hatAttach.CFrame:Inverse())
assert(#toolHumanoid:GetAccessories() == 1)
local unattached = Instance.new('Accessory')
toolHumanoid:AddAccessory(unattached)
assert(unattached.Parent == character and #toolHumanoid:GetAccessories() == 2)
assert(not pcall(function() toolHumanoid:AddAccessory(head) end))
local firstTool = Instance.new('Tool', backpack)
firstTool.TextureId = 'rbxassetid://123'
local secondTool = Instance.new('Tool', backpack)
assert(actions:GetCurrentLocalToolIcon() == nil)
toolHumanoid:EquipTool(firstTool)
assert(firstTool.Parent == character and actions:GetCurrentLocalToolIcon() == 'rbxassetid://123')
toolHumanoid:EquipTool(secondTool)
assert(firstTool.Parent == backpack and secondTool.Parent == character)
toolHumanoid:UnequipTools()
assert(secondTool.Parent == backpack and actions:GetCurrentLocalToolIcon() == nil)
assert(not pcall(function() toolHumanoid:EquipTool(character) end))
localPlayer.Character = previousCharacter
local materials = game:GetService('MaterialService')
local originalPlastic = materials:GetBaseMaterialOverride(Enum.Material.Plastic)
materials:SetBaseMaterialOverride(Enum.Material.Plastic, 'CustomPlastic')
assert(materials:GetBaseMaterialOverride(Enum.Material.Plastic) == 'CustomPlastic')
local folder = Instance.new('Folder', materials)
local variant = Instance.new('MaterialVariant', folder)
variant.Name = 'CustomPlastic'
variant.BaseMaterial = Enum.Material.Plastic
assert(materials:GetMaterialVariant(Enum.Material.Plastic, 'CustomPlastic') == variant)
assert(materials:GetMaterialVariant(Enum.Material.Wood, 'CustomPlastic') == nil)
variant:Destroy()
assert(materials:GetMaterialVariant(Enum.Material.Plastic, 'CustomPlastic') == nil)
assert(not pcall(function() materials:SetBaseMaterialOverride(Enum.KeyCode.A, 'bad') end))
materials:SetBaseMaterialOverride(Enum.Material.Plastic, originalPlastic)
local soundService = game:GetService('SoundService')
local kind, listener = soundService:GetListener()
assert(kind == Enum.ListenerType.Camera and listener == nil)
local listenerPart = Instance.new('Part')
soundService:SetListener(Enum.ListenerType.ObjectPosition, listenerPart)
kind, listener = soundService:GetListener()
assert(kind == Enum.ListenerType.ObjectPosition and listener == listenerPart)
local listenerFrame = CFrame.new(2, 3, 4)
soundService:SetListener(Enum.ListenerType.CFrame, listenerFrame)
kind, listener = soundService:GetListener()
assert(kind == Enum.ListenerType.CFrame and listener == listenerFrame)
assert(not pcall(function() soundService:SetListener(Enum.ListenerType.ObjectCFrame, listenerFrame) end))
soundService:SetListener(Enum.ListenerType.Camera)
kind, listener = soundService:GetListener()
assert(kind == Enum.ListenerType.Camera and listener == nil)
local runService = game:GetService('RunService')
do
local context = Instance.new('Part')
assert(runService:GetPredictionStatus(context) == Enum.PredictionStatus.None)
runService:SetPredictionMode(context, Enum.PredictionMode.Off)
assert(runService:GetPredictionStatus(context) == Enum.PredictionStatus.None)
runService:SetPredictionMode(context, Enum.PredictionMode.Automatic)
assert(not pcall(function() runService:SetPredictionMode(context, Enum.PredictionMode.On) end))
assert(not pcall(function() runService:SetPredictionMode(context, Enum.Material.Plastic) end))
context:Destroy()
assert(not pcall(function() runService:GetPredictionStatus(context) end))
end
local renderCalls = {}
runService:BindToRenderStep('late', 200, function(dt) table.insert(renderCalls, {'late', dt}) end)
runService:BindToRenderStep('early', 100, function(dt) table.insert(renderCalls, {'early', dt}) end)
task.wait(0.1)
assert(#renderCalls == 2 and renderCalls[1][1] == 'early' and renderCalls[2][1] == 'late')
assert(math.abs(renderCalls[1][2] - 0.1) < 0.0001)
runService:UnbindFromRenderStep('early')
runService:UnbindFromRenderStep('late')
runService:UnbindFromRenderStep('unknown')
task.wait(0.1)
assert(#renderCalls == 2)
assert(not pcall(function() runService:BindToRenderStep('bad', 1, 'not a function') end))
do
local camera = Instance.new('Camera')
camera.CFrame = CFrame.new(5000, 5000, 5000)
local boxFrame = CFrame.new(5000, 5000, 4970) * CFrame.Angles(0, 0.4, 0)
local boxSize = Vector3.new(8, 6, 4)
camera:ZoomToExtents(boxFrame, boxSize)
for x = -1, 1, 2 do for y = -1, 1, 2 do for z = -1, 1, 2 do
    local vertex = boxFrame:PointToWorldSpace(Vector3.new(x*4, y*3, z*2))
    local p, visible = camera:WorldToViewportPoint(vertex)
    assert(visible and p.X >= -0.01 and p.X <= 800.01 and p.Y >= -0.01 and p.Y <= 600.01)
end end end
camera.CFrame = CFrame.new(5000, 5000, 5000)
local obstacle1 = Instance.new('Part', workspace)
obstacle1.Anchored = true
obstacle1.CFrame = CFrame.new(5000, 5000, 4990)
local obstacle2 = Instance.new('Part', workspace)
obstacle2.Anchored = true
obstacle2.CFrame = CFrame.new(5000, 5000, 4980)
local hits = camera:GetPartsObscuringTarget({Vector3.new(5000, 5000, 4970)}, {})
assert(#hits == 2 and table.find(hits, obstacle1) and table.find(hits, obstacle2))
hits = camera:GetPartsObscuringTarget({Vector3.new(5000, 5000, 4970)}, {obstacle1})
assert(#hits == 1 and hits[1] == obstacle2)
assert(not pcall(function() camera:GetPartsObscuringTarget({'invalid'}, {}) end))
obstacle1:Destroy(); obstacle2:Destroy()
end
local pathFrame = Instance.new('Frame')
pathFrame.Size = UDim2.fromOffset(200, 200)
local spline = Instance.new('Path2D', pathFrame)
local changes = 0
spline.ControlPointChanged:Connect(function() changes += 1 end)
assert(not pcall(function() spline:GetPositionOnCurve(0) end))
local a = Path2DControlPoint.new(UDim2.fromOffset(0, 100))
local b = Path2DControlPoint.new(UDim2.fromOffset(200, 100))
assert(typeof(a) == 'Path2DControlPoint')
spline:SetControlPoints({a, b})
assert(changes == 1 and #spline:GetControlPoints() == 2)
assert(spline:GetPositionOnCurve(0).X.Offset == 0)
assert(spline:GetPositionOnCurve(0.5).X.Offset == 100)
assert(spline:GetPositionOnCurve(1).X.Offset == 200)
assert(spline:GetTangentOnCurve(0.5).X > 0)
spline:UpdateControlPoint(2, Path2DControlPoint.new(UDim2.fromOffset(300, 100)))
assert(spline:GetControlPoint(2).Position.X.Offset == 300 and changes == 2)
spline:InsertControlPoint(2, b)
assert(#spline:GetControlPoints() == 3)
spline:RemoveControlPoint(2)
assert(#spline:GetControlPoints() == 2 and changes == 4)
local splineCopy = spline:Clone()
spline:RemoveControlPoint(1)
assert(#splineCopy:GetControlPoints() == 2 and #spline:GetControlPoints() == 1)
assert(not pcall(function() spline:UpdateControlPoint(5, a) end))
local path = game:GetService('PathfindingService'):CreatePath({AgentRadius = 2})
assert(path:IsA('Path') and path.Status == Enum.PathStatus.NoPath and #path:GetWaypoints() == 0)
assert(not pcall(function() path.Status = Enum.PathStatus.Success end))
assert(not pcall(function() path:ComputeAsync(Vector3.zero, Vector3.new(10, 0, 0)) end))
assert(#path:GetWaypoints() == 0)
do
local rig = Instance.new('Model', workspace)
local hum = Instance.new('Humanoid', rig)
local rigRoot = Instance.new('Part', rig)
rigRoot.Name = 'HumanoidRootPart'
local torso = Instance.new('Part', rig)
torso.Name = 'LowerTorso'
local attach0 = Instance.new('Attachment', rigRoot)
attach0.Name = 'RootRigAttachment'
attach0.CFrame = CFrame.new(0, 1, 0)
local attach1 = Instance.new('Attachment', torso)
attach1.Name = 'RootRigAttachment'
attach1.CFrame = CFrame.new(0, -1, 0)
hum:BuildRigFromAttachments()
local motor = rigRoot:FindFirstChild('Root')
assert(motor and motor:IsA('Motor6D') and motor.Part0 == rigRoot and motor.Part1 == torso)
assert(motor.C0 == attach0.CFrame and motor.C1 == attach1.CFrame)
hum:BuildRigFromAttachments()
assert(#rigRoot:GetChildren() == 2)
rig:Destroy()
end
do
local a = Instance.new('Part', workspace)
local b = Instance.new('Part', workspace)
local c = Instance.new('Part', workspace)
local internal = Instance.new('WeldConstraint', a)
internal.Part0, internal.Part1 = a, b
local external = Instance.new('WeldConstraint', b)
external.Part0, external.Part1 = b, c
workspace:UnjoinFromOutsiders({a, b})
assert(internal.Parent == a and external.Parent == nil)
assert(not pcall(function() workspace:UnjoinFromOutsiders({a, 'invalid'}) end))
a:Destroy(); b:Destroy(); c:Destroy()
end
local movingModel = Instance.new('Model')
local movingRoot = Instance.new('Part', movingModel)
movingRoot.CFrame = CFrame.new(3, 2, 1) * CFrame.Angles(0, math.pi / 2, 0)
local movingChild = Instance.new('Part', movingModel)
movingChild.CFrame = movingRoot.CFrame * CFrame.new(0, 0, 5)
movingModel.PrimaryPart = movingRoot
movingModel:MoveTo(Vector3.new(40, 10, 0))
assert((movingRoot.Position - Vector3.new(40, 10, 0)).Magnitude < 0.0001)
assert((movingChild.Position - Vector3.new(40, 10, 5)).Magnitude < 0.0001)
movingModel.Parent = workspace
assert(not pcall(function() movingModel:MoveTo(Vector3.zero) end))
movingModel:Destroy()
local walkerModel = Instance.new('Model', workspace)
local root = Instance.new('Part', walkerModel)
root.Name = 'HumanoidRootPart'
root.Anchored = true
root.Position = Vector3.new(3000, 20, 0)
local walker = Instance.new('Humanoid', walkerModel)
assert(not workspace:PGSIsEnabled())
assert(Instance.new('Humanoid'):GetRelativeVelocityAtFloor() == Vector3.zero)
assert(not pcall(function() walker:GetRelativeVelocityAtFloor() end))
local moveChanges = 0
walker:GetPropertyChangedSignal('MoveDirection'):Connect(function() moveChanges += 1 end)
walker:Move(Vector3.new(0.3, 0, 0.4))
assert((walker.MoveDirection - Vector3.new(0.6, 0, 0.8)).Magnitude < 0.0001)
assert((walker:GetMoveVelocity() - Vector3.new(4.8, 0, 6.4)).Magnitude < 0.0001)
assert(moveChanges == 1 and not pcall(function() walker.MoveDirection = Vector3.zero end))
walker:Move(Vector3.zero)
assert(walker.MoveDirection == Vector3.zero and walker:GetMoveVelocity() == Vector3.zero and moveChanges == 2)
assert(not pcall(function() walker:Move(Vector3.zero, true) end))
local reached = nil
walker.MoveToFinished:Connect(function(success) reached = success end)
walker:MoveTo(root.Position)
assert(walker.WalkToPoint == root.Position)
task.wait(0.05)
assert(reached == true)
reached = nil
walker:MoveTo(Vector3.new(3100, 20, 0))
task.wait(8.1)
assert(reached == false and root.Position == Vector3.new(3000, 20, 0))
reached = nil
walker:MoveTo(root.Position)
walker.WalkToPoint = Vector3.new(3200, 20, 0)
task.wait(0.05)
assert(reached == nil)
walker:MoveTo(Vector3.new(3100, 20, 0))
walkerModel:Destroy()
assert(not pcall(function() humanoid:MoveTo('bad') end))
local animator = Instance.new('Animator', humanoid)
assert(#humanoid:GetPlayingAnimationTracks() == 0 and #animator:GetPlayingAnimationTracks() == 0)
local accessory1, accessory2 = Instance.new('Accessory', model), Instance.new('Accessory', model)
assert(#humanoid:GetAccessories() == 2)
humanoid:RemoveAccessories()
assert(#humanoid:GetAccessories() == 0 and accessory1.Parent == nil and accessory2.Parent == nil)
assert(not pcall(function() accessory1.Parent = model end))
local guiService = game:GetService('GuiService')
local insetTop, insetBottom = guiService:GetGuiInset()
assert(insetTop == Vector2.zero and insetBottom == Vector2.zero)
assert(guiService.TouchControlsEnabled and guiService.GuiNavigationEnabled and guiService.AutoSelectGuiEnabled)
assert(guiService:GetInspectMenuEnabled() and not guiService:GetEmotesMenuOpen() and not guiService:IsTenFootInterface())
guiService:SetInspectMenuEnabled(false)
guiService:SetEmotesMenuOpen(true)
guiService:SetGameplayPausedNotificationEnabled(false)
assert(not guiService:GetInspectMenuEnabled() and guiService:GetEmotesMenuOpen())
assert(not guiService:GetGameplayPausedNotificationEnabled())
assert(not pcall(function() guiService:SetInspectMenuEnabled('bad') end))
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
        events = [bytes.fromhex(v).decode() for v in result['events_hex']]
        self.assertIn('print("lune smoke")', events)
        self.assertTrue(any(':InsertKey(RotationCurveKey.new(' in event for event in events))

    def test_configured_player_driver_when_available(self):
        binary = os.environ.get('TEST_LUNE') or shutil.which('lune')
        if not binary:
            self.skipTest('Lune CLI not installed')
        source = '''local players = game:GetService('Players')
local player = players.LocalPlayer
assert(player.UserId == 12345 and player.Name == 'Fixture' and player.LocaleId == 'es-es')
assert(players:GetPlayerByUserId(12345) == player and players:GetPlayerByUserId(0) == nil)
assert(workspace:GetServerTimeNow() == 1700000000)
task.wait(0.5)
assert(workspace:GetServerTimeNow() == 1700000000.5)
'''
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / 'player.luau'
            path.write_text(source, encoding='utf-8')
            command = [binary, 'run', str(ROOT / 'lune_envlogger/run.luau'), str(path)]
            proc = subprocess.run(command + ['--player-user-id=12345', '--player-name=Fixture', '--locale-id=es-es', '--server-epoch=1700000000'],
                                  cwd=ROOT, capture_output=True, timeout=20)
            self.assertEqual(proc.returncode, 0, proc.stderr.decode('utf-8', 'replace'))
            result = json.loads(proc.stdout)
            self.assertEqual(result['status'], 'finished', bytes.fromhex(result['error_hex']).decode('utf-8', 'replace'))
            bad = subprocess.run(command + ['--player-user-id=0'], cwd=ROOT, capture_output=True, timeout=20)
            self.assertNotEqual(bad.returncode, 0)

    def test_isolated_driver_options_when_supported(self):
        binary = ROOT / '.lune/bin/lune'
        if not binary.exists() or not shutil.which('unshare') or not Path('/usr/sbin/chroot').exists():
            self.skipTest('isolated Linux runner not installed')
        source = '''assert(game:GetService('Players').LocalPlayer.Name == '$(echo literal)')
assert(game:GetService('Players').LocalPlayer.UserId == 12345)
print('isolated options')'''
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / 'options.luau'
            path.write_text(source, encoding='utf-8')
            proc = subprocess.run([str(ROOT / 'tools/run_lune_isolated.sh'), str(path),
                                   '--player-name=$(echo literal)', '--player-user-id=12345'],
                                  cwd=ROOT, capture_output=True, timeout=30)
        if proc.returncode and b'Operation not permitted' in proc.stderr:
            self.skipTest('unprivileged namespaces disabled')
        self.assertEqual(proc.returncode, 0, proc.stderr.decode('utf-8', 'replace'))
        result = json.loads(proc.stdout)
        self.assertEqual(result['status'], 'finished', bytes.fromhex(result['error_hex']).decode('utf-8', 'replace'))
        self.assertIn('print("isolated options")', [bytes.fromhex(v).decode() for v in result['events_hex']])

    def test_ephemeral_datastore_when_available(self):
        binary = os.environ.get('TEST_LUNE') or shutil.which('lune')
        if not binary:
            self.skipTest('Lune CLI not installed')
        proc = subprocess.run([binary, 'run', str(ROOT / 'lune_envlogger/datastore_spec.luau')],
                              cwd=ROOT, capture_output=True, timeout=20)
        self.assertEqual(proc.returncode, 0, proc.stderr.decode('utf-8', 'replace'))
        source = '''assert(game:GetService('RunService'):IsServer())
local store = game:GetService('DataStoreService'):GetDataStore('fixture')
store:SetAsync('key', 42)
assert(store:GetAsync('key') == 42)
'''
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / 'server.luau'
            path.write_text(source, encoding='utf-8')
            command = [binary, 'run', str(ROOT / 'lune_envlogger/run.luau'), str(path), '--server-mode=true']
            proc = subprocess.run(command, cwd=ROOT, capture_output=True, timeout=20)
        self.assertEqual(proc.returncode, 0, proc.stderr.decode('utf-8', 'replace'))
        result = json.loads(proc.stdout)
        self.assertEqual(result['status'], 'finished', bytes.fromhex(result['error_hex']).decode('utf-8', 'replace'))

    def test_host_web_stream_lifecycle_when_available(self):
        binary = os.environ.get('TEST_LUNE') or shutil.which('lune')
        if not binary:
            self.skipTest('Lune CLI not installed')
        proc = subprocess.run([binary, 'run', str(ROOT / 'lune_envlogger/web_stream_spec.luau')],
                              cwd=ROOT, capture_output=True, timeout=20)
        self.assertEqual(proc.returncode, 0, proc.stderr.decode('utf-8', 'replace'))

    def test_server_transport_bridges_when_available(self):
        binary = os.environ.get('TEST_LUNE') or shutil.which('lune')
        if not binary:
            self.skipTest('Lune CLI not installed')
        proc = subprocess.run([binary, 'run', str(ROOT / 'lune_envlogger/server_bridge_spec.luau')],
                              cwd=ROOT, capture_output=True, timeout=20)
        self.assertEqual(proc.returncode, 0, proc.stderr.decode('utf-8', 'replace'))

    def test_simulated_server_receipts_when_available(self):
        binary = os.environ.get('TEST_LUNE') or shutil.which('lune')
        if not binary:
            self.skipTest('Lune CLI not installed')
        proc = subprocess.run([binary, 'run', str(ROOT / 'lune_envlogger/receipt_spec.luau')],
                              cwd=ROOT, capture_output=True, timeout=20)
        self.assertEqual(proc.returncode, 0, proc.stderr.decode('utf-8', 'replace'))

    def test_explicit_host_bridges_when_available(self):
        binary = os.environ.get('TEST_LUNE') or shutil.which('lune')
        if not binary:
            self.skipTest('Lune CLI not installed')
        proc = subprocess.run([binary, 'run', str(ROOT / 'lune_envlogger/host_bridges_spec.luau')],
                              cwd=ROOT, capture_output=True, timeout=20)
        self.assertEqual(proc.returncode, 0, proc.stderr.decode('utf-8', 'replace'))

    def test_host_metrics_and_headless_effects_when_available(self):
        binary = os.environ.get('TEST_LUNE') or shutil.which('lune')
        if not binary:
            self.skipTest('Lune CLI not installed')
        proc = subprocess.run([binary, 'run', str(ROOT / 'lune_envlogger/host_services_spec.luau')],
                              cwd=ROOT, capture_output=True, timeout=20)
        self.assertEqual(proc.returncode, 0, proc.stderr.decode('utf-8', 'replace'))

    def test_host_sensor_and_clock_samples_when_available(self):
        binary = os.environ.get('TEST_LUNE') or shutil.which('lune')
        if not binary:
            self.skipTest('Lune CLI not installed')
        proc = subprocess.run([binary, 'run', str(ROOT / 'lune_envlogger/sensor_spec.luau')],
                              cwd=ROOT, capture_output=True, timeout=20)
        self.assertEqual(proc.returncode, 0, proc.stderr.decode('utf-8', 'replace'))

    def test_planar_surface_joins_when_available(self):
        binary = os.environ.get('TEST_LUNE') or shutil.which('lune')
        if not binary:
            self.skipTest('Lune CLI not installed')
        source = '''local folder = Instance.new('Folder', workspace)
local a = Instance.new('Part', folder); a.Size = Vector3.new(2,2,2); a.Position = Vector3.new(0,0,0)
local b = Instance.new('Part', folder); b.Size = Vector3.new(2,2,2); b.Position = Vector3.new(2,0,0)
local c = Instance.new('Part', folder); c.Size = Vector3.new(2,2,2); c.Position = Vector3.new(4,0,0)
a.RightSurface = Enum.SurfaceType.Weld
b.LeftSurface = Enum.SurfaceType.Weld; b.RightSurface = Enum.SurfaceType.Weld
c.LeftSurface = Enum.SurfaceType.Weld
workspace:JoinToOutsiders({a, b}, Enum.JointCreationMode.None)
assert(#a:GetJoints() == 0 and #b:GetJoints() == 0)
workspace:JoinToOutsiders({a, b}, Enum.JointCreationMode.All)
assert(#a:GetJoints() == 0 and #b:GetJoints() == 1 and #c:GetJoints() == 1)
local weld = b:GetJoints()[1]
assert(weld:IsA('Weld') and weld.Part0 == b and weld.Part1 == c)
assert(weld.C0 == b.CFrame:ToObjectSpace(c.CFrame) and weld.C1 == CFrame.new())
workspace:JoinToOutsiders({a, b, b}, Enum.JointCreationMode.Surface)
assert(#b:GetJoints() == 1)
workspace:UnjoinFromOutsiders({b})
assert(#b:GetJoints() == 0 and #c:GetJoints() == 0)
b.LeftSurface = Enum.SurfaceType.Hinge
assert(not pcall(function() workspace:JoinToOutsiders({a}, Enum.JointCreationMode.All) end))
assert(#a:GetJoints() == 0)
b.LeftSurface = Enum.SurfaceType.Weld
b.CFrame = CFrame.new(2,0,0) * CFrame.Angles(0,0.5,0)
assert(not pcall(function() workspace:JoinToOutsiders({a}, Enum.JointCreationMode.All) end))
assert(#a:GetJoints() == 0)
'''
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / 'joins.luau'
            path.write_text(source, encoding='utf-8')
            proc = subprocess.run([binary, 'run', str(ROOT / 'lune_envlogger/run.luau'), str(path)],
                                  cwd=ROOT, capture_output=True, timeout=20)
            self.assertEqual(proc.returncode, 0, proc.stderr.decode('utf-8', 'replace'))
            result = json.loads(proc.stdout)
            self.assertEqual(result['status'], 'finished', bytes.fromhex(result['error_hex']).decode('utf-8', 'replace'))

    def test_fixed_simulation_when_available(self):
        binary = os.environ.get('TEST_LUNE') or shutil.which('lune')
        if not binary:
            self.skipTest('Lune CLI not installed')
        source = '''local run = game:GetService('RunService')
local calls = {}
local timed = nil
local once = true
local slow = run:BindToSimulation(function(dt) table.insert(calls, {'slow', dt, os.clock()}) end, Enum.StepFrequency.Hz10, 10)
local fast = run:BindToSimulation(function(dt)
    table.insert(calls, {'fast', dt, os.clock()})
    if once then once = false; task.delay(0.01, function() timed = os.clock() end) end
end, Enum.StepFrequency.Hz30, 20)
assert(typeof(slow) == 'RBXScriptConnection' and slow.Connected)
task.wait(0.2)
assert(#calls == 8)
assert(calls[3][1] == 'slow' and calls[4][1] == 'fast')
assert(math.abs(calls[3][2] - 0.1) < 1e-6)
assert(math.abs(calls[1][3] - 1/30) < 1e-6 and math.abs(calls[3][3] - 0.1) < 1e-6)
assert(math.abs(timed - (1/30 + 0.01)) < 1e-6)
slow:Disconnect()
fast:Disconnect()
task.wait(0.1)
assert(#calls == 8 and not slow.Connected)
assert(not pcall(function() run:BindToSimulation(function() end, Enum.Material.Plastic) end))
'''
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / 'fixed.luau'
            path.write_text(source, encoding='utf-8')
            command = [binary, 'run', str(ROOT / 'lune_envlogger/run.luau'), str(path)]
            proc = subprocess.run(command + ['--fixed-simulation=true'], cwd=ROOT, capture_output=True, timeout=20)
            self.assertEqual(proc.returncode, 0, proc.stderr.decode('utf-8', 'replace'))
            result = json.loads(proc.stdout)
            self.assertEqual(result['status'], 'finished', bytes.fromhex(result['error_hex']).decode('utf-8', 'replace'))
            disabled = subprocess.run(command, cwd=ROOT, capture_output=True, timeout=20)
            self.assertEqual(json.loads(disabled.stdout)['status'], 'script_error')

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

    def test_portable_ballistics_on_luau(self):
        binary = Path(os.environ.get('TEST_LUAU', ROOT / '.luau-local' / 'luau'))
        if not binary.is_file():
            self.skipTest('Luau CLI not installed')
        result = subprocess.run([str(binary), str(ROOT / 'lune_envlogger/ballistics_spec.luau')],
                                capture_output=True, text=True, timeout=15, cwd=ROOT)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('portable ballistics tests passed', result.stdout)

    def test_portable_ballistics_on_lune_when_available(self):
        binary = os.environ.get('TEST_LUNE') or shutil.which('lune')
        if not binary:
            self.skipTest('Lune CLI not installed')
        result = subprocess.run([binary, 'run', str(ROOT / 'lune_envlogger/ballistics_spec.luau')],
                                capture_output=True, text=True, timeout=15, cwd=ROOT)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('portable ballistics tests passed', result.stdout)

    def test_portable_core_contract_on_lune_when_available(self):
        binary = os.environ.get('TEST_LUNE') or shutil.which('lune')
        if not binary:
            self.skipTest('Lune CLI not installed')
        result = subprocess.run([str(binary), 'run', str(ROOT / 'lune_envlogger/spec.luau')],
                                capture_output=True, text=True, timeout=15, cwd=ROOT)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('core tests passed', result.stdout)

    def test_driver_compiles_when_luau_available(self):
        compiler = ROOT / '.luau-local' / 'luau-compile'
        if not compiler.is_file():
            self.skipTest('Luau compiler not installed')
        for file in sorted((ROOT / 'lune_envlogger').glob('*.luau')):
            result = subprocess.run([str(compiler), str(file)],
                                    capture_output=True, timeout=15)
            self.assertEqual(result.returncode, 0, result.stderr.decode('utf-8', 'replace'))
