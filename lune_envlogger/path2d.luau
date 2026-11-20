--!nocheck
-- Headless 2D cubic Bézier paths. Arc-length parametrization and rendering
-- are deliberately not implemented; sampling uses equal parameter intervals.
local Path2D = {}
function Path2D.new(deps, api)
    local UDim2, Vector2 = deps.roblox.UDim2, deps.roblox.Vector2
    local keys, paths = {}, {}
    local function point(position, left, right)
        local zero = UDim2.new(0, 0, 0, 0)
        if position == nil then position = zero end
        if left == nil then left = zero end
        if right == nil then right = zero end
        for _, value in ipairs({position, left, right}) do
            assert(deps.typeof(value) == 'UDim2', 'control point components must be UDim2')
        end
        local obj = newproxy(true)
        keys[obj] = {Position=position, LeftTangent=left, RightTangent=right}
        api.mockTypes[obj] = 'Path2DControlPoint'
        local mt = getmetatable(obj)
        mt.__index = function(_, name)
            local value = keys[obj][name]
            if value ~= nil then return value end
            error('invalid Path2DControlPoint member', 2)
        end
        mt.__newindex = function() error('Path2DControlPoint is immutable', 2) end
        mt.__metatable = 'locked'
        return obj
    end
    local function copy(value)
        local s = keys[value]
        assert(s, 'expected Path2DControlPoint')
        return point(s.Position, s.LeftTangent, s.RightTangent)
    end
    local function list(path)
        if not paths[path] then paths[path] = {} end
        return paths[path]
    end
    local function snapshot(path)
        local result = {}
        for i, value in ipairs(list(path)) do result[i] = copy(value) end
        return result
    end
    local function set(path, values)
        assert(type(values) == 'table' and #values <= 100, 'expected up to 100 control points')
        local replacement = {}
        for i, value in ipairs(values) do replacement[i] = copy(value) end
        paths[path] = replacement
    end
    local function validIndex(index, max)
        assert(type(index) == 'number' and index % 1 == 0 and index >= 1 and index <= max, 'invalid control point index')
    end
    local function insert(path, index, value)
        local values = list(path)
        validIndex(index, #values + 1)
        assert(#values < 100, 'control point limit exceeded')
        table.insert(values, index, copy(value))
    end
    local function update(path, index, value)
        local values = list(path); validIndex(index, #values)
        values[index] = copy(value)
    end
    local function remove(path, index)
        local values = list(path); validIndex(index, #values)
        table.remove(values, index)
    end
    local function components(value)
        return {value.X.Scale, value.X.Offset, value.Y.Scale, value.Y.Offset}
    end
    local function sample(path, t, size)
        assert(type(t) == 'number' and t == t and t >= 0 and t <= 1, 'curve parameter must be between 0 and 1')
        local values = list(path)
        assert(#values >= 2, 'at least two control points are required')
        local segments = api.closed(path) and #values or #values - 1
        local scaled = t * segments
        local index = math.min(math.floor(scaled) + 1, segments)
        local u = scaled - (index - 1)
        local a, b = keys[values[index]], keys[values[index % #values + 1]]
        local p0, p3 = components(a.Position), components(b.Position)
        local rt, lt = components(a.RightTangent), components(b.LeftTangent)
        local result, derivative = {}, {}
        for i = 1, 4 do
            local p1, p2 = p0[i] + rt[i], p3[i] + lt[i]
            local v = 1 - u
            result[i] = v^3*p0[i] + 3*v^2*u*p1 + 3*v*u^2*p2 + u^3*p3[i]
            derivative[i] = 3*v^2*(p1-p0[i]) + 6*v*u*(p2-p1) + 3*u^2*(p3[i]-p2)
        end
        local tangent = Vector2.new(derivative[1] * size.X + derivative[2], derivative[3] * size.Y + derivative[4])
        return UDim2.new(result[1], result[2], result[3], result[4]), tangent
    end
    return {Key={new=point}, get=snapshot, set=set, insert=insert, update=update, remove=remove,
        sample=sample, copy=function(source, target) set(target, snapshot(source)) end}
end
return Path2D
