-- Host-injected static samples and clock: no actual hardware or network access.
local Logger = require('./logger')
local roblox = require('@lune/roblox')
local luau = require('@lune/luau')
local function make(options)
    return Logger.new({roblox=roblox, reflection=roblox.getReflectionDatabase(), typeof=typeof,
        load=function(text, env)
            local fn = luau.load(text, {environment=env, injectGlobals=false})
            setfenv(fn, env)
            return fn
        end}, options)
end
local zero = roblox.Vector3.new(0, 0, 0)
local opts = {serverEpoch=1700000000, internalTestCapabilities=true, sensorSamples={
    acceleration=roblox.Vector3.new(1,2,3), gravity=roblox.Vector3.new(0,-9.81,0),
    rotation=roblox.CFrame.Angles(0,1,0), rotationPosition=roblox.Vector3.new(0,1,0), rotationDelta=zero}}
local result = make(opts).run([[
local input = game:GetService('UserInputService')
assert(input.AccelerometerEnabled and input.GyroscopeEnabled)
local a = input:GetDeviceAcceleration()
assert(a:IsA('InputObject') and a.UserInputType == Enum.UserInputType.Accelerometer and a.Position == Vector3.new(1,2,3))
local g = input:GetDeviceGravity()
assert(math.abs(g.Position.Y + 9.81) < 0.001)
local r, frame = input:GetDeviceRotation()
assert(r.Position == Vector3.new(0,1,0) and r.Delta == Vector3.new(0,0,0))
assert(frame == CFrame.Angles(0,1,0))
local workspace = game:GetService('Workspace')
local start = workspace:GetServerTimeNow()
task.wait(0.25)
assert(math.abs(workspace:GetServerTimeNow() - start - 0.25) < 0.000001)
local stats = game:GetService('Stats')
assert(not stats.MemoryTrackingEnabled and #stats:GetMemoryUsageMbAllCategories() == 0)
local history = game:GetService('LogService'):GetLogHistory()
assert(#history == 1 and string.find(history[1].message, 'disabled'))
assert(not pcall(function() Instance.new('Folder'):GetDeviceAcceleration() end))
]])
assert(result.status == 'finished', result.error)
local missing = make().run([[
local input = game:GetService('UserInputService')
assert(not input.AccelerometerEnabled and not input.GyroscopeEnabled)
assert(not pcall(function() input:GetDeviceGravity() end))
assert(not pcall(function() input:GetDeviceAcceleration() end))
assert(not pcall(function() input:GetDeviceRotation() end))
assert(not pcall(function() workspace:GetServerTimeNow() end))
assert(not pcall(function() game:GetService('Stats'):GetMemoryUsageMbAllCategories() end))
]])
assert(missing.status == 'finished', missing.error)
assert(not pcall(function() make({sensorSamples={rotation=roblox.CFrame.new()}}) end))
assert(not pcall(function() make({serverEpoch=0/0}) end))
