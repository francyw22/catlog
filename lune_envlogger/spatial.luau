--!nocheck
-- Partial spatial queries for the mock. Parts are treated as oriented boxes;
-- terrain, mesh collision geometry and physical simulation are not modeled.
local Spatial = {}

function Spatial.new(deps, api)
    local Vector3, enum = deps.roblox.Vector3, deps.roblox.Enum
    local paramsState = {}
    local function makeParams(kind)
        local obj = newproxy(true)
        local mt = getmetatable(obj)
        local state = {
            FilterType=enum.RaycastFilterType.Exclude, FilterDescendantsInstances={},
            CollisionGroup='Default', RespectCanCollide=false, BruteForceAllSlow=false,
        }
        if kind == 'RaycastParams' then state.IgnoreWater = false else state.MaxParts = 0; state.Tolerance = 0 end
        paramsState[obj], api.mockTypes[obj] = state, kind
        mt.__index = function(_, key)
            local value = state[key]
            if value == nil then error(key .. ' is not a valid member of ' .. kind, 2) end
            if key == 'FilterDescendantsInstances' then return table.clone(value) end
            return value
        end
        mt.__newindex = function(_, key, value)
            if state[key] == nil then error(key .. ' is not a valid member of ' .. kind, 2) end
            if key == 'FilterDescendantsInstances' then
                assert(type(value) == 'table', 'filter must be an array of Instances')
                local copy = {}
                for i, item in ipairs(value) do
                    assert(api.objects[item], 'filter must contain Instances')
                    copy[i] = item
                end
                state[key] = copy
            elseif key == 'FilterType' then
                assert(deps.typeof(value) == 'EnumItem' and value.EnumType == enum.RaycastFilterType,
                    'FilterType must be a RaycastFilterType')
                state[key] = value
            else
                assert(type(value) == type(state[key]), 'invalid parameter type')
                if key == 'MaxParts' then assert(value >= 0 and value < math.huge and value % 1 == 0, 'invalid MaxParts') end
                if key == 'Tolerance' then assert(value == value and value >= 0 and value < math.huge, 'invalid Tolerance') end
                state[key] = value
            end
        end
        mt.__metatable = 'locked'
        return obj
    end
    local raycastParams = {new=function() return makeParams('RaycastParams') end}
    local overlapParams = {new=function() return makeParams('OverlapParams') end}
    local function validateParams(value, kind)
        if value == nil then return nil end
        assert(api.mockTypes[value] == kind and paramsState[value], 'invalid query parameters')
        local state = paramsState[value]
        api.collisionGroups.requireGroup(state.CollisionGroup)
        return state
    end
    local function allowed(obj, state)
        local prop = api.properties[obj]
        if not api.collisionGroups.collidable(state and state.CollisionGroup or 'Default', prop.CollisionGroup or 'Default') then
            return false
        end
        if state and state.RespectCanCollide then
            if prop.CanCollide == false then return false end
        elseif prop.CanQuery == false then return false end
        if not state then return true end
        local matches = false
        for _, filter in ipairs(state.FilterDescendantsInstances) do
            local current = obj
            while current do
                if current == filter then matches = true; break end
                current = api.parents[current]
            end
            if matches then break end
        end
        if state.FilterType == enum.RaycastFilterType.Include then return matches end
        return not matches
    end
    local function result(part, position, normal, distance)
        local obj = newproxy(true)
        local data = {Instance=part, Position=position, Normal=normal, Distance=distance,
                      Material=api.properties[part].Material or enum.Material.Plastic}
        api.mockTypes[obj] = 'RaycastResult'
        local mt = getmetatable(obj)
        mt.__index = function(_, key)
            if data[key] == nil then error(key .. ' is not a valid member of RaycastResult', 2) end
            return data[key]
        end
        mt.__newindex = function() error('RaycastResult is read only', 2) end
        mt.__metatable = 'locked'
        return obj
    end
    local function rayBox(frame, size, origin, direction)
        local p = frame:PointToObjectSpace(origin)
        local d = frame:VectorToObjectSpace(direction)
        local lo, hi, enterNormal, exitNormal = 0, 1, nil, nil
        local axes = {
            {p.X, d.X, size.X / 2, Vector3.new(1, 0, 0)},
            {p.Y, d.Y, size.Y / 2, Vector3.new(0, 1, 0)},
            {p.Z, d.Z, size.Z / 2, Vector3.new(0, 0, 1)},
        }
        for _, axis in ipairs(axes) do
            local pos, dir, half, unit = axis[1], axis[2], axis[3], axis[4]
            if math.abs(dir) < 1e-12 then
                if pos < -half or pos > half then return nil end
            else
                local a, b = (-half - pos) / dir, (half - pos) / dir
                local na, nb = -unit, unit
                if a > b then a, b, na, nb = b, a, nb, na end
                if a > lo then lo, enterNormal = a, na end
                if b < hi then hi, exitNormal = b, nb end
                if lo > hi then return nil end
            end
        end
        local fraction, normal = lo, enterNormal
        if not normal then fraction, normal = hi, exitNormal end
        if not normal or fraction < 0 or fraction > 1 then return nil end
        return fraction, frame:VectorToWorldSpace(normal)
    end
    local function candidates(root, state)
        local out = {}
        for _, obj in ipairs(api.getDescendants(root)) do
            if api.isA(obj, 'BasePart') and api.objects[obj] ~= 'Terrain' and allowed(obj, state) then
                table.insert(out, obj)
            end
        end
        return out
    end
    local function raycast(root, origin, direction, parameters)
        assert(api.typeof(origin) == 'Vector3' and api.typeof(direction) == 'Vector3', 'Raycast expects Vector3 arguments')
        local state = validateParams(parameters, 'RaycastParams')
        local length = direction.Magnitude
        if length == 0 then return nil end
        local best, bestFraction, bestNormal = nil, math.huge, nil
        for _, part in ipairs(candidates(root, state)) do
            local prop = api.properties[part]
            local t, normal = rayBox(prop.CFrame, prop.Size, origin, direction)
            if t and t < bestFraction then best, bestFraction, bestNormal = part, t, normal end
        end
        if not best then return nil end
        return result(best, origin + direction * bestFraction, bestNormal, length * bestFraction)
    end
    local function axes(frame)
        return {frame.XVector, frame.YVector, frame.ZVector}
    end
    -- Separating-axis test for two oriented boxes (three axes from each box
    -- plus their nine cross products). Degenerate cross axes are ignored.
    local function boxesOverlap(aFrame, aSize, bFrame, bSize, tolerance)
        local a, b = axes(aFrame), axes(bFrame)
        local aHalf, bHalf = {aSize.X/2, aSize.Y/2, aSize.Z/2}, {bSize.X/2, bSize.Y/2, bSize.Z/2}
        local offset = bFrame.Position - aFrame.Position
        local function separates(axis)
            local length = axis.Magnitude
            if length < 1e-8 then return false end
            axis = axis / length
            local ra, rb = 0, 0
            for i=1,3 do
                ra += aHalf[i] * math.abs(axis:Dot(a[i]))
                rb += bHalf[i] * math.abs(axis:Dot(b[i]))
            end
            return math.abs(axis:Dot(offset)) > ra + rb + tolerance + 1e-6
        end
        for i=1,3 do if separates(a[i]) or separates(b[i]) then return false end end
        for i=1,3 do for j=1,3 do if separates(a[i]:Cross(b[j])) then return false end end end
        return true
    end
    local function boundsInBox(root, frame, size, parameters)
        assert(api.typeof(frame) == 'CFrame' and api.typeof(size) == 'Vector3', 'expected a CFrame and Vector3')
        assert(size.X >= 0 and size.Y >= 0 and size.Z >= 0, 'size cannot be negative')
        local state = validateParams(parameters, 'OverlapParams')
        local found = {}
        for _, part in ipairs(candidates(root, state)) do
            local prop = api.properties[part]
            if boxesOverlap(frame, size, prop.CFrame, prop.Size, state and state.Tolerance or 0) then
                table.insert(found, part)
                if state and state.MaxParts > 0 and #found >= state.MaxParts then break end
            end
        end
        return found
    end
    local function boundsInRadius(root, center, radius, parameters)
        assert(api.typeof(center) == 'Vector3' and type(radius) == 'number' and radius >= 0
            and radius == radius and radius < math.huge, 'expected a Vector3 and finite nonnegative radius')
        local state = validateParams(parameters, 'OverlapParams')
        local found = {}
        for _, part in ipairs(candidates(root, state)) do
            local prop = api.properties[part]
            local point = prop.CFrame:PointToObjectSpace(center)
            local half = prop.Size / 2
            local dx = math.max(math.abs(point.X) - half.X, 0)
            local dy = math.max(math.abs(point.Y) - half.Y, 0)
            local dz = math.max(math.abs(point.Z) - half.Z, 0)
            local effectiveRadius = radius + (state and state.Tolerance or 0)
            if dx*dx + dy*dy + dz*dz <= effectiveRadius*effectiveRadius then
                table.insert(found, part)
                if state and state.MaxParts > 0 and #found >= state.MaxParts then break end
            end
        end
        return found
    end
    local function partsInPart(root, target, parameters)
        assert(api.objects[target] and api.isA(target, 'BasePart'), 'GetPartsInPart expects a BasePart')
        local state = validateParams(parameters, 'OverlapParams')
        local targetProp, found = api.properties[target], {}
        for _, part in ipairs(candidates(root, state)) do
            local prop = api.properties[part]
            if part ~= target and boxesOverlap(targetProp.CFrame, targetProp.Size, prop.CFrame, prop.Size,
                state and state.Tolerance or 0) then
                table.insert(found, part)
                if state and state.MaxParts > 0 and #found >= state.MaxParts then break end
            end
        end
        return found
    end
    return {RaycastParams=raycastParams, OverlapParams=overlapParams, raycast=raycast,
        boundsInBox=boundsInBox, boundsInRadius=boundsInRadius, partsInPart=partsInPart}
end

return Spatial
