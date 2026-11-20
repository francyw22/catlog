--!nocheck
-- Optional, explicitly injected integrations. No adapter is installed by the
-- standalone driver. An adapter is trusted host code, not a sandbox boundary.
-- Missing functionality fails rather than inventing purchases, rendering or
-- data from a live Roblox session.
local Bridges = {}
function Bridges.install(methods, restricted, api, adapters)
    adapters = adapters or {}
    assert(type(adapters) == 'table', 'adapters must be a table')
    local function register(name, classes, callback)
        assert(methods[name] == nil, 'bridge conflicts with an existing method: ' .. name)
        restricted[name] = classes
        methods[name] = callback
    end
    local function backend(group, name)
        local adapter = adapters[group]
        local fn = type(adapter) == 'table' and adapter[name]
        assert(type(fn) == 'function', group .. '.' .. name .. ' host adapter is unavailable')
        return fn
    end
    local function instance(obj, class)
        assert(api.objects[obj] and not api.destroyed[obj] and api.isA(obj, class), 'expected a live ' .. class)
    end
    local function integer(value, label)
        assert(type(value) == 'number' and value == value and value > 0 and value < math.huge and value % 1 == 0,
            label .. ' must be a positive finite integer')
    end
    local function enum(value, family)
        assert(api.typeof(value) == 'EnumItem' and value.EnumType == family, 'invalid enum')
    end
    local function prompt(self, name, player, ...)
        instance(player, 'Player')
        assert(player == api.localPlayer(), 'client prompts require the local player')
        local fn = backend('commerce', name)
        fn(player, ...)
        api.record(self, name, player, ...)
    end
    register('PromptRobloxSubscriptionPurchase', {'MarketplaceService'}, function(self, player)
        instance(self, 'MarketplaceService'); prompt(self, 'PromptRobloxSubscriptionPurchase', player)
    end)
    register('PromptSubscriptionPurchase', {'MarketplaceService'}, function(self, player, id)
        instance(self, 'MarketplaceService')
        assert(type(id) == 'string' and #id > 0, 'subscription ID must be a nonempty string')
        prompt(self, 'PromptSubscriptionPurchase', player, id)
    end)
    register('OpenShop', {'MarketplaceService'}, function(self, player)
        instance(self, 'MarketplaceService'); prompt(self, 'OpenShop', player)
    end)
    for _, name in ipairs({'PromptGamePassPurchase', 'PromptBundlePurchase'}) do
        register(name, {'MarketplaceService'}, function(self, player, id)
            instance(self, 'MarketplaceService'); integer(id, 'item ID'); prompt(self, name, player, id)
        end)
    end
    for _, name in ipairs({'PromptPurchase', 'PromptProductPurchase'}) do
        register(name, {'MarketplaceService'}, function(self, player, id, equip, currency)
            instance(self, 'MarketplaceService'); integer(id, 'item ID')
            assert(equip == nil or type(equip) == 'boolean', 'equipIfPurchased must be boolean')
            if currency ~= nil then enum(currency, api.enum.CurrencyType) end
            prompt(self, name, player, id, equip, currency)
        end)
    end
    register('InspectPlayerFromUserId', {'GuiService'}, function(self, userId)
        instance(self, 'GuiService'); integer(userId, 'user ID')
        backend('avatar', 'InspectPlayerFromUserId')(userId)
        api.record(self, 'InspectPlayerFromUserId', userId)
    end)
    register('InspectPlayerFromHumanoidDescription', {'GuiService'}, function(self, description, name)
        instance(self, 'GuiService'); instance(description, 'HumanoidDescription')
        assert(type(name) == 'string', 'player name must be a string')
        backend('avatar', 'InspectPlayerFromHumanoidDescription')(description, name)
        api.record(self, 'InspectPlayerFromHumanoidDescription', description, name)
    end)
    register('GetAppliedDescription', {'Humanoid'}, function(self)
        instance(self, 'Humanoid')
        local description = backend('avatar', 'GetAppliedDescription')(self)
        instance(description, 'HumanoidDescription')
        -- An isolated copy must be returned, not the host's cached object.
        return methods.Clone(description)
    end)
    register('Emit', {'ParticleEmitter'}, function(self, count)
        instance(self, 'ParticleEmitter')
        if count == nil then count = 16 end
        assert(type(count) == 'number' and count == count and count >= 0 and count < math.huge and count % 1 == 0,
            'particle count must be a nonnegative finite integer')
        backend('effects', 'Emit')(self, count)
        api.record(self, 'Emit', count)
    end)
    register('Clear', {'ParticleEmitter', 'Trail'}, function(self)
        local class = api.objects[self]
        assert((class == 'ParticleEmitter' or class == 'Trail') and not api.destroyed[self], 'Clear requires a live emitter or trail')
        backend('effects', 'Clear')(self)
        api.record(self, 'Clear')
    end)
    register('PlayLocalSound', {'SoundService'}, function(self, sound)
        instance(self, 'SoundService'); instance(sound, 'Sound')
        -- The backend is responsible for an independent, non-looping local copy.
        backend('audio', 'PlayLocalSound')(sound)
        api.record(self, 'PlayLocalSound', sound)
    end)
    register('GetImageForKeyCode', {'UserInputService'}, function(self, key)
        instance(self, 'UserInputService'); enum(key, api.enum.KeyCode)
        local result = backend('input', 'GetImageForKeyCode')(key)
        assert(type(result) == 'string', 'input adapter must return a content ID string')
        return result
    end)
    register('ApplyMesh', {'MeshPart'}, function(self, source)
        instance(self, 'MeshPart'); instance(source, 'MeshPart')
        -- The host must update opaque collision/render data; the mock cannot
        -- derive it by copying identifiers. Only commit reflected fields after
        -- the host accepts the operation.
        backend('mesh', 'ApplyMesh')(self, source)
        local changed = {}
        for _, field in ipairs({'MeshContent','TextureContent','MeshId','TextureID','RenderFidelity',
                'CollisionFidelity','FluidFidelity','MeshSize'}) do
            local value = api.properties[source][field]
            if api.properties[self][field] ~= value then
                api.properties[self][field] = value
                table.insert(changed, field)
            end
        end
        api.record(self, 'ApplyMesh', source)
        for _, field in ipairs(changed) do api.propertyChanged(self, field) end
    end)
end
return Bridges
