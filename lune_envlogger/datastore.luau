--!nocheck
-- Ephemeral, per-logger simulated DataStore. No cloud persistence, network,
-- throttling, cross-server coordination, billing, or Roblox version IDs.
local DataStore = {}
function DataStore.new(api)
    local stores, storeState, metadataOptions, infoState, pageState = {}, {}, {}, {}, {}
    local nextVersion = 0
    local function name(value, label)
        assert(type(value) == 'string' and #value > 0 and #value <= 50 and utf8.len(value), label .. ' must be valid UTF-8 of 1..50 bytes')
    end
    local function clone(value)
        local visited, nodes, bytes = {}, 0, 0
        local function copy(v, depth)
            nodes += 1
            assert(nodes <= 10000 and depth <= 32, 'data store value too complex')
            local t = type(v)
            if t == 'boolean' then return v end
            if t == 'number' then assert(v == v and math.abs(v) < math.huge, 'non-finite number'); return v end
            if t == 'string' then
                assert(utf8.len(v), 'data store strings must be valid UTF-8')
                bytes += #v; assert(bytes <= 4 * 1024 * 1024, 'data store value too large')
                return v
            end
            assert(t == 'table' and not visited[v], 'data store value must be serializable and acyclic')
            visited[v] = true
            local output, count, kind = {}, 0, nil
            for k, item in pairs(v) do
                count += 1
                local keyType = type(k)
                assert(keyType == 'string' or (keyType == 'number' and k >= 1 and k % 1 == 0), 'invalid table key')
                assert(kind == nil or kind == keyType, 'mixed array and dictionary keys are unsupported')
                kind = keyType
                if keyType == 'string' then assert(utf8.len(k), 'invalid UTF-8 key'); bytes += #k end
                output[k] = copy(item, depth + 1)
            end
            if kind == 'number' then assert(count == #v, 'sparse arrays are unsupported') end
            assert(bytes <= 4 * 1024 * 1024, 'data store value too large')
            visited[v] = nil
            return output
        end
        return copy(value, 0)
    end
    local function ids(value)
        if value == nil then return {} end
        assert(type(value) == 'table', 'userIds must be an array')
        local out, n = {}, 0
        for k, id in pairs(value) do
            n += 1
            assert(type(k) == 'number' and k >= 1 and k <= #value and k % 1 == 0, 'userIds must be a dense array')
            assert(type(id) == 'number' and id == id and id > 0 and id < math.huge and id % 1 == 0, 'invalid userId')
            out[k] = id
        end
        assert(n == #value, 'userIds must be a dense array')
        return out
    end
    local function metadata(value)
        if value == nil then return {} end
        assert(type(value) == 'table', 'metadata must be a dictionary')
        for k, v in pairs(value) do
            assert(type(k) == 'string' and (type(v) == 'string' or type(v) == 'number' or type(v) == 'boolean'), 'invalid metadata')
        end
        return clone(value)
    end
    local function state(store)
        assert(storeState[store] and not api.destroyed[store], 'expected a live DataStore')
        return storeState[store]
    end
    local function keyInfo(entry)
        if not entry then return nil end
        local obj = api.make('DataStoreKeyInfo')
        infoState[obj] = entry
        local p = api.properties[obj]
        p.Version, p.CreatedTime, p.UpdatedTime = entry.version, entry.created, entry.updated
        return obj
    end
    local function getStore(service, storeName, scope, options, ordered)
        assert(api.objects[service] == 'DataStoreService' and api.serverMode, 'DataStoreService requires simulated server mode')
        name(storeName, 'name')
        scope = scope or 'global'; name(scope, 'scope')
        assert(options == nil, 'DataStoreOptions are not implemented')
        local id = (ordered and 'o:' or 'd:') .. #storeName .. ':' .. storeName .. scope
        if not stores[id] then
            local obj = api.make(ordered and 'OrderedDataStore' or 'DataStore')
            stores[id] = obj
            storeState[obj] = {entries={}, histories={}, signals={}, revision={}, ordered=ordered == true}
            api.recordStore(obj, service, storeName, scope, ordered)
        end
        return stores[id]
    end
    local function get(store, key, options)
        local s = state(store); name(key, 'key')
        assert(options == nil, 'DataStoreGetOptions are not implemented')
        local entry = s.entries[key]
        if not entry or entry.deleted then return nil, nil end
        return clone(entry.value), not s.ordered and keyInfo(entry) or nil
    end
    local function save(store, key, value, users, meta, deleted)
        local s = state(store); name(key, 'key')
        if s.ordered and not deleted then
            assert(type(value) == 'number' and value == value and math.abs(value) < math.huge and value % 1 == 0,
                'ordered data stores accept only integers')
            assert(users == nil and meta == nil, 'ordered data stores do not support userIds or metadata')
        end
        local copied
        if not deleted then copied = clone(value) end
        local userIds, metaCopy = ids(users), metadata(meta)
        local old = s.entries[key]
        nextVersion += 1
        local now = math.floor(api.clock() * 1000)
        local entry = {value=copied, userIds=userIds, metadata=metaCopy, deleted=deleted == true,
            version=string.format('mock-%020d', nextVersion), created=old and old.created or now, updated=now}
        s.entries[key], s.revision[key] = entry, (s.revision[key] or 0) + 1
        if not s.ordered then
            if not s.histories[key] then s.histories[key] = {} end
            table.insert(s.histories[key], entry)
        end
        if s.signals[key] then
            local notification
            if not entry.deleted then notification = clone(entry.value) end
            api.fire(s.signals[key], notification, not s.ordered and keyInfo(entry) or nil)
        end
        return entry
    end
    local function set(store, key, value, userIds, options)
        assert(value ~= nil, 'SetAsync value must not be nil')
        assert(not state(store).ordered or options == nil, 'ordered data stores do not support metadata options')
        local meta
        if options ~= nil then
            assert(api.objects[options] == 'DataStoreSetOptions' and not api.destroyed[options], 'invalid DataStoreSetOptions')
            meta = metadataOptions[options]
        end
        local entry = save(store, key, value, userIds, meta)
        if not state(store).ordered then return entry.version end
        return nil
    end
    local function update(store, key, callback)
        local s = state(store); name(key, 'key'); assert(type(callback) == 'function', 'transform must be a function')
        for _ = 1, 16 do
            local old = s.entries[key]
            local revision = s.revision[key] or 0
            local current, info
            if old and not old.deleted then
                current = clone(old.value)
                if not s.ordered then info = keyInfo(old) end
            end
            local thread = coroutine.create(callback)
            local ok, value, userIds, meta = coroutine.resume(thread, current, info)
            if not ok then error(value, 2) end
            if coroutine.status(thread) ~= 'dead' then coroutine.close(thread); error('UpdateAsync callback cannot yield', 2) end
            if value == nil then return nil end
            if (s.revision[key] or 0) == revision then
                local entry = save(store, key, value, userIds, meta)
                return clone(entry.value), not s.ordered and keyInfo(entry) or nil
            end
        end
        error('simulated DataStore update conflict limit reached', 2)
    end
    local function increment(store, key, delta, userIds, options)
        local s = state(store); name(key, 'key'); delta = delta == nil and 1 or delta
        assert(type(delta) == 'number' and delta == delta and math.abs(delta) < math.huge and delta % 1 == 0, 'delta must be an integer')
        assert(options == nil, 'DataStoreIncrementOptions are not implemented')
        local old = s.entries[key]
        local current = 0
        if old and not old.deleted then current = old.value end
        assert(type(current) == 'number' and current % 1 == 0, 'stored value must be an integer')
        local nextValue = current + delta
        assert(nextValue == nextValue and math.abs(nextValue) < math.huge and nextValue % 1 == 0, 'invalid result')
        save(store, key, nextValue, userIds, nil)
        return nextValue
    end
    local function remove(store, key)
        local oldValue, oldInfo = get(store, key)
        save(store, key, nil, nil, nil, true)
        return oldValue, oldInfo
    end
    local function getVersion(store, key, version)
        local s = state(store); name(key, 'key'); assert(type(version) == 'string', 'version must be a string')
        for _, entry in ipairs(s.histories[key] or {}) do
            if entry.version == version then
                if entry.deleted then return nil, keyInfo(entry) end
                return clone(entry.value), keyInfo(entry)
            end
        end
        return nil, nil
    end
    local function onUpdate(store, key, callback)
        local s = state(store); name(key, 'key'); assert(type(callback) == 'function', 'callback must be a function')
        if not s.signals[key] then s.signals[key] = api.signal() end
        return s.signals[key]:Connect(callback)
    end
    local function sorted(store, ascending, pageSize, minValue, maxValue)
        local s = state(store)
        assert(s.ordered and type(ascending) == 'boolean', 'GetSortedAsync requires an OrderedDataStore and boolean')
        pageSize = pageSize or 50
        assert(type(pageSize) == 'number' and pageSize >= 1 and pageSize <= 100 and pageSize % 1 == 0, 'invalid page size')
        if minValue ~= nil then assert(type(minValue) == 'number' and minValue == minValue and math.abs(minValue) < math.huge, 'invalid minimum') end
        if maxValue ~= nil then assert(type(maxValue) == 'number' and maxValue == maxValue and math.abs(maxValue) < math.huge, 'invalid maximum') end
        assert(minValue == nil or maxValue == nil or minValue <= maxValue, 'minimum exceeds maximum')
        local entries = {}
        for key, entry in pairs(s.entries) do
            if not entry.deleted and (minValue == nil or entry.value >= minValue) and (maxValue == nil or entry.value <= maxValue) then
                table.insert(entries, {key=key, value=entry.value})
            end
        end
        table.sort(entries, function(a, b)
            if a.value == b.value then return a.key < b.key end
            if ascending then return a.value < b.value end
            return a.value > b.value
        end)
        local pages = api.make('DataStorePages')
        pageState[pages] = {items=entries, pageSize=pageSize, index=1}
        api.properties[pages].IsFinished = #entries <= pageSize
        return pages
    end
    local function currentPage(pages)
        local p = pageState[pages]
        assert(p and not api.destroyed[pages], 'expected live DataStorePages')
        local out = {}
        for i=p.index, math.min(#p.items, p.index + p.pageSize - 1) do
            table.insert(out, table.clone(p.items[i]))
        end
        return out
    end
    local function nextPage(pages)
        local p = pageState[pages]
        assert(p and not api.destroyed[pages], 'expected live DataStorePages')
        assert(not api.properties[pages].IsFinished, 'already at the last page')
        p.index += p.pageSize
        api.properties[pages].IsFinished = p.index + p.pageSize > #p.items
    end
    local function getMetadata(obj)
        if api.objects[obj] == 'DataStoreSetOptions' and not api.destroyed[obj] then return clone(metadataOptions[obj] or {}) end
        assert(infoState[obj] and not api.destroyed[obj], 'expected DataStoreKeyInfo')
        return clone(infoState[obj].metadata)
    end
    local function setMetadata(obj, value)
        assert(api.objects[obj] == 'DataStoreSetOptions' and not api.destroyed[obj], 'expected DataStoreSetOptions')
        assert(type(value) == 'table', 'metadata must be a dictionary')
        metadataOptions[obj] = metadata(value)
    end
    local function getUserIds(obj)
        assert(infoState[obj] and not api.destroyed[obj], 'expected DataStoreKeyInfo')
        return table.clone(infoState[obj].userIds)
    end
    return {getStore=getStore, get=get, set=set, update=update, increment=increment, remove=remove,
        getVersion=getVersion, onUpdate=onUpdate, sorted=sorted, currentPage=currentPage, nextPage=nextPage,
        getMetadata=getMetadata, setMetadata=setMetadata, getUserIds=getUserIds}
end
return DataStore
