--!nocheck
-- Host-backed WebStreamClient lifecycle. This module never opens a socket;
-- a trusted host must explicitly inject an adapter. Not a network sandbox.
local WebStream = {}
function WebStream.new(api)
    local active = 0
    local function copyOptions(input)
        local seen, count = {}, 0
        local function copy(value, depth)
            if type(value) ~= 'table' then return value end
            assert(depth <= 8 and not seen[value], 'invalid or cyclic request options')
            seen[value] = true
            local out = {}
            for key, item in pairs(value) do
                count += 1
                assert(count <= 1024 and (type(key) == 'string' or type(key) == 'number'), 'invalid request options')
                out[key] = copy(item, depth + 1)
            end
            seen[value] = nil
            return out
        end
        return copy(input, 1)
    end
    local function create(kind, options)
        assert(api.typeof(kind) == 'EnumItem' and kind.EnumType == api.enum.WebStreamClientType, 'invalid stream type')
        assert(type(options) == 'table', 'request options must be a dictionary')
        local copied = copyOptions(options)
        assert(active < 4, 'at most four web stream clients are allowed')
        local state = api.enum.WebStreamClientState.Connecting
        local events = {Opened=api.signal(), Closed=api.signal(), Error=api.signal(), MessageReceived=api.signal()}
        local transport, released = nil, false
        local client = newproxy(true)
        api.mockTypes[client] = 'WebStreamClient'
        active += 1
        local function release()
            if not released then released = true; active -= 1 end
        end
        local function notify(event, a, b)
            if released then return false end
            if event == 'Opened' then
                assert(state == api.enum.WebStreamClientState.Connecting and type(a) == 'number' and type(b) == 'string', 'invalid open event')
                state = api.enum.WebStreamClientState.Open
                api.fire(events.Opened, a, b)
            elseif event == 'MessageReceived' then
                assert(state == api.enum.WebStreamClientState.Open and type(a) == 'string', 'invalid message event')
                api.fire(events.MessageReceived, a)
            elseif event == 'Closed' then
                state = api.enum.WebStreamClientState.Closed
                release(); api.fire(events.Closed)
            elseif event == 'Error' then
                assert(type(a) == 'number' and type(b) == 'string', 'invalid error event')
                state = api.enum.WebStreamClientState.Error
                release(); api.fire(events.Error, a, b)
            else error('unknown stream event', 2) end
            return true
        end
        local mt = getmetatable(client)
        mt.__index = function(_, key)
            if key == 'ConnectionState' then return state end
            if events[key] then return events[key] end
            if key == 'Close' then return function(self)
                assert(self == client, 'Close requires the stream client')
                if released then return end
                assert(transport and type(transport.close) == 'function', 'stream transport is not ready')
                transport.close()
                if not released then notify('Closed') end
            end end
            if key == 'Send' then return function(self, data)
                assert(self == client and type(data) == 'string', 'Send requires a stream client and string')
                if kind ~= api.enum.WebStreamClientType.WebSocket then return end
                assert(state == api.enum.WebStreamClientState.Open and transport and type(transport.send) == 'function',
                    'WebSocket is not open')
                transport.send(data)
            end end
            error(key .. ' is not a valid member of WebStreamClient', 2)
        end
        mt.__newindex = function() error('WebStreamClient properties are read only', 2) end
        mt.__metatable = 'locked'
        local ok, result = pcall(api.open, kind, copied, notify)
        if not ok then release(); error(result, 2) end
        if type(result) ~= 'table' or type(result.close) ~= 'function'
            or (kind == api.enum.WebStreamClientType.WebSocket and type(result.send) ~= 'function') then
            release(); error('invalid web stream transport', 2)
        end
        transport = result
        return client
    end
    return {create=create}
end
return WebStream
