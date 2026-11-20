-- Adapters are trusted host callbacks. Tests exercise dispatch, argument
-- validation, copy semantics and explicit failure when no backend is installed.
local Logger = require('./logger')
local roblox = require('@lune/roblox')
local luau = require('@lune/luau')
local calls = {}
local function log(name, ...) table.insert(calls, {name=name, values=table.pack(...)}) end
local adapters = {
    commerce = {}, avatar = {}, effects = {}, audio = {}, input = {}, mesh = {},
}
for _, name in ipairs({'PromptRobloxSubscriptionPurchase', 'PromptSubscriptionPurchase', 'OpenShop',
    'PromptPurchase', 'PromptProductPurchase', 'PromptGamePassPurchase', 'PromptBundlePurchase'}) do
    adapters.commerce[name] = function(...) log(name, ...) end
end
adapters.avatar.InspectPlayerFromUserId = function(...) log('InspectPlayerFromUserId', ...) end
adapters.avatar.InspectPlayerFromHumanoidDescription = function(...) log('InspectPlayerFromHumanoidDescription', ...) end
adapters.avatar.GetAppliedDescription = function(humanoid)
    log('GetAppliedDescription', humanoid)
    return humanoid:FindFirstChildOfClass('HumanoidDescription')
end
adapters.avatar.ReplaceBodyPartR15 = function(humanoid, bodyPart, replacement)
    log('ReplaceBodyPartR15', humanoid, bodyPart, replacement)
    local character = humanoid.Parent
    local old = character:FindFirstChild(bodyPart.Name)
    replacement.CFrame = old.CFrame
    old.Parent = nil
    replacement.Parent = character
    return true
end
adapters.effects.Emit = function(...) log('Emit', ...) end
adapters.effects.Clear = function(...) log('Clear', ...) end
adapters.audio.PlayLocalSound = function(...) log('PlayLocalSound', ...) end
adapters.input.GetImageForKeyCode = function(key) log('GetImageForKeyCode', key); return 'rbxassetid://55' end
adapters.mesh.ApplyMesh = function(...) log('ApplyMesh', ...) end
local function new(host)
    return Logger.new({roblox=roblox, reflection=roblox.getReflectionDatabase(), typeof=typeof, adapters=host,
        load=function(text, env)
            local fn = luau.load(text, {environment=env, injectGlobals=false})
            setfenv(fn, env)
            return fn
        end})
end
local result = new(adapters).run([[
local player = game:GetService('Players').LocalPlayer
local market = game:GetService('MarketplaceService')
assert(game.MarketplaceService == market)
market:PromptRobloxSubscriptionPurchase(player)
market:PromptSubscriptionPurchase(player, 'sub_123')
market:OpenShop(player)
market:PromptPurchase(player, 11, false, Enum.CurrencyType.Default)
market:PromptProductPurchase(player, 12)
market:PromptGamePassPurchase(player, 13)
market:PromptBundlePurchase(player, 14)
assert(not pcall(function() market:PromptProductPurchase(player, -1) end))
assert(not pcall(function() market:PromptSubscriptionPurchase(player, '') end))
assert(not pcall(function() market:PromptPurchase(player, 11, 'bad') end))
assert(not pcall(function() market:OpenShop(Instance.new('Part')) end))
local gui = game:GetService('GuiService')
gui:InspectPlayerFromUserId(123)
local humanoid = Instance.new('Humanoid')
local desc = Instance.new('HumanoidDescription', humanoid)
desc.Name = 'cached'
gui:InspectPlayerFromHumanoidDescription(desc, 'Test')
local copy = humanoid:GetAppliedDescription()
assert(copy ~= desc and copy.Name == 'cached')
copy.Name = 'changed'; assert(desc.Name == 'cached')
assert(not pcall(function() gui:InspectPlayerFromUserId(0) end))
local emitter = Instance.new('ParticleEmitter')
emitter:Emit(); emitter:Emit(5); emitter:Clear()
local trail = Instance.new('Trail'); trail:Clear()
assert(not pcall(function() emitter:Emit(-1) end))
assert(not pcall(function() Instance.new('Part'):Clear() end))
local sound = Instance.new('Sound')
sound.Looped = true
game:GetService('SoundService'):PlayLocalSound(sound)
assert(sound.Looped and not sound.Playing)
local input = game:GetService('UserInputService')
assert(input:GetImageForKeyCode(Enum.KeyCode.ButtonA) == 'rbxassetid://55')
assert(not pcall(function() input:GetImageForKeyCode(Enum.Material.Plastic) end))
local source = Instance.new('MeshPart'); source.TextureID = 'rbxassetid://7'
local target = Instance.new('MeshPart'); local changes = 0
target:GetPropertyChangedSignal('TextureID'):Connect(function() changes += 1 end)
target:ApplyMesh(source)
assert(target.TextureID == source.TextureID and changes == 1)
assert(not pcall(function() target:ApplyMesh(Instance.new('Part')) end))
local rig = Instance.new('Model')
local h = Instance.new('Humanoid', rig); h.RigType = Enum.HumanoidRigType.R15
local missingPart = Instance.new('Part'); missingPart.Name = 'LeftHand'
assert(not h:ReplaceBodyPartR15(Enum.BodyPartR15.LeftHand, missingPart))
local old = Instance.new('Part', rig); old.Name = 'Head'; old.Position = Vector3.new(3,4,5)
local replacement = Instance.new('Part'); replacement.Name = 'Head'
assert(h:ReplaceBodyPartR15(Enum.BodyPartR15.Head, replacement))
assert(old.Parent == nil and replacement.Parent == rig and replacement.Position == Vector3.new(3,4,5))
assert(not pcall(function() h:ReplaceBodyPartR15(Enum.BodyPartR15.Head, Instance.new('Part')) end))
]])
assert(result.status == 'finished', result.error)
assert(#calls == 18, 'unexpected number of adapter calls: ' .. #calls)
assert(calls[18].name == 'ReplaceBodyPartR15')
assert(calls[1].name == 'PromptRobloxSubscriptionPurchase' and calls[1].values.n == 1)
assert(calls[2].name == 'PromptSubscriptionPurchase' and calls[2].values[2] == 'sub_123')
assert(calls[4].name == 'PromptPurchase' and calls[4].values[2] == 11 and calls[4].values[3] == false)
assert(calls[8].name == 'InspectPlayerFromUserId' and calls[8].values[1] == 123)
assert(calls[11].name == 'Emit' and calls[11].values[2] == 16)
assert(calls[12].name == 'Emit' and calls[12].values[2] == 5)
assert(calls[13].name == 'Clear' and calls[14].name == 'Clear')
assert(calls[15].name == 'PlayLocalSound' and calls[16].name == 'GetImageForKeyCode' and calls[17].name == 'ApplyMesh')
local missing = new(nil).run([[
local player = game:GetService('Players').LocalPlayer
local market = game:GetService('MarketplaceService')
assert(not pcall(function() market:PromptPurchase(player, 1) end))
assert(not pcall(function() market:PromptProductPurchase(player, 1) end))
assert(not pcall(function() market:PromptGamePassPurchase(player, 1) end))
assert(not pcall(function() market:PromptBundlePurchase(player, 1) end))
assert(not pcall(function() market:PromptSubscriptionPurchase(player, 'sub') end))
assert(not pcall(function() market:PromptRobloxSubscriptionPurchase(player) end))
assert(not pcall(function() market:OpenShop(player) end))
local gui = game:GetService('GuiService')
assert(not pcall(function() gui:InspectPlayerFromUserId(1) end))
assert(not pcall(function() gui:InspectPlayerFromHumanoidDescription(Instance.new('HumanoidDescription'), 'name') end))
local emitter = Instance.new('ParticleEmitter')
assert(not pcall(function() emitter:Emit(5) end))
assert(not pcall(function() emitter:Clear() end))
assert(not pcall(function() Instance.new('Trail'):Clear() end))
assert(not pcall(function() game:GetService('SoundService'):PlayLocalSound(Instance.new('Sound')) end))
assert(not pcall(function() game:GetService('UserInputService'):GetImageForKeyCode(Enum.KeyCode.ButtonA) end))
assert(not pcall(function() Instance.new('MeshPart'):ApplyMesh(Instance.new('MeshPart')) end))
assert(not pcall(function() Instance.new('Humanoid'):GetAppliedDescription() end))
]])
assert(missing.status == 'finished', missing.error)
local fail = new({mesh={ApplyMesh=function() error('backend failure') end}}).run([[
local source = Instance.new('MeshPart'); source.TextureID = 'rbxassetid://7'
local target = Instance.new('MeshPart'); local before = target.TextureID
assert(not pcall(function() target:ApplyMesh(source) end))
assert(target.TextureID == before)
]])
assert(fail.status == 'finished', fail.error)
