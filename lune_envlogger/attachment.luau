--!nocheck
-- Attachment transforms backed by a single local CFrame. This does not model
-- bones, animation, axis setters or derived-property change notifications.
local Attachment = {}
local keys = {CFrame=true, Position=true, Orientation=true, Axis=true, SecondaryAxis=true,
    WorldCFrame=true, WorldPosition=true, WorldOrientation=true, WorldAxis=true, WorldSecondaryAxis=true}

function Attachment.new(roblox, api)
    local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
    local function parentFrame(obj)
        local parent = api.parents[obj]
        if parent and api.isA(parent, 'Attachment') then
            assert(api.objects[parent] == 'Attachment', 'animated Bone transforms are not implemented')
            return parent.WorldCFrame
        elseif parent and api.isA(parent, 'BasePart') then
            return parent.CFrame
        end
        return CFrame.new()
    end
    local function orientation(frame)
        local x, y, z = frame:ToOrientation()
        return Vector3.new(math.deg(x), math.deg(y), math.deg(z))
    end
    local function get(obj, key)
        local localFrame = api.properties[obj].CFrame or CFrame.new()
        local world = string.sub(key, 1, 5) == 'World'
        local frame = world and parentFrame(obj) * localFrame or localFrame
        local name = world and string.sub(key, 6) or key
        if name == 'CFrame' then return frame end
        if name == 'Position' then return frame.Position end
        if name == 'Orientation' then return orientation(frame) end
        if name == 'Axis' then return frame.XVector end
        if name == 'SecondaryAxis' then return frame.YVector end
    end
    local function set(obj, key, value)
        local world = string.sub(key, 1, 5) == 'World'
        local name = world and string.sub(key, 6) or key
        if name == 'Axis' or name == 'SecondaryAxis' then
            error('Attachment axis setters are not implemented', 2)
        end
        local kind = name == 'CFrame' and 'CFrame' or 'Vector3'
        assert(api.typeof(value) == kind, key .. ' expects ' .. kind)
        local frame = get(obj, world and 'WorldCFrame' or 'CFrame')
        if name == 'CFrame' then
            frame = value
        elseif name == 'Position' then
            frame = frame.Rotation + value
        elseif name == 'Orientation' then
            frame = CFrame.new(frame.Position) * CFrame.fromOrientation(math.rad(value.X), math.rad(value.Y), math.rad(value.Z))
        end
        api.properties[obj].CFrame = world and parentFrame(obj):Inverse() * frame or frame
    end
    return {keys=keys, get=get, set=set}
end
return Attachment
