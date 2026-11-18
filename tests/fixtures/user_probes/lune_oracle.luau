-- Lune is an optional reference runtime, not CatLog's target execution engine.
-- It provides genuine Roblox datatypes; the same fixture is also run in CatLog's
-- instrumented Luau environment by test_lune_parity.py.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local fixture = process.args[1]
assert(fixture, "fixture path argument required")
local source = fs.readFile(fixture)
local chunk, compileError = loadstring(source, "lune-datatype-parity")
assert(chunk, compileError)
local base = getfenv(0)
local env = setmetatable({}, { __index = function(_, name)
	local value = roblox[name]
	if value ~= nil then return value end
	return base[name]
end })
setfenv(chunk, env)
chunk()
