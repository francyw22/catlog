--!nocheck
-- A geometric connectivity graph, not a rigid-body physics simulation.
-- Active joint instances are discovered from their current hierarchy and
-- Part0/Part1 references; results are computed afresh so edits do not leave
-- stale cached graph edges behind.
local Joints = {}

function Joints.new(api)
    local function worldRoot(obj)
        local current = obj
        while current do
            if api.isA(current, 'WorldRoot') then return current end
            current = api.parents[current]
        end
        return nil
    end
    local function jointEdges(part)
        local root = worldRoot(part)
        if not root then return {} end
        local result = {}
        for _, joint in ipairs(api.getDescendants(root)) do
            if api.isA(joint, 'JointInstance') or api.isA(joint, 'WeldConstraint') then
                local prop = api.properties[joint]
                local a, b = prop.Part0, prop.Part1
                if prop.Enabled ~= false and a and b and a ~= b and api.objects[a] and api.objects[b]
                    and api.isA(a, 'BasePart') and api.isA(b, 'BasePart')
                    and worldRoot(a) == root and worldRoot(b) == root
                    and (a == part or b == part) then
                    table.insert(result, {joint=joint, other=a == part and b or a})
                end
            end
        end
        return result
    end
    local function getJoints(part)
        local result = {}
        for _, edge in ipairs(jointEdges(part)) do table.insert(result, edge.joint) end
        return result
    end
    local function connected(part, recursive)
        assert(recursive == nil or type(recursive) == 'boolean', 'recursive must be a boolean')
        local seen, result, queue = {[part]=true}, {}, {part}
        local cursor = 1
        while cursor <= #queue do
            local current = queue[cursor]
            cursor += 1
            for _, edge in ipairs(jointEdges(current)) do
                if not seen[edge.other] then
                    seen[edge.other] = true
                    table.insert(result, edge.other)
                    if recursive then table.insert(queue, edge.other) end
                end
            end
        end
        return result
    end
    return {getJoints=getJoints, connected=connected}
end

return Joints
