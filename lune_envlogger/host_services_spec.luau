local Logger = require('./logger')
local roblox = require('@lune/roblox')
local luau = require('@lune/luau')
local mixer, harmonyTarget, inputName, inputGuid = 1, nil, nil, nil
local function new(options, withHost)
    return Logger.new({roblox=roblox, reflection=roblox.getReflectionDatabase(), typeof=typeof,
        adapters=withHost and {harmony={
            SetHarmonyMemoryTarget=function(value) harmonyTarget = value end,
            ResetHarmonyMemoryTarget=function() harmonyTarget = nil end,
            GetHarmonyQualityLevel=function() return harmonyTarget and 40 or 90 end,
        }, audio={SetInputDevice=function(name, guid) inputName, inputGuid = name, guid end}} or nil,
        totalMemoryUsageMb=withHost and function() return 42.5 end or nil,
        audioMixerTime=withHost and function() return mixer end or nil,
        physicsMetrics=withHost and function() return {fps=59.5, throttling=80, awakeParts=3} end or nil,
        load=function(text, env)
            local fn = luau.load(text, {environment=env, injectGlobals=false})
            setfenv(fn, env)
            return fn
        end}, options)
end
local logger = new({internalTestCapabilities=true, memoryCategoryNames={'Engine', 'Script'}}, true)
local result = logger.run([[
local stats = game:GetService('Stats')
assert(stats:GetTotalMemoryUsageMb() == 42.5)
assert(stats:GetHarmonyQualityLevel() == 90)
stats:SetHarmonyMemoryTarget(500)
assert(stats:GetHarmonyQualityLevel() == 40)
assert(not pcall(function() stats:SetHarmonyMemoryTarget(-1) end))
stats:ResetHarmonyMemoryTarget()
assert(stats:GetHarmonyQualityLevel() == 90)
local names = stats:GetMemoryCategoryNames()
assert(#names == 2 and names[1] == 'Engine' and names[2] == 'Script')
names[1] = 'mutated'
assert(stats:GetMemoryCategoryNames()[1] == 'Engine')
local soundService = game:GetService('SoundService')
assert(soundService:GetMixerTime() == 1)
soundService:SetInputDevice('Fixture microphone', 'fixture-guid')
assert(not pcall(function() soundService:SetInputDevice('Fixture microphone', 7) end))
assert(workspace:GetRealPhysicsFPS() == 59.5 and workspace:GetPhysicsThrottling() == 80 and workspace:GetNumAwakeParts() == 3)
local input = game:GetService('UserInputService')
assert(input:CreateVirtualInput() == nil)
local layer = Instance.new('ScreenGui', game:GetService('Players').LocalPlayer.PlayerGui)
assert(input:CreateVirtualInput(layer) == nil)
assert(not pcall(function() input:CreateVirtualInput(Instance.new('Folder')) end))
local beam = Instance.new('Beam')
beam:SetTextureOffset(); beam:SetTextureOffset(0.5)
assert(not pcall(function() beam:SetTextureOffset('bad') end))
beam.Texture = 'rbxassetid://123'
assert(not pcall(function() beam:SetTextureOffset(0.5) end))
]])
assert(result.status == 'finished', result.error)
assert(inputName == 'Fixture microphone' and inputGuid == 'fixture-guid')
local missing = new().run([[
assert(not pcall(function() game:GetService('Stats'):GetTotalMemoryUsageMb() end))
assert(not pcall(function() game:GetService('Stats'):GetMemoryCategoryNames() end))
assert(not pcall(function() game:GetService('Stats'):SetHarmonyMemoryTarget(100) end))
assert(not pcall(function() game:GetService('Stats'):GetHarmonyQualityLevel() end))
assert(not pcall(function() game:GetService('Stats'):ResetHarmonyMemoryTarget() end))
assert(not pcall(function() game:GetService('SoundService'):GetMixerTime() end))
assert(not pcall(function() game:GetService('SoundService'):SetInputDevice('name', 'guid') end))
assert(not pcall(function() workspace:GetRealPhysicsFPS() end))
assert(not pcall(function() workspace:GetPhysicsThrottling() end))
assert(not pcall(function() workspace:GetNumAwakeParts() end))
]])
assert(missing.status == 'finished', missing.error)
local unauthorized = new(nil, true).run([[
local stats = game:GetService('Stats')
assert(not pcall(function() stats:SetHarmonyMemoryTarget(123) end))
assert(not pcall(function() stats:GetHarmonyQualityLevel() end))
assert(not pcall(function() stats:ResetHarmonyMemoryTarget() end))
assert(not pcall(function() game:GetService('SoundService'):SetInputDevice('name', 'guid') end))
]])
assert(unauthorized.status == 'finished', unauthorized.error)
local calls = 0
local bad = Logger.new({roblox=roblox, reflection=roblox.getReflectionDatabase(), typeof=typeof,
    totalMemoryUsageMb=function() return -1 end,
    physicsMetrics=function() return {fps=-1, throttling=101, awakeParts=1.5} end,
    audioMixerTime=function() calls += 1; return 3-calls end,
    load=function(text, env)
        local fn = luau.load(text, {environment=env, injectGlobals=false})
        setfenv(fn, env)
        return fn
    end}).run([[
assert(not pcall(function() game:GetService('Stats'):GetTotalMemoryUsageMb() end))
assert(not pcall(function() workspace:GetRealPhysicsFPS() end))
assert(not pcall(function() workspace:GetPhysicsThrottling() end))
assert(not pcall(function() workspace:GetNumAwakeParts() end))
local audio = game:GetService('SoundService')
assert(audio:GetMixerTime() == 2)
assert(not pcall(function() audio:GetMixerTime() end))
]])
assert(bad.status == 'finished', bad.error)
