-- Independent harness for our reviewed Catmio fixture. Not an OS security sandbox.
-- No compiler or project test adapter imported. Never use this driver on unknown Lua.
local fs = require('@lune/fs')
local luau = require('@lune/luau')
local serde = require('@lune/serde')
local process = require('@lune/process')
local env = {
    assert=assert, bit32=bit32, buffer=buffer, coroutine=coroutine,
    error=error, getmetatable=getmetatable, ipairs=ipairs, math=math,
    next=next, pairs=pairs, pcall=pcall, rawequal=rawequal, rawget=rawget,
    rawset=rawset, select=select, setmetatable=setmetatable, string=string,
    table=table, tonumber=tonumber, tostring=tostring, type=type,
    typeof=typeof, unpack=unpack, xpcall=xpcall,
}
env.getfenv = function() return env end
local source = fs.readFile(process.args[1])
local result = table.pack(pcall(function()
    local f = luau.load(source, {environment=env, injectGlobals=false})
    return f()
end))
if result[1] then
    local values = {}
    for i=2,result.n do values[i-1]=result[i] end
    print(serde.encode('json', {ok=true, n=result.n-1, values=values}))
else
    print(serde.encode('json', {ok=false, error=tostring(result[2])}))
end
