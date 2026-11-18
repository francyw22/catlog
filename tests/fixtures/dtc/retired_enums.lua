-- verbatim from the user's '4k dtc' (checks 942, 1284, 2167, 3316, 3320, 3321)
local zalk = {}
local function addCheck(func) table.insert(zalk, func) end
addCheck(function() local enumObj = Enum.AssetType
if not enumObj then return false end
local item = enumObj.VoxelFragment
if not item then return false end
if item.Value == nil then return false end
if tostring(item) ~= 'Enum.AssetType.VoxelFragment' then return false end
return true
 end)
addCheck(function() local enumObj = Enum.CollisionFidelity
if not enumObj then return false end
local item = enumObj.Scalable
if not item then return false end
if item.Value == nil then return false end
if tostring(item) ~= 'Enum.CollisionFidelity.Scalable' then return false end
return true
 end)
addCheck(function() local enumObj = Enum.KeyCode
if not enumObj then return false end
local item = enumObj.Unknown
if not item then return false end
if item.Value == nil then return false end
if tostring(item) ~= 'Enum.KeyCode.Unknown' then return false end
return true
 end)
addCheck(function() local enumObj = Enum.SlimTintMode
if not enumObj then return false end
local item = enumObj.LOD
if not item then return false end
if item.Value == nil then return false end
if tostring(item) ~= 'Enum.SlimTintMode.LOD' then return false end
return true
 end)
addCheck(function() local enumObj = Enum.SlimTintMode
if not enumObj then return false end
local item = enumObj.Zone
if not item then return false end
if item.Value == nil then return false end
if tostring(item) ~= 'Enum.SlimTintMode.Zone' then return false end
return true
 end)
addCheck(function() local enumObj = Enum.SolidPrimitiveType
if not enumObj then return false end
local item = enumObj.Capsule
if not item then return false end
if item.Value == nil then return false end
if tostring(item) ~= 'Enum.SolidPrimitiveType.Capsule' then return false end
return true
 end)
local bad = 0
for _, f in ipairs(zalk) do local ok, r = pcall(f) if not (ok and r) then bad = bad + 1 end end
print(bad == 0 and 'dtc' or 'ud')
