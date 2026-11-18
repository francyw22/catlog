local a = buffer.create(32)
buffer.writef64(a, 0, 123456.7891011)
buffer.writeu32(a, 8, 4294967295)
assert(buffer.readf64(a, 0) == 123456.7891011)
assert(buffer.readu32(a, 8) == 4294967295)

local value = Instance.new("Vector3Value")
value.Value = Vector3.new(math.huge, -math.huge, 0/0)
local clampOk, clamped = pcall(function() return math.clamp(value.Value.X, 0, 10) end)
-- Luau's documented clamp semantics clamp +infinity to the upper bound.
assert(clampOk and clamped == 10)
assert(value.Value.Z ~= value.Value.Z)

local part = Instance.new("Part")
local joint = Instance.new("BallSocketConstraint")
local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
a0.Parent, a1.Parent = part, part
joint.Attachment0, joint.Attachment1, joint.Parent = a0, a1, part
part.Parent = workspace
assert(joint.Attachment0 == a0 and joint.Attachment1 == a1 and joint.Parent == part)
value:Destroy()
part:Destroy()

local ok, err = pcall(function()
    return game:GetService("StarterPlayer").EnableSLIMAvatars
end)
assert(not ok and string.find(tostring(err), "not a valid member", 1, true))
print("PASS: values-and-members")
