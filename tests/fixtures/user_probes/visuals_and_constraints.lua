local atmosphere, clouds, beam = Instance.new("Atmosphere"), Instance.new("Clouds"), Instance.new("Beam")
local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
local part = Instance.new("Part")
part.Anchored = true
part.Position = Vector3.new(0, 7000, 0)
part.Parent = workspace
a0.Parent, a1.Parent, beam.Attachment0, beam.Attachment1, beam.Parent = part, part, a0, a1, part
atmosphere.Density, clouds.Cover, beam.Width0, beam.Width1 = 0.45, 0.65, 2.5, 1.5
local bufferOk, b = pcall(function() return buffer.create(16) end)
local guidOk, guid = pcall(function() return game:GetService("HttpService"):GenerateGUID(false) end)
assert(atmosphere.Density == 0.45 and clouds.Cover == 0.65)
assert(beam.Attachment0 == a0 and bufferOk and buffer.len(b) == 16)
assert(guidOk and typeof(guid) == "string" and #guid == 36)
part:Destroy(); atmosphere:Destroy(); clouds:Destroy()

local ik = Instance.new("IKControl")
local constraint = Instance.new("AnimationConstraint")
local wrap = Instance.new("WrapLayer")
local bone = Instance.new("Bone")
local root, target = Instance.new("Part"), Instance.new("Part")
root.CFrame, target.CFrame = CFrame.new(0,10,0), CFrame.new(0,15,0)
root.Parent, target.Parent = workspace, workspace
ik.Type, ik.Weight, ik.Target, ik.EndEffector = Enum.IKControlType.Transform, 0.85, target, bone
constraint.IsKinematic = true
wrap.ShrinkFactor, wrap.Puffiness = 0.5, 0.25
local parentOk = pcall(function()
    ik.Parent, constraint.Parent, wrap.Parent, bone.Parent = root, root, root, root
end)
assert(parentOk)
assert(ik.Type == Enum.IKControlType.Transform and ik.Weight == 0.85 and ik.Target == target and ik.EndEffector == bone)
assert(constraint.IsKinematic and wrap.ShrinkFactor == 0.5 and wrap.Puffiness == 0.25)
assert(typeof(ik.SmoothTime) == "number" and typeof(wrap.Order) == "number")
root:Destroy(); target:Destroy()
print("PASS: visuals-and-constraints")
