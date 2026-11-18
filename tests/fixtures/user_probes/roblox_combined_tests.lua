--[[
  Roblox Lua environment tests
  Combined from the supplied snippets.
  Duplicate tests removed.
  Each test runs independently so one failure does not stop the rest.
  Results:
    DTC = test condition detected
    UD  = test condition not detected
    PASS/FAIL = general API or behavior test
]]

local results = {}

local function runTest(name, callback)
    local ok, result = pcall(callback)
    if not ok then
        results[#results + 1] = {name = name, status = "ERROR", detail = tostring(result)}
        warn("[ERROR] " .. name .. ": " .. tostring(result))
        return
    end

    local status = tostring(result)
    results[#results + 1] = {name = name, status = status}
    print("[" .. status .. "] " .. name)
end

-- 1. Workspace replication alias
runTest("NextGenerationReplicationAlias", function()
    local ok, value = pcall(function()
        return game:GetService("Workspace").NextGenerationReplicationAlias
    end)
    return ok and value ~= nil and "DTC" or "UD"
end)

-- 2. Instance creation, parenting and destruction
runTest("Folder lifecycle", function()
    local HttpService = game:GetService("HttpService")
    local folder = Instance.new("Folder")
    folder.Name = HttpService:GenerateGUID(true)
    folder.Parent = workspace

    assert(folder.Parent == workspace, "Parent assignment failed")
    folder:Destroy()
    assert(folder.Parent == nil, "Folder destruction failed")
    return "PASS"
end)

-- 3. Players iteration
runTest("Players:GetPlayers iteration", function()
    for _, player in ipairs(game:GetService("Players"):GetPlayers()) do
        print(player)
    end
    return "PASS"
end)

-- 4. Global environment / string behavior
runTest("Global environment check", function()
    if string.sub(tostring({}), 8, 15) == string.sub(tostring({}), 8, 15) or not game then
        _G.environment_test_value = math.random()
        print("Environment condition triggered")
        return "UD"
    end
    print("pass")
    return "PASS"
end)

-- Debug API checks intentionally excluded per confirmed Roblox behavior.

-- 6. GuiService.TouchControlsEnabled
runTest("TouchControlsEnabled property", function()
    local guiService = game:GetService("GuiService")
    local ok, value = pcall(function()
        return guiService.TouchControlsEnabled
    end)

    local state = "UD"
    if ok and value ~= nil then
        local setOk, setErr = pcall(function()
            guiService.TouchControlsEnabled = "__invalid_test_type__"
        end)

        if not setOk then
            local err = tostring(setErr):lower()
            if not string.find(err, "not a valid member")
                and string.find(err, "boolean") then
                state = "DTC"
            end
        end
    end
    return state
end)

-- 7. Terrain ReadVoxelChannels compared with ReadVoxels
runTest("Terrain voxel channel comparison", function()
    local terrain = workspace.Terrain
    local region = Region3.new(
        Vector3.new(-8, -8, -8),
        Vector3.new(8, 8, 8)
    ):ExpandToGrid(4)

    local channels = terrain:ReadVoxelChannels(
        region, 4, {"SolidMaterial", "SolidOccupancy"}
    )
    local materials, occupancy = terrain:ReadVoxels(region, 4)

    local bad = channels.Size ~= materials.Size or materials.Size ~= occupancy.Size

    for x = 1, materials.Size.X do
        for y = 1, materials.Size.Y do
            for z = 1, materials.Size.Z do
                bad = bad
                    or channels.SolidMaterial[x][y][z] ~= materials[x][y][z]
                    or math.abs(
                        channels.SolidOccupancy[x][y][z] - occupancy[x][y][z]
                    ) > 1e-6
            end
        end
    end

    return bad and "DTC" or "UD"
end)

-- 8. Terrain SolidOccupancy comparison
runTest("Terrain SolidOccupancy comparison", function()
    local terrain = workspace.Terrain
    local region = Region3.new(Vector3.new(0, 0, 0), Vector3.new(4, 4, 4))
    local channels = terrain:ReadVoxelChannels(region, 4, {"SolidOccupancy"})
    local _, voxels = terrain:ReadVoxels(region, 4)

    local dtc = typeof(channels.Size) ~= "Vector3"
        or typeof(voxels.Size) ~= "Vector3"
        or channels.Size ~= voxels.Size
        or math.abs(channels.SolidOccupancy[1][1][1] - voxels[1][1][1]) > 1e-6

    return dtc and "DTC" or "UD"
end)

-- 9. GuiService.PreferredTransparency
runTest("PreferredTransparency property", function()
    local guiService = game:GetService("GuiService")
    local ok, value = pcall(function()
        return guiService.PreferredTransparency
    end)

    local state = "UD"
    if ok and value ~= nil then
        local setOk, setErr = pcall(function()
            guiService.PreferredTransparency = "__invalid_test_type__"
        end)

        if not setOk then
            local err = tostring(setErr):lower()
            if not string.find(err, "not a valid member")
                and (
                    string.find(err, "float")
                    or string.find(err, "number")
                    or string.find(err, "cannot assign")
                ) then
                state = "DTC"
            end
        end
    end
    return state
end)

-- 10. Roblox datatype and constructor checks
runTest("Roblox datatype constructors", function()
    local function expect(condition, message)
        if not condition then
            error(message)
        end
    end

    local numberRange = NumberRange.new(10, 50)
    expect(typeof(numberRange) == "NumberRange", "NumberRange type")
    expect(numberRange.Min == 10 and numberRange.Max == 50, "NumberRange values")

    local faces = Faces.new(Enum.NormalId.Top, Enum.NormalId.Left)
    expect(typeof(faces) == "Faces", "Faces type")
    expect(faces.Top and faces.Left and not faces.Right, "Faces values")

    local tween = TweenInfo.new(1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 3, true, 0.2)
    expect(typeof(tween) == "TweenInfo", "TweenInfo type")
    expect(
        math.abs(tween.Time - 1.5) <= 0.01
        and tween.EasingStyle == Enum.EasingStyle.Quad
        and tween.EasingDirection == Enum.EasingDirection.Out
        and tween.RepeatCount == 3
        and tween.Reverses
        and math.abs(tween.DelayTime - 0.2) <= 0.01,
        "TweenInfo values"
    )

    local font = Font.fromName("BuilderSans", Enum.FontWeight.Bold, Enum.FontStyle.Italic)
    expect(typeof(font) == "Font", "Font type")
    expect(font.Weight == Enum.FontWeight.Bold and font.Style == Enum.FontStyle.Italic, "Font values")

    local catalog = CatalogSearchParams.new()
    expect(typeof(catalog) == "CatalogSearchParams", "CatalogSearchParams type")
    catalog.MinPrice = 100
    catalog.SearchKeyword = "test"
    expect(catalog.MinPrice == 100 and catalog.SearchKeyword == "test", "CatalogSearchParams values")

    local rect = Rect.new(10, 20, 110, 120)
    expect(typeof(rect) == "Rect", "Rect type")
    expect(rect.Width == 100 and rect.Height == 100 and rect.Min == Vector2.new(10, 20), "Rect values")

    local vector2int16 = Vector2int16.new(10, 20)
    expect(typeof(vector2int16) == "Vector2int16", "Vector2int16 type")
    expect(vector2int16.X == 10 and vector2int16.Y == 20, "Vector2int16 values")

    local numberKeypoint = NumberSequenceKeypoint.new(0.5, 10, 2)
    expect(typeof(numberKeypoint) == "NumberSequenceKeypoint", "NumberSequenceKeypoint type")
    expect(
        math.abs(numberKeypoint.Time - 0.5) <= 0.01
        and math.abs(numberKeypoint.Value - 10) <= 0.01
        and math.abs(numberKeypoint.Envelope - 2) <= 0.01,
        "NumberSequenceKeypoint values"
    )

    local colorKeypoint = ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 0, 0))
    expect(typeof(colorKeypoint) == "ColorSequenceKeypoint", "ColorSequenceKeypoint type")
    expect(
        math.abs(colorKeypoint.Time - 0.5) <= 0.01
        and colorKeypoint.Value == Color3.fromRGB(255, 0, 0),
        "ColorSequenceKeypoint values"
    )

    local date = DateTime.fromIsoDate("2026-01-01T00:00:00Z")
    expect(typeof(date) == "DateTime", "DateTime type")
    local universal = date:ToUniversalTime()
    expect(universal.Year == 2026 and universal.Month == 1, "DateTime values")

    local region = Region3.new(Vector3.new(0, 0, 0), Vector3.new(10, 10, 10))
    expect(typeof(region) == "Region3" and region.Size == Vector3.new(10, 10, 10), "Region3")

    local regionInt16 = Region3int16.new(
        Vector3int16.new(0, 0, 0),
        Vector3int16.new(10, 10, 10)
    )
    expect(typeof(regionInt16) == "Region3int16", "Region3int16 type")
    expect(
        regionInt16.Min == Vector3int16.new(0, 0, 0)
        and regionInt16.Max == Vector3int16.new(10, 10, 10),
        "Region3int16 values"
    )

    local physical = PhysicalProperties.new(2, 0.5, 0.3, 1, 1)
    expect(typeof(physical) == "PhysicalProperties", "PhysicalProperties type")
    expect(
        math.abs(physical.Density - 2) <= 0.01
        and math.abs(physical.Friction - 0.5) <= 0.01
        and math.abs(physical.Elasticity - 0.3) <= 0.01,
        "PhysicalProperties values"
    )

    local udim = UDim.new(0.5, 10)
    expect(typeof(udim) == "UDim", "UDim type")
    expect(math.abs(udim.Scale - 0.5) <= 0.01 and udim.Offset == 10, "UDim values")

    local udim2 = UDim2.new(0.25, 5, 0.75, 15)
    expect(typeof(udim2) == "UDim2", "UDim2 type")
    expect(
        math.abs(udim2.X.Scale - 0.25) <= 0.01
        and udim2.X.Offset == 5
        and math.abs(udim2.Y.Scale - 0.75) <= 0.01
        and udim2.Y.Offset == 15,
        "UDim2 values"
    )

    local cframe = CFrame.new(1, 2, 3)
    expect(typeof(cframe) == "CFrame", "CFrame type")
    expect(
        cframe.X == 1 and cframe.Y == 2 and cframe.Z == 3
        and cframe.Position == Vector3.new(1, 2, 3),
        "CFrame values"
    )

    local angles = CFrame.Angles(math.rad(45), 0, 0)
    local rx = angles:ToEulerAnglesXYZ()
    expect(math.abs(rx - math.rad(45)) <= 0.05, "CFrame angle conversion")

    local vector3 = Vector3.new(3, 4, 0)
    expect(math.abs(vector3.Magnitude - 5) <= 0.01, "Vector3 magnitude")
    expect(math.abs(vector3.Unit.Magnitude - 1) <= 0.01, "Vector3 unit")
    expect(
        Vector3.new(1, 0, 0):Cross(Vector3.new(0, 1, 0)) == Vector3.new(0, 0, 1),
        "Vector3 cross"
    )
    expect(Vector3.new(1, 2, 3):Dot(Vector3.new(4, 5, 6)) == 32, "Vector3 dot")

    local vector2 = Vector2.new(3, 4)
    expect(math.abs(vector2.Magnitude - 5) <= 0.01, "Vector2 magnitude")

    local red = Color3.fromRGB(255, 0, 0)
    expect(
        math.abs(red.R - 1) <= 0.01 and red.G == 0 and red.B == 0,
        "Color3 RGB"
    )
    local hue, saturation, value = red:ToHSV()
    local hueDistance = math.min(math.abs(hue), math.abs(hue - 1))
    expect(hueDistance <= 0.05 and math.abs(saturation - 1) <= 0.05 and math.abs(value - 1) <= 0.05, "Color3 HSV")

    local brickColor = BrickColor.new("Bright red")
    expect(typeof(brickColor) == "BrickColor" and brickColor.Name == "Bright red", "BrickColor")

    local ray = Ray.new(Vector3.new(0, 5, 0), Vector3.new(0, -1, 0))
    expect(typeof(ray) == "Ray", "Ray type")
    expect(
        ray.Origin == Vector3.new(0, 5, 0)
        and ray.Direction == Vector3.new(0, -1, 0),
        "Ray values"
    )

    local random = Random.new(42)
    expect(typeof(random) == "Random", "Random type")
    local integer = random:NextInteger(1, 10)
    expect(integer >= 1 and integer <= 10, "Random integer range")
    local decimal = random:NextNumber()
    expect(decimal >= 0 and decimal <= 1, "Random number range")

    local axes = Axes.new(Enum.Axis.X, Enum.Axis.Y)
    expect(typeof(axes) == "Axes", "Axes type")
    expect(axes.X and axes.Y and not axes.Z, "Axes values")

    local waypoint = PathWaypoint.new(Vector3.new(1, 1, 1), Enum.PathWaypointAction.Walk)
    expect(typeof(waypoint) == "PathWaypoint", "PathWaypoint type")
    expect(
        waypoint.Position == Vector3.new(1, 1, 1)
        and waypoint.Action == Enum.PathWaypointAction.Walk,
        "PathWaypoint values"
    )

    local overlap = OverlapParams.new()
    expect(typeof(overlap) == "OverlapParams", "OverlapParams type")
    overlap.MaxParts = 50
    expect(overlap.MaxParts == 50, "OverlapParams property")

    local raycast = RaycastParams.new()
    expect(typeof(raycast) == "RaycastParams", "RaycastParams type")
    raycast.IgnoreWater = true
    expect(raycast.IgnoreWater, "RaycastParams property")

    local part = Instance.new("Part")
    expect(typeof(part) == "Instance" and part.ClassName == "Part" and part:IsA("BasePart"), "Part instance")
    part.Size = Vector3.new(2, 2, 2)
    expect(part.Size == Vector3.new(2, 2, 2), "Part size")
    part:Destroy()

    local keyCode = Enum.KeyCode.A
    expect(typeof(keyCode) == "EnumItem", "EnumItem type")
    expect(keyCode.Name == "A" and keyCode.EnumType == Enum.KeyCode, "EnumItem values")

    local vector3int16 = Vector3int16.new(1, 2, 3)
    expect(typeof(vector3int16) == "Vector3int16", "Vector3int16 type")
    expect(
        vector3int16.X == 1 and vector3int16.Y == 2 and vector3int16.Z == 3,
        "Vector3int16 values"
    )

    local numberSequence = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0),
        NumberSequenceKeypoint.new(1, 10)
    })
    expect(typeof(numberSequence) == "NumberSequence" and #numberSequence.Keypoints == 2, "NumberSequence")

    local worldVector = CFrame.new(0, 0, 0):VectorToWorldSpace(Vector3.new(1, 0, 0))
    expect(worldVector == Vector3.new(1, 0, 0), "VectorToWorldSpace")

    local now = DateTime.now()
    expect(typeof(now) == "DateTime" and type(now.UnixTimestamp) == "number", "DateTime.now")

    local catalog2 = CatalogSearchParams.new()
    catalog2.SortType = Enum.CatalogSortType.Relevance
    catalog2.CategoryFilter = Enum.CatalogCategoryFilter.Collectibles
    expect(catalog2.SortType == Enum.CatalogSortType.Relevance, "Catalog sort type")

    return "PASS"
end)

-- 11. Terrain CopyRegion and WaterReflectance
runTest("Terrain CopyRegion and WaterReflectance", function()
    local terrain = workspace.Terrain
    local region = Region3.new(Vector3.new(0, 0, 0), Vector3.new(4, 4, 4))

    local copyOk, copyResult = pcall(function()
        return terrain:CopyRegion(region)
    end)
    local propertyOk, waterReflectance = pcall(function()
        return terrain.WaterReflectance
    end)

    local failed = not copyOk
        or copyResult == nil
        or typeof(copyResult) ~= "Instance"
        or not propertyOk
        or typeof(waterReflectance) ~= "number"

    return failed and "UD" or "DTC"
end)

-- 12. GetPartsInPart and Shapecast behavior
runTest("GetPartsInPart and Shapecast", function()
    local partA = Instance.new("Part")
    local partB = Instance.new("Part")
    partA.Anchored = true
    partB.Anchored = true
    partA.CFrame = CFrame.new(71371, 48193, 62719)
    partB.CFrame = partA.CFrame
    partA.Parent = workspace
    partB.Parent = workspace

    local ok, result = pcall(function()
        local rayParams = RaycastParams.new()
        rayParams.FilterType = Enum.RaycastFilterType.Include
        rayParams.FilterDescendantsInstances = {partB}

        local overlapParams = OverlapParams.new()
        overlapParams.FilterType = Enum.RaycastFilterType.Include
        overlapParams.FilterDescendantsInstances = {partB}

        local found = table.find(workspace:GetPartsInPart(partA, overlapParams), partB) ~= nil
        local castResult = workspace:Shapecast(partA, Vector3.new(0, 0, 0.1), rayParams)
        return found and castResult == nil
    end)

    partA:Destroy()
    partB:Destroy()

    return ok and result and "UD" or "DTC"
end)

-- 13. Terrain voxel read/write and cell conversion
runTest("Terrain voxel read/write and WorldToCell", function()
    local terrain = workspace.Terrain
    local region = Region3.new(
        Vector3.new(-16, -16, -16),
        Vector3.new(16, 16, 16)
    )

    local readOk, voxels = pcall(function()
        return terrain:ReadVoxels(region, 4)
    end)
    local writeOk = pcall(function()
        return terrain:WriteVoxels(region, 4, voxels, voxels)
    end)
    local worldOk, worldCell = pcall(function()
        return terrain:WorldToCell(Vector3.new(0, 0, 0))
    end)
    local solidOk, solidCell = pcall(function()
        return terrain:WorldToCellPreferSolid(Vector3.new(0, 0, 0))
    end)
    local emptyOk, emptyCell = pcall(function()
        return terrain:WorldToCellPreferEmpty(Vector3.new(0, 0, 0))
    end)

    local failed = not readOk
        or typeof(voxels) ~= "table"
        or not voxels.Size
        or not writeOk
        or not worldOk
        or typeof(worldCell) ~= "Vector3int16"
        or not solidOk
        or typeof(solidCell) ~= "Vector3int16"
        or not emptyOk
        or typeof(emptyCell) ~= "Vector3int16"
        or worldCell ~= solidCell
        or worldCell ~= emptyCell

    return failed and "UD" or "DTC"
end)

-- 14. GetPartBoundsInBox versus GetPartsInPart
runTest("GetPartBoundsInBox versus GetPartsInPart", function()
    local partA = Instance.new("Part")
    local partB = Instance.new("Part")
    partA.Shape = Enum.PartType.Ball
    partA.Size = Vector3.one * 10
    partA.Anchored = true
    partB.Size = Vector3.one
    partB.Anchored = true
    partA.CFrame = CFrame.new(73191, 81371, 91723)
    partB.CFrame = partA.CFrame * CFrame.new(4.4, 4.4, 4.4)
    partA.Parent = workspace
    partB.Parent = workspace

    local ok, boundsFound, exactFound = pcall(function()
        local overlap = OverlapParams.new()
        overlap.FilterType = Enum.RaycastFilterType.Include
        overlap.FilterDescendantsInstances = {partB}

        local bounds = table.find(
            workspace:GetPartBoundsInBox(partA.CFrame, partA.Size, overlap),
            partB
        ) ~= nil
        local exact = table.find(workspace:GetPartsInPart(partA, overlap), partB) ~= nil
        return bounds, exact
    end)

    partA:Destroy()
    partB:Destroy()

    return ok and boundsFound and not exactFound and "UD" or "DTC"
end)

-- 15. IKControl, AnimationConstraint, WrapLayer and Bone
runTest("IKControl and related instances", function()
    local ik = Instance.new("IKControl")
    local animationConstraint = Instance.new("AnimationConstraint")
    local wrapLayer = Instance.new("WrapLayer")
    local bone = Instance.new("Bone")
    local partA = Instance.new("Part")
    local partB = Instance.new("Part")

    local ok, result = pcall(function()
        partA.CFrame = CFrame.new(0, 10, 0)
        partB.CFrame = CFrame.new(0, 15, 0)
        partA.Parent = workspace
        partB.Parent = workspace

        ik.Type = Enum.IKControlType.Transform
        ik.Weight = 0.85
        ik.Target = partB
        ik.EndEffector = bone

        animationConstraint.IsKinematic = true
        wrapLayer.ShrinkFactor = 0.5
        wrapLayer.Puffiness = 0.25

        ik.Parent = partA
        animationConstraint.Parent = partA
        wrapLayer.Parent = partA
        bone.Parent = partA

        local valuesMatch = ik.Type == Enum.IKControlType.Transform
            and ik.Weight == 0.85
            and ik.Target == partB
            and ik.EndEffector == bone
            and animationConstraint.IsKinematic
            and wrapLayer.ShrinkFactor == 0.5
            and wrapLayer.Puffiness == 0.25

        local propertiesExist = typeof(ik.SmoothTime) == "number"
            and typeof(wrapLayer.Order) == "number"

        return valuesMatch and propertiesExist
    end)

    partA:Destroy()
    partB:Destroy()

    return ok and result and "DTC" or "UD"
end)

-- 16. Atmosphere, Clouds, Beam, buffer and GUID
runTest("Atmosphere, Clouds, Beam, buffer and GUID", function()
    local atmosphere = Instance.new("Atmosphere")
    local clouds = Instance.new("Clouds")
    local beam = Instance.new("Beam")
    local attachment0 = Instance.new("Attachment")
    local attachment1 = Instance.new("Attachment")
    local part = Instance.new("Part")

    local ok, result = pcall(function()
        part.Anchored = true
        part.Position = Vector3.new(0, 7000, 0)
        part.Parent = workspace

        attachment0.Parent = part
        attachment1.Parent = part
        beam.Attachment0 = attachment0
        beam.Attachment1 = attachment1
        beam.Parent = part

        atmosphere.Density = 0.45
        clouds.Cover = 0.65
        beam.Width0 = 2.5
        beam.Width1 = 1.5

        local bufferOk, data = pcall(function()
            return buffer.create(16)
        end)
        local guidOk = pcall(function()
            return game:GetService("HttpService"):GenerateGUID(false)
        end)

        return atmosphere.Density == 0.45
            and clouds.Cover == 0.65
            and beam.Attachment0 == attachment0
            and bufferOk
            and buffer.len(data) == 16
            and guidOk
    end)

    part:Destroy()
    atmosphere:Destroy()
    clouds:Destroy()

    return ok and result and "DTC" or "UD"
end)

-- Summary
print("")
print("========== TEST SUMMARY ==========")

local passCount, dtcCount, errorCount = 0, 0, 0
local passNames, dtcNames, failedNames = {}, {}, {}

for _, result in ipairs(results) do
    if result.status == "PASS" or result.status == "UD" then
        passCount += 1
        passNames[#passNames + 1] = result.name .. " (" .. result.status .. ")"
    elseif result.status == "DTC" then
        dtcCount += 1
        dtcNames[#dtcNames + 1] = result.name
    else
        errorCount += 1
        failedNames[#failedNames + 1] = result.name .. " (ERROR: " .. tostring(result.detail or "unknown") .. ")"
    end
end

print("Total tests: " .. #results)
print("PASS (including UD): " .. passCount)
print("DTC: " .. dtcCount)
print("Failed (ERROR): " .. errorCount)

print("")
print("---------- PASSED TESTS ----------")
if #passNames == 0 then
    print("None")
else
    for _, name in ipairs(passNames) do
        print("PASS: " .. name)
    end
end

print("")
print("----------- DTC TESTS ------------")
if #dtcNames == 0 then
    print("None")
else
    for _, name in ipairs(dtcNames) do
        print("DTC: " .. name)
    end
end

print("")
print("----------- FAILED TESTS ---------")
if #failedNames == 0 then
    print("None")
else
    for _, name in ipairs(failedNames) do
        print("FAILED: " .. name)
    end
end

print("==================================")
