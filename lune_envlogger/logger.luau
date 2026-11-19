--!nocheck
-- Independent experimental event recorder. Dependencies are supplied by the host.
-- This is a behavioural trace, not a source decompiler or an OS sandbox.
local Logger = {}

function Logger.new(deps, options)
    options = options or {}
    local events, objects, properties, children, parents, attributes = {}, {}, {}, {}, {}, {}
    local names, connections = {}, {}
    local serial, limit, eventBytes = 0, options.maxEvents or 10000, 0
    local environment
    local function emit(text)
        if #events >= limit or eventBytes + #text > (options.maxEventBytes or 4 * 1024 * 1024) then
            error('event limit reached', 0)
        end
        eventBytes += #text
        table.insert(events, text)
    end
    local function quote(value)
        local kind = type(value)
        if value == nil then return 'nil' end
        if kind == 'string' then return string.format('%q', value) end
        if kind == 'number' then
            if value ~= value then return '(0/0)' end
            if value == math.huge then return 'math.huge' end
            if value == -math.huge then return '-math.huge' end
            return tostring(value)
        end
        if kind == 'boolean' then return tostring(value) end
        if names[value] then return names[value] end
        local robloxType = deps.typeof(value)
        if robloxType == 'Vector3' or robloxType == 'vector' then
            return 'Vector3.new(' .. quote(value.X) .. ', ' .. quote(value.Y) .. ', ' .. quote(value.Z) .. ')'
        elseif robloxType == 'Vector2' then
            return 'Vector2.new(' .. quote(value.X) .. ', ' .. quote(value.Y) .. ')'
        elseif robloxType == 'Color3' then
            return 'Color3.new(' .. quote(value.R) .. ', ' .. quote(value.G) .. ', ' .. quote(value.B) .. ')'
        end
        -- Avoid invoking arbitrary user-defined __tostring metamethods.
        return 'nil --[[unsupported value]]'
    end
    local function args(...)
        local packed, out = table.pack(...), {}
        for i = 1, packed.n do out[i] = quote(packed[i]) end
        return table.concat(out, ', ')
    end
    local function signal()
        local list = {}
        local sig = {}
        function sig:Connect(fn)
            assert(type(fn) == 'function', 'callback must be a function')
            local connection = { Connected = true }
            function connection:Disconnect() self.Connected = false end
            table.insert(list, { connection, fn })
            return connection
        end
        function sig:Once(fn)
            local c
            c = self:Connect(function(...) c:Disconnect(); fn(...) end)
            return c
        end
        function sig:Fire(...)
            local copy = table.clone(list)
            for _, item in ipairs(copy) do
                if item[1].Connected then item[2](...) end
            end
        end
        return sig
    end
    local methods = {}
    local function make(class, explicit)
        serial += 1
        local obj = {}
        local id = explicit or ('instance' .. serial)
        objects[obj], names[obj] = class, id
        properties[obj], children[obj], attributes[obj], connections[obj] = {Name = class, ClassName = class}, {}, {}, {}
        setmetatable(obj, {
            __metatable = 'locked',
            __tostring = function() return properties[obj].Name end,
            __index = function(_, key)
                local method = methods[key]
                if method then return method end
                if key == 'Parent' then return parents[obj] end
                if key == 'Changed' or key == 'ChildAdded' or key == 'ChildRemoved' then
                    if not connections[obj][key] then connections[obj][key] = signal() end
                    return connections[obj][key]
                end
                local value = properties[obj][key]
                if value ~= nil then return value end
                for _, child in ipairs(children[obj]) do
                    if properties[child].Name == key then return child end
                end
                return nil
            end,
            __newindex = function(_, key, value)
                if key == 'ClassName' then error('ClassName is read only', 2) end
                if key == 'Parent' then
                    if value ~= nil and not objects[value] then error('Parent must be an Instance or nil', 2) end
                    local p = value
                    while p do
                        if p == obj then error('cannot create cyclic ancestry', 2) end
                        p = parents[p]
                    end
                    local old = parents[obj]
                    if old == value then return end
                    if old then
                        local index = table.find(children[old], obj)
                        if index then table.remove(children[old], index) end
                    end
                    parents[obj] = value
                    if value then table.insert(children[value], obj) end
                    emit(id .. '.Parent = ' .. quote(value))
                    if old and connections[old].ChildRemoved then connections[old].ChildRemoved:Fire(obj) end
                    if value and connections[value].ChildAdded then connections[value].ChildAdded:Fire(obj) end
                else
                    properties[obj][key] = value
                    emit(id .. '[' .. quote(key) .. '] = ' .. quote(value))
                end
                if connections[obj].Changed then connections[obj].Changed:Fire(key) end
                local changed = connections[obj]['property:' .. tostring(key)]
                if changed then changed:Fire() end
            end,
        })
        return obj
    end
    function methods:IsA(class)
        local own = objects[self]
        return own == class or class == 'Instance' or
            ((own == 'Part' or own == 'MeshPart') and (class == 'BasePart' or class == 'PVInstance'))
    end
    function methods:GetChildren() return table.clone(children[self]) end
    function methods:FindFirstChild(name, recursive)
        for _, child in ipairs(children[self]) do
            if properties[child].Name == name then return child end
            if recursive then local found = methods.FindFirstChild(child, name, true); if found then return found end end
        end
        return nil
    end
    function methods:WaitForChild(name) return methods.FindFirstChild(self, name) end
    function methods:GetPropertyChangedSignal(name)
        local key = 'property:' .. name
        if not connections[self][key] then connections[self][key] = signal() end
        return connections[self][key]
    end
    function methods:SetAttribute(name, value)
        attributes[self][name] = value
        emit(names[self] .. ':SetAttribute(' .. args(name, value) .. ')')
        local changed = connections[self]['attribute:' .. name]
        if changed then changed:Fire() end
    end
    function methods:GetAttribute(name) return attributes[self][name] end
    function methods:GetAttributeChangedSignal(name)
        local key = 'attribute:' .. name
        if not connections[self][key] then connections[self][key] = signal() end
        return connections[self][key]
    end
    function methods:Destroy()
        for _, child in ipairs(table.clone(children[self])) do methods.Destroy(child) end
        self.Parent = nil
        emit(names[self] .. ':Destroy()')
    end
    local game = make('DataModel', 'game')
    local services = {}
    function methods:GetService(name)
        assert(self == game and type(name) == 'string', 'invalid GetService call')
        if not services[name] then
            local obj = make(name)
            services[name] = obj
            emit('local ' .. names[obj] .. ' = game:GetService(' .. quote(name) .. ')')
        end
        return services[name]
    end
    function methods:FindService(name) return services[name] end
    local instance = {}
    function instance.new(class, parent)
        assert(type(class) == 'string', 'class name must be a string')
        local obj = make(class)
        emit('local ' .. names[obj] .. ' = Instance.new(' .. quote(class) .. ')')
        if parent ~= nil then obj.Parent = parent end
        return obj
    end
    local function recordCall(name, ...)
        emit(name .. '(' .. args(...) .. ')')
    end
    local clock = 0
    local fakeTask = {
        wait = function(duration)
            local elapsed = math.max(1/30, tonumber(duration) or 0)
            clock += elapsed
            recordCall('task.wait', duration)
            return elapsed
        end,
        spawn = function(fn, ...)
            local thread = coroutine.create(fn)
            local ok, err = coroutine.resume(thread, ...)
            if not ok then error(err, 0) end
            return thread
        end,
    }
    -- Explicit allowlist, no require/io/process/debug/getfenv/setfenv.
    environment = {
        assert=assert, error=error, ipairs=ipairs, pairs=pairs, next=next,
        pcall=pcall, xpcall=xpcall, select=select, tonumber=tonumber, tostring=tostring,
        type=type, unpack=unpack, rawequal=rawequal, rawget=rawget, rawset=rawset,
        setmetatable=setmetatable, getmetatable=getmetatable,
        math=math, string=string, table=table, coroutine=coroutine, bit32=bit32,
        utf8=utf8, buffer=buffer, task=fakeTask,
        os={clock=function() return clock end}, game=game, Instance=instance,
        print=function(...) recordCall('print', ...) end,
        warn=function(...) recordCall('warn', ...) end,
    }
    environment.typeof = function(value)
        if objects[value] then return 'Instance' end
        return deps.typeof(value)
    end
    for _, key in ipairs({'Vector3','Vector2','CFrame','Color3','UDim','UDim2','Enum','BrickColor','NumberRange'}) do
        if deps.roblox[key] ~= nil then environment[key] = deps.roblox[key] end
    end
    local workspace = make('Workspace', 'workspace')
    services.Workspace = workspace
    environment.workspace = workspace
    environment._G = environment
    environment._ENV = environment
    -- Never return a host frame or a host function environment. The real
    -- getfenv/setfenv/debug functions would defeat this namespace boundary.
    environment.getfenv = function() return environment end
    environment.getgenv = function() return environment end
    environment.debug = {getinfo = function() return {} end}
    local chunks, chunkBytes = {}, 0
    environment.loadstring = function(source)
        if type(source) ~= 'string' then return nil, 'source must be a string' end
        if #source > (options.maxChunkBytes or 1024 * 1024) then return nil, 'chunk too large' end
        if #chunks < 64 and chunkBytes + #source <= 4 * 1024 * 1024 then
            table.insert(chunks, source)
            chunkBytes += #source
        end
        local ok, result = pcall(deps.load, source, environment)
        if not ok then return nil, 'invalid source' end
        return result
    end
    local instanceLogger = {}
    function instanceLogger.run(source)
        local ok, closure = pcall(deps.load, source, environment)
        if not ok then return {status='compile_error', events=events, chunks=chunks,
                               error=type(closure) == 'string' and string.sub(closure, 1, 500) or ''} end
        local ran, reason = pcall(closure)
        local status = ran and 'finished' or
            (type(reason) == 'string' and reason:find('event limit reached', 1, true) and 'event_limit' or 'script_error')
        return {status=status, events=events, chunks=chunks,
                error=not ran and type(reason) == 'string' and string.sub(reason, 1, 500) or ''}
    end
    return instanceLogger
end
return Logger
