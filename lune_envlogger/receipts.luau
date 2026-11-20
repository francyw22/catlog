--!nocheck
-- In-memory receipt routing for a host-driven server fixture. No purchases,
-- delivery guarantees, durable persistence or actual Roblox transactions.
local Receipts = {}
function Receipts.new(api)
    local handlers = {}
    local function validEnum(value, family)
        return api.typeof(value) == 'EnumItem' and value.EnumType == family
    end
    local function bind(kind, callback, filter)
        assert(validEnum(kind, api.enum.ReceiptType), 'invalid ReceiptType')
        assert(type(callback) == 'function', 'receipt handler must be a function')
        local ids
        if filter ~= nil then
            assert(kind == api.enum.ReceiptType.DeveloperProduct, 'filter only applies to developer products')
            assert(type(filter) == 'table', 'filter must be an array')
            ids = {}
            local count = 0
            for k, id in pairs(filter) do
                count += 1
                assert(type(k) == 'number' and k >= 1 and k % 1 == 0 and k <= #filter, 'filter must be a dense array')
                assert(type(id) == 'number' and id == id and id > 0 and id < math.huge and id % 1 == 0,
                    'product IDs must be positive integers')
                assert(not ids[id], 'duplicate product ID')
                ids[id] = true
            end
            assert(count == #filter, 'filter must be a dense array')
        end
        for _, entry in ipairs(handlers) do
            if entry.connected and entry.kind == kind then
                assert(ids ~= nil or entry.ids ~= nil, 'catch-all handler already exists')
                if ids and entry.ids then
                    for id in pairs(ids) do assert(not entry.ids[id], 'product handler already exists') end
                end
            end
        end
        local entry = {kind=kind, callback=callback, ids=ids, connected=true}
        local connection = newproxy(true)
        api.mockTypes[connection] = 'RBXScriptConnection'
        local mt = getmetatable(connection)
        mt.__index = function(_, key)
            if key == 'Connected' then return entry.connected end
            if key == 'Disconnect' then return function() entry.connected = false end end
            return nil
        end
        mt.__newindex = function() error('connection properties are read only', 2) end
        mt.__metatable = 'locked'
        table.insert(handlers, entry)
        return connection
    end
    local function deliver(receipt)
        assert(type(receipt) == 'table' and validEnum(receipt.ReceiptType, api.enum.ReceiptType), 'invalid receipt')
        local matched, fallback
        for _, entry in ipairs(handlers) do
            if entry.connected and entry.kind == receipt.ReceiptType then
                if entry.ids and entry.ids[receipt.ProductId] then matched = entry; break
                elseif entry.ids == nil then fallback = entry end
            end
        end
        matched = matched or fallback
        if not matched then return nil, 'unhandled' end
        local thread = coroutine.create(matched.callback)
        local ok, result = coroutine.resume(thread, table.clone(receipt))
        if not ok then return nil, 'handler_error' end
        if coroutine.status(thread) ~= 'dead' then
            coroutine.close(thread)
            return nil, 'handler_yielded'
        end
        if not validEnum(result, api.enum.ReceiptDecision) then return nil, 'invalid_decision' end
        return result
    end
    return {bind=bind, deliver=deliver}
end
return Receipts
