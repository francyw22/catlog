--!nocheck
-- Analytic free flight for isolated, non-colliding parts. This is not a
-- rigid-body solver: touching, torque, forces and constraints are
-- intentionally not simulated. Constant angular velocity is approximated. Parts with joints or constraints are skipped.
local Ballistics = {}
function Ballistics.new(deps, api)
    local Vector3 = deps.roblox.Vector3
    local function parentPart(obj)
        while obj do
            if api.isA(obj, 'BasePart') then return obj end
            obj = api.parents[obj]
        end
        return nil
    end
    local function advance(root, delta)
        if not root or delta <= 0 then return end
        local descendants = api.getDescendants(root)
        local blocked = {}
        for _, obj in ipairs(descendants) do
            local prop = api.properties[obj]
            if api.isA(obj, 'JointInstance') or api.isA(obj, 'WeldConstraint') then
                if prop.Part0 then blocked[prop.Part0] = true end
                if prop.Part1 then blocked[prop.Part1] = true end
            elseif api.isA(obj, 'Constraint') then
                local a, b = parentPart(prop.Attachment0), parentPart(prop.Attachment1)
                if a then blocked[a] = true end
                if b then blocked[b] = true end
            elseif api.isA(obj, 'BodyMover') or api.isA(obj, 'Force') then
                local part = parentPart(api.parents[obj])
                if part then blocked[part] = true end
            end
        end
        local gravity = api.properties[root].Gravity
        if type(gravity) ~= 'number' or gravity ~= gravity or math.abs(gravity) == math.huge then return end
        local acceleration = Vector3.new(0, -gravity, 0)
        for _, obj in ipairs(descendants) do
            local prop = api.properties[obj]
            if obj ~= root and api.isA(obj, 'BasePart') and not api.isA(obj, 'Terrain')
                and prop.Anchored == false and prop.CanCollide == false and not blocked[obj] and prop.CFrame then
                local velocity = prop.AssemblyLinearVelocity or Vector3.new(0, 0, 0)
                local displacement = velocity * delta + acceleration * (delta * delta * 0.5)
                local frame = prop.CFrame + displacement
                local omega = prop.AssemblyAngularVelocity
                if omega then
                    local speed = omega.Magnitude
                    -- A free, single body under a constant world-space angular
                    -- velocity: rotate its orientation, not its position.
                    if speed > 0 and speed == speed and speed < math.huge then
                        local rotation = deps.roblox.CFrame.fromAxisAngle(omega / speed, speed * delta)
                        frame = deps.roblox.CFrame.new(frame.Position) * rotation * frame.Rotation
                    end
                end
                prop.CFrame = frame
                prop.Position = frame.Position
                prop.AssemblyLinearVelocity = velocity + acceleration * delta
                prop.Velocity = prop.AssemblyLinearVelocity
            end
        end
    end
    return {advance=advance}
end
return Ballistics
