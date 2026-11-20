--!nocheck
-- RotationCurve key storage and constant/linear sampling. Cubic interpolation
-- is explicitly unsupported rather than silently approximated as linear.
local RotationCurve = {}
function RotationCurve.new(deps, api)
    local CFrame, Enum = deps.roblox.CFrame, deps.roblox.Enum
    local keyState, curves = {}, {}
    local function finite(x) return type(x) == 'number' and x == x and math.abs(x) < math.huge end
    local function mode(value)
        return deps.typeof(value) == 'EnumItem' and value.EnumType == Enum.KeyInterpolationMode
    end
    local function makeKey(time, value, interpolation, left, right)
        assert(finite(time) and deps.typeof(value) == 'CFrame', 'invalid rotation key')
        interpolation = interpolation or Enum.KeyInterpolationMode.Cubic
        assert(mode(interpolation), 'invalid interpolation mode')
        local obj = newproxy(true)
        local state = {Time=time, Value=value.Rotation, Interpolation=interpolation, LeftTangent=left, RightTangent=right}
        keyState[obj], api.mockTypes[obj] = state, 'RotationCurveKey'
        local mt = getmetatable(obj)
        mt.__index = function(_, key)
            if key == 'Time' or key == 'Value' or key == 'Interpolation' or key == 'LeftTangent' or key == 'RightTangent' then
                return state[key]
            end
            error('invalid RotationCurveKey member', 2)
        end
        mt.__newindex = function(_, key, value)
            if key == 'Time' then assert(finite(value), 'Time must be finite')
            elseif key == 'Value' then
                assert(deps.typeof(value) == 'CFrame', 'Value must be a CFrame')
                value = value.Rotation
            elseif key == 'Interpolation' then
                assert(mode(value), 'invalid interpolation mode')
                if value ~= Enum.KeyInterpolationMode.Cubic then state.RightTangent = nil end
            elseif key == 'LeftTangent' or key == 'RightTangent' then
                assert(value == nil or finite(value), 'tangent must be a finite number or nil')
                if key == 'RightTangent' then assert(state.Interpolation == Enum.KeyInterpolationMode.Cubic, 'right tangent requires cubic interpolation') end
            else error('invalid RotationCurveKey member', 2) end
            state[key] = value
        end
        mt.__metatable = 'locked'
        return obj
    end
    local function copyKey(key)
        local state = keyState[key]
        assert(state, 'expected RotationCurveKey')
        return makeKey(state.Time, state.Value, state.Interpolation, state.LeftTangent, state.RightTangent)
    end
    local function list(curve)
        if not curves[curve] then curves[curve] = {} end
        return curves[curve]
    end
    local function insert(curve, key)
        local copy, keys = copyKey(key), list(curve)
        for i, existing in ipairs(keys) do
            if copy.Time == existing.Time then keys[i] = copy; return {false, i} end
            if copy.Time < existing.Time then table.insert(keys, i, copy); return {true, i} end
        end
        table.insert(keys, copy)
        return {true, #keys}
    end
    local function getKeys(curve)
        local result = {}
        for i, key in ipairs(list(curve)) do result[i] = copyKey(key) end
        return result
    end
    local function setKeys(curve, keys)
        assert(type(keys) == 'table', 'expected an array of RotationCurveKeys')
        local candidates = {}
        for i, key in ipairs(keys) do candidates[i] = {key=copyKey(key), order=i} end
        table.sort(candidates, function(a, b)
            if a.key.Time == b.key.Time then return a.order < b.order end
            return a.key.Time < b.key.Time
        end)
        local result = {}
        for _, item in ipairs(candidates) do
            if #result == 0 or result[#result].Time ~= item.key.Time then table.insert(result, item.key) end
        end
        curves[curve] = result
        return #result
    end
    local function indices(curve, time)
        assert(finite(time), 'time must be finite')
        local keys = list(curve)
        local left, right = math.min(1, #keys), #keys
        for i, key in ipairs(keys) do
            if key.Time <= time then left = i end
            if key.Time >= time then right = i; break end
        end
        return {left, right}
    end
    local function sample(curve, time)
        assert(finite(time), 'time must be finite')
        local keys = list(curve)
        if #keys == 0 then return CFrame.new() end
        if time <= keys[1].Time then return keys[1].Value end
        if time >= keys[#keys].Time then return keys[#keys].Value end
        local bracket = indices(curve, time)
        local a, b = keys[bracket[1]], keys[bracket[2]]
        if a == b or a.Interpolation == Enum.KeyInterpolationMode.Constant then return a.Value end
        if a.Interpolation == Enum.KeyInterpolationMode.Cubic then error('cubic RotationCurve interpolation is not implemented', 2) end
        return a.Value:Lerp(b.Value, (time - a.Time) / (b.Time - a.Time)).Rotation
    end
    local function remove(curve, index, count)
        local keys = list(curve)
        count = count == nil and 1 or count
        assert(type(index) == 'number' and index % 1 == 0 and index >= 1 and index <= #keys, 'invalid key index')
        assert(type(count) == 'number' and count % 1 == 0 and count >= 0, 'invalid key count')
        local removed = math.min(count, #keys - index + 1)
        for _ = 1, removed do table.remove(keys, index) end
        return removed
    end
    return {Key={new=makeKey}, insert=insert, getKeys=getKeys, setKeys=setKeys, indices=indices,
        sample=sample, remove=remove, copy=function(original, clone) curves[clone] = getKeys(original) end}
end
return RotationCurve
