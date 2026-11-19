-- Standalone experimental driver. Do not expose this process to untrusted users.
local fs = require('@lune/fs')
local process = require('@lune/process')
local luau = require('@lune/luau')
local serde = require('@lune/serde')
local roblox = require('@lune/roblox')
local Logger = require('./logger')

local path = process.args[1]
if not path then error('usage: lune run lune_envlogger/run.luau <input>') end
local source = fs.readFile(path)
local logger = Logger.new({
    roblox = roblox,
    typeof = typeof,
    load = function(text, env)
        return luau.load(text, {environment=env, injectGlobals=false, debugName='Script'})
    end,
})
local result = logger.run(source)
-- Encode byte strings as hex so non-UTF8 input cannot corrupt the JSON protocol.
local function hex(text)
    return (string.gsub(text, '.', function(c) return string.format('%02x', string.byte(c)) end))
end
local events, chunks = {}, {}
for _, text in ipairs(result.events) do table.insert(events, hex(text)) end
for _, text in ipairs(result.chunks) do table.insert(chunks, hex(text)) end
print(serde.encode('json', {version=1, status=result.status, error_hex=hex(result.error), events_hex=events, chunks_hex=chunks}))
