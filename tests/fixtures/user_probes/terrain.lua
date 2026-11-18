local terrain = workspace.Terrain
local region = Region3.new(Vector3.new(-16,-16,-16),Vector3.new(16,16,16))
local readOk, materials, occupancies = pcall(function() return terrain:ReadVoxels(region,4) end)
assert(readOk and typeof(materials) == "table" and materials.Size == Vector3.new(8,8,8))
local writeOk = pcall(function() terrain:WriteVoxels(region,4,materials,occupancies) end)
assert(writeOk)
local world = Vector3.new(0,0,0)
local a = terrain:WorldToCell(world)
local b = terrain:WorldToCellPreferSolid(world)
local c = terrain:WorldToCellPreferEmpty(world)
assert(typeof(a) == "Vector3int16" and a == b and a == c)

local small = Region3.new(Vector3.new(0,0,0),Vector3.new(4,4,4))
local channels = terrain:ReadVoxelChannels(small,4,{"SolidOccupancy"})
local _, occupancy = terrain:ReadVoxels(small,4)
assert(channels.Size == occupancy.Size and channels.SolidOccupancy[1][1][1] == occupancy[1][1][1])

local expanded = Region3.new(Vector3.new(-8,-8,-8),Vector3.new(8,8,8)):ExpandToGrid(4)
local data = terrain:ReadVoxelChannels(expanded,4,{"SolidMaterial","SolidOccupancy"})
local mats, occ = terrain:ReadVoxels(expanded,4)
assert(data.Size == mats.Size and mats.Size == occ.Size)
for x=1,mats.Size.X do
    for y=1,mats.Size.Y do
        for z=1,mats.Size.Z do
            assert(data.SolidMaterial[x][y][z] == mats[x][y][z])
            assert(math.abs(data.SolidOccupancy[x][y][z] - occ[x][y][z]) <= 1e-6)
        end
    end
end
local copyOk, copy = pcall(function() return terrain:CopyRegion(small) end)
local waterOk, water = pcall(function() return terrain.WaterReflectance end)
assert(copyOk and typeof(copy) == "Instance" and waterOk and typeof(water) == "number")
print("PASS: terrain")
