local a, b = Instance.new("Part"), Instance.new("Part")
a.Shape = Enum.PartType.Ball
a.Size, b.Size = Vector3.one * 10, Vector3.one
b.Anchored, a.Anchored = true, true
a.CFrame = CFrame.new(73191,81371,91723)
b.CFrame = a.CFrame * CFrame.new(4.4,4.4,4.4)
a.Parent, b.Parent = workspace, workspace
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include
overlap.FilterDescendantsInstances = { b }
local bounds = table.find(workspace:GetPartBoundsInBox(a.CFrame,a.Size,overlap),b) ~= nil
local exact = table.find(workspace:GetPartsInPart(a,overlap),b) ~= nil
assert(bounds and not exact)
a:Destroy(); b:Destroy()

local c, d = Instance.new("Part"), Instance.new("Part")
c.Anchored, d.Anchored = true, true
c.CFrame, d.CFrame = CFrame.new(71371,48193,62719), CFrame.new(71371,48193,62719)
c.Parent, d.Parent = workspace, workspace
local ray = RaycastParams.new()
ray.FilterType, ray.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { d }
local op = OverlapParams.new()
op.FilterType, op.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { d }
local intersects = table.find(workspace:GetPartsInPart(c,op),d) ~= nil
local cast = workspace:Shapecast(c,Vector3.new(0,0,0.1),ray)
assert(intersects and cast == nil)
c:Destroy(); d:Destroy()
print("PASS: spatial-queries")
