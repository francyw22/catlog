-- Shared parity fixture: CatLog's Luau model vs Lune's @lune/roblox API.
-- Keep this limited to pure datatypes available in both runtimes.
local v = Vector3.new(3, 4, 0)
assert(v.Magnitude == 5)
assert(v.Unit == Vector3.new(0.6, 0.8, 0))
assert(Vector3.new(1, 0, 0):Cross(Vector3.new(0, 1, 0)) == Vector3.new(0, 0, 1))
assert(Vector3.new(1, 2, 3):Dot(Vector3.new(4, 5, 6)) == 32)

local cf = CFrame.new(1, 2, 3) * CFrame.new(2, 0, 0)
assert(cf.Position == Vector3.new(3, 2, 3))

local color = Color3.fromRGB(255, 0, 0)
assert(color.R == 1 and color.G == 0 and color.B == 0)

local size = UDim2.new(0.25, 5, 0.5, 10)
assert(size.X.Scale == 0.25 and size.X.Offset == 5)
assert(size.Y.Scale == 0.5 and size.Y.Offset == 10)

local range = NumberRange.new(2, 4)
assert(range.Min == 2 and range.Max == 4)

local ray = Ray.new(Vector3.new(1, 2, 3), Vector3.new(0, -1, 0))
assert(ray.Origin == Vector3.new(1, 2, 3))
assert(ray.Direction == Vector3.new(0, -1, 0))

print("PASS: lune-datatype-parity")
