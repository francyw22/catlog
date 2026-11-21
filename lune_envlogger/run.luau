-- Standalone experimental driver. Do not expose this process to untrusted users.
local fs = require('@lune/fs')
local process = require('@lune/process')
local luau = require('@lune/luau')
local serde = require('@lune/serde')
local stdio = require('@lune/stdio')
local roblox = require('@lune/roblox')
local Logger = require('./logger')

local path = process.args[1]
if not path then error('usage: lune run lune_envlogger/run.luau <input> [--player-user-id=N] [--player-name=NAME] [--locale-id=LOCALE] [--fixed-simulation=true|false] [--server-mode=true|false] [--server-epoch=N]') end
local options = {}
for i = 2, #process.args do
    local key, value = string.match(process.args[i], '^%-%-([%w-]+)=(.+)$')
    if key == 'player-user-id' then
        options.localPlayerUserId = tonumber(value)
        assert(options.localPlayerUserId, 'player-user-id must be a number')
    elseif key == 'player-name' then options.localPlayerName = value
    elseif key == 'locale-id' then options.localeId = value
    elseif key == 'server-epoch' then
        options.serverEpoch = tonumber(value)
        assert(options.serverEpoch, 'server-epoch must be a number')
    elseif key == 'fixed-simulation' then
        assert(value == 'true' or value == 'false', 'fixed-simulation must be true or false')
        options.fixedSimulation = value == 'true'
    elseif key == 'server-mode' then
        assert(value == 'true' or value == 'false', 'server-mode must be true or false')
        options.serverMode = value == 'true'
    elseif key == 'events-file' then
        assert(#value > 0, 'events-file must be a nonempty path')
    else error('unrecognized or empty option: ' .. process.args[i]) end
end

-- Incremental event mirror: the engine names a sidecar file next to the
-- input with --events-file=<path>; every emitted trace line is appended
-- there (one hex line per event, flushed per write) so a logger that dies
-- mid-run still leaves everything it observed on disk. The final JSON
-- protocol on stdout stays the source of truth for status and chunks;
-- the sidecar is only the crash-recovery path.
local eventsFile
local mirror = function(_text) end
for i = 2, #process.args do
    local target = string.match(process.args[i], '^%-%-events%-file=(.+)$')
    if target then
        eventsFile = target
        break
    end
end
if eventsFile then
    local function hex(text)
        return (string.gsub(text, '.', function(c) return string.format('%02x', string.byte(c)) end))
    end
    -- Append one batch of already-hex-encoded events (newline-separated),
    -- then a trailing newline. Lune file writes yield, so the mirror only
    -- runs between scheduler steps — the logger flushes the batch there.
    local write = function(batch)
        local existing = ''
        local okRead, current = pcall(fs.readFile, eventsFile)
        if okRead and type(current) == 'string' then existing = current end
        pcall(fs.writeFile, eventsFile, existing .. batch .. '\n')
    end
    -- Start from an empty file so a previous run's mirror can never leak
    -- into this one (the engine also unlinks it, but be defensive).
    pcall(fs.writeFile, eventsFile, '')
    mirror = function(batch) pcall(write, batch) end
end

local source = fs.readFile(path)
local logger = Logger.new({
    roblox = roblox,
    reflection = roblox.getReflectionDatabase(),
    typeof = typeof,
    jsonEncode = function(value) return serde.encode('json', value) end,
    jsonDecode = function(value) return serde.decode('json', value) end,
    load = function(text, env)
        local fn = luau.load(text, {environment=env, injectGlobals=false, debugName='Script'})
        -- luau.load copies the supplied environment; replace that copy so
        -- nested loads and getfenv observe the same script globals.
        setfenv(fn, env)
        return fn
    end,
    onEvent = mirror,
}, options)
local result = logger.run(source)
-- Encode byte strings as hex so non-UTF8 input cannot corrupt the JSON protocol.
local function hex(text)
    return (string.gsub(text, '.', function(c) return string.format('%02x', string.byte(c)) end))
end
local events, chunks = {}, {}
for _, text in ipairs(result.events) do table.insert(events, hex(text)) end
for _, text in ipairs(result.chunks) do table.insert(chunks, hex(text)) end
stdio.write(serde.encode('json', {version=1, status=result.status, error_hex=hex(result.error),
    events_hex=events, chunks_hex=chunks, callback_errors=result.callback_errors or 0,
    unsupported_values=result.unsupported_values or 0, signal_subscriptions=result.signal_subscriptions or 0,
    scheduled_callbacks=result.scheduled_callbacks or 0, pending_tasks=result.pending_tasks or 0}) .. '\n')
