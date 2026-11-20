--!nocheck
-- In-memory collision group registry for queries; this is not a physics solver.
local Groups = {}
function Groups.new(api)
    local groups, pairsEnabled = {Default=0}, {}
    local function validName(name)
        assert(type(name) == 'string' and #name > 0 and #name <= 100, 'invalid collision group name')
    end
    local function requireGroup(name)
        validName(name)
        assert(groups[name] ~= nil, 'collision group is not registered: ' .. name)
        return groups[name]
    end
    local function key(a, b)
        if a > b then a, b = b, a end
        return tostring(a) .. ':' .. tostring(b)
    end
    local function register(name)
        validName(name)
        assert(groups[name] == nil, 'collision group already registered')
        local used = {}
        for _, id in pairs(groups) do used[id] = true end
        local id
        for i = 1, 31 do if not used[i] then id = i; break end end
        assert(id, 'maximum collision group count reached')
        groups[name] = id
    end
    local function collidable(a, b)
        local idA, idB = requireGroup(a), requireGroup(b)
        return pairsEnabled[key(idA, idB)] ~= false
    end
    local function setCollidable(a, b, enabled)
        local idA, idB = requireGroup(a), requireGroup(b)
        assert(type(enabled) == 'boolean', 'collidable must be a boolean')
        pairsEnabled[key(idA, idB)] = enabled
    end
    local function unregister(name)
        local id = requireGroup(name)
        assert(name ~= 'Default', 'cannot unregister Default')
        groups[name] = nil
        api.onUnregister(name)
        for _, otherId in pairs(groups) do pairsEnabled[key(id, otherId)] = nil end
        pairsEnabled[key(id, id)] = nil
        for obj in pairs(api.objects) do
            if api.isA(obj, 'BasePart') and api.properties[obj].CollisionGroup == name then
                obj.CollisionGroup = 'Default'
            end
        end
    end
    local function rename(oldName, newName)
        local id = requireGroup(oldName)
        validName(newName)
        assert(oldName ~= 'Default' and groups[newName] == nil, 'invalid collision group rename')
        groups[oldName], groups[newName] = nil, id
        api.onRename(oldName, newName)
        for obj in pairs(api.objects) do
            if api.isA(obj, 'BasePart') and api.properties[obj].CollisionGroup == oldName then
                obj.CollisionGroup = newName
            end
        end
    end
    local function list()
        local result = {}
        for name, id in pairs(groups) do table.insert(result, {name=name, id=id}) end
        table.sort(result, function(a, b) return a.id < b.id end)
        return result
    end
    return {register=register, unregister=unregister, rename=rename, collidable=collidable,
        setCollidable=setCollidable, list=list, requireGroup=requireGroup,
        registered=function(name) validName(name); return groups[name] ~= nil end}
end
return Groups
