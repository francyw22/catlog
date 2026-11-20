-- Lifecycle and transport tests with a fake host; no socket is opened.
local Logger = require('./logger')
local roblox = require('@lune/roblox')
local luau = require('@lune/luau')
local streams, sends, closes = {}, {}, 0
local adapter = {Open=function(kind, options, notify)
    assert(options.Url == 'https://example.invalid' and options.Headers.Test == 'original')
    options.Headers.Test = 'host-mutated'
    table.insert(streams, {kind=kind, notify=notify})
    return {close=function() closes += 1 end, send=function(data) table.insert(sends, data) end}
end}
local function create(options, useAdapter)
    return Logger.new({roblox=roblox, reflection=roblox.getReflectionDatabase(), typeof=typeof,
        adapters=useAdapter and {webstream=adapter} or nil,
        load=function(source, env)
            local fn=luau.load(source, {environment=env, injectGlobals=false})
            setfenv(fn, env); return fn
        end}, options)
end
local logger = create({studioMode=true}, true)
local result = logger.run([[
assert(game:GetService('RunService'):IsStudio())
local http = game:GetService('HttpService')
local options = {Url='https://example.invalid', Headers={Test='original'}}
local stream = http:CreateWebStreamClient(Enum.WebStreamClientType.WebSocket, options)
assert(options.Headers.Test == 'original')
assert(typeof(stream) == 'WebStreamClient' and stream.ConnectionState == Enum.WebStreamClientState.Connecting)
assert(not pcall(function() stream.ConnectionState = Enum.WebStreamClientState.Open end))
assert(not pcall(function() stream:Send('too-early') end))
stream.Opened:Connect(function(status, headers)
    assert(stream.ConnectionState == Enum.WebStreamClientState.Open)
    print('opened', status, headers)
    stream:Send('hello')
end)
stream.MessageReceived:Connect(function(message) print('message', message) end)
stream.Closed:Connect(function() print('closed') end)
local a = http:CreateWebStreamClient(Enum.WebStreamClientType.SSE, options)
local b = http:CreateWebStreamClient(Enum.WebStreamClientType.RawStream, options)
local c = http:CreateWebStreamClient(Enum.WebStreamClientType.SSE, options)
assert(not pcall(function() http:CreateWebStreamClient(Enum.WebStreamClientType.SSE, options) end))
a:Send('ignored'); a:Close(); a:Close()
local d = http:CreateWebStreamClient(Enum.WebStreamClientType.SSE, options)
b:Close(); c:Close(); d:Close()
assert(not pcall(function() http:CreateWebStreamClient(Enum.Material.Plastic, options) end))
local cyclic = {}; cyclic.self = cyclic
assert(not pcall(function() http:CreateWebStreamClient(Enum.WebStreamClientType.SSE, cyclic) end))
]])
assert(result.status == 'finished', result.error)
assert(#streams == 5 and closes == 4 and #sends == 0)
local notify = streams[1].notify
assert(notify('Opened', 200, 'Content-Type: text/plain'))
assert(#sends == 1 and sends[1] == 'hello')
assert(notify('MessageReceived', 'payload'))
assert(notify('Closed'))
assert(not notify('MessageReceived', 'late'))
assert(table.find(result.events, 'print("opened", 200, "Content-Type: text/plain")'))
assert(table.find(result.events, 'print("message", "payload")'))
assert(table.find(result.events, 'print("closed")'))
assert(not streams[2].notify('Opened', 200, 'late')) -- terminal events are ignored
local errorLogger = create({studioMode=true}, true)
local errorResult = errorLogger.run([[
local s = game:GetService('HttpService'):CreateWebStreamClient(Enum.WebStreamClientType.SSE,
    {Url='https://example.invalid', Headers={Test='original'}})
s.Error:Connect(function(code, message)
    assert(s.ConnectionState == Enum.WebStreamClientState.Error)
    print('stream-error', code, message)
end)
]])
assert(errorResult.status == 'finished', errorResult.error)
assert(streams[6].notify('Error', 503, 'fixture error'))
assert(not streams[6].notify('Closed'))
assert(table.find(errorResult.events, 'print("stream-error", 503, "fixture error")'))
local client = create(nil, true).run([[
assert(not game:GetService('RunService'):IsStudio())
assert(not pcall(function() game:GetService('HttpService'):CreateWebStreamClient(Enum.WebStreamClientType.SSE, {}) end))
]])
assert(client.status == 'finished', client.error)
local unavailable = create({studioMode=true}, false).run([[
assert(not pcall(function() game:GetService('HttpService'):CreateWebStreamClient(Enum.WebStreamClientType.SSE, {}) end))
]])
assert(unavailable.status == 'finished', unavailable.error)
local failures = Logger.new({roblox=roblox, reflection=roblox.getReflectionDatabase(), typeof=typeof,
    adapters={webstream={Open=function() error('connection failed') end}},
    load=function(source, env)
        local fn=luau.load(source, {environment=env, injectGlobals=false})
        setfenv(fn, env); return fn
    end}, {studioMode=true}).run([[
local http = game:GetService('HttpService')
for i=1,6 do
    local ok, err = pcall(function() http:CreateWebStreamClient(Enum.WebStreamClientType.SSE, {}) end)
    assert(not ok and string.find(err, 'connection failed'))
end
]])
assert(failures.status == 'finished', failures.error)
