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
    register('SetHarmonyMemoryTarget', {'Stats'}, function(self, targetMB)
        instance(self, 'Stats'); assert(api.internalTest, 'SetHarmonyMemoryTarget requires InternalTest capability')
        integer(targetMB, 'memory target')
        backend('harmony', 'SetHarmonyMemoryTarget')(targetMB)
        api.record(self, 'SetHarmonyMemoryTarget', targetMB)
    end)
    register('ResetHarmonyMemoryTarget', {'Stats'}, function(self)
        instance(self, 'Stats'); assert(api.internalTest, 'ResetHarmonyMemoryTarget requires InternalTest capability')
        backend('harmony', 'ResetHarmonyMemoryTarget')()
        api.record(self, 'ResetHarmonyMemoryTarget')
    end)
    register('GetHarmonyQualityLevel', {'Stats'}, function(self)
        instance(self, 'Stats'); assert(api.internalTest, 'GetHarmonyQualityLevel requires InternalTest capability')
        local value = backend('harmony', 'GetHarmonyQualityLevel')()
        assert(type(value) == 'number' and value == value and value >= 0 and value <= 100 and value % 1 == 0,
            'host returned invalid quality level')
        return value
    end)
    register('PromptBulkPurchase', {'MarketplaceService'}, function(self, player, lineItems, options)
        instance(self, 'MarketplaceService'); instance(player, 'Player')
        assert(api.serverMode and api.serverPlayer(player), 'bulk purchase requires a player in the simulated server')
        assert(type(lineItems) == 'table' and #lineItems >= 1 and #lineItems <= 20, 'bulk purchase requires 1 to 20 items')
        assert(type(options) == 'table', 'bulk purchase options must be a dictionary')
        local copied, count = {}, 0
        for k, item in pairs(lineItems) do
            count += 1
            assert(type(k) == 'number' and k % 1 == 0 and k >= 1 and k <= #lineItems and type(item) == 'table',
                'lineItems must be a dense array of dictionaries')
            enum(item.Type, api.enum.MarketplaceProductType)
            assert(type(item.Id) == 'string' and #item.Id > 0, 'item Id must be a nonempty string')
            local entry = {Type=item.Type, Id=item.Id}
            if item.PurchaseOptions ~= nil then
                local purchase = item.PurchaseOptions
                assert(type(purchase) == 'table' and #purchase <= 1, 'at most one purchase option is allowed')
                local length = 0
                for index, value in pairs(purchase) do
                    length += 1
                    assert(index == 1 and type(value) == 'table', 'invalid purchase option')
                    enum(value.Type, api.enum.PurchaseOption)
                    if value.Type == api.enum.PurchaseOption.TimedOption then
                        assert(type(value.Value) == 'number' and value.Value > 0 and value.Value < math.huge,
                            'timed option requires positive finite seconds')
                    end
                    entry.PurchaseOptions = {{Type=value.Type, Value=value.Value}}
                end
                assert(length == #purchase, 'purchase options must be a dense array')
                if length == 0 then entry.PurchaseOptions = {} end
            end
            copied[k] = entry
        end
        assert(count == #lineItems, 'lineItems must be a dense array')
        backend('commerce', 'PromptBulkPurchase')(player, copied, table.clone(options))
        api.record(self, 'PromptBulkPurchase', player, lineItems, options)
    end)
    register('FireClient', {'RemoteEvent', 'UnreliableRemoteEvent'}, function(self, player, ...)
        assert((api.objects[self] == 'RemoteEvent' or api.objects[self] == 'UnreliableRemoteEvent')
            and not api.destroyed[self], 'expected a live remote event')
        instance(player, 'Player')
        assert(api.serverMode and api.serverPlayer(player), 'FireClient requires a player in the simulated server')
        backend('network', 'FireClient')(self, player, ...)
        api.record(self, 'FireClient', player, ...)
    end)
    register('FireAllClients', {'RemoteEvent', 'UnreliableRemoteEvent'}, function(self, ...)
        assert((api.objects[self] == 'RemoteEvent' or api.objects[self] == 'UnreliableRemoteEvent')
            and not api.destroyed[self], 'expected a live remote event')
        assert(api.serverMode, 'FireAllClients requires the simulated server')
        backend('network', 'FireAllClients')(self, ...)
        api.record(self, 'FireAllClients', ...)
    end)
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
    register('ReplaceBodyPartR15', {'Humanoid'}, function(self, bodyPart, replacement)
        instance(self, 'Humanoid'); instance(replacement, 'BasePart')
        enum(bodyPart, api.enum.BodyPartR15)
        local character = self.Parent
        if self.RigType ~= api.enum.HumanoidRigType.R15 or character == nil
            or not api.objects[character] or not api.isA(character, 'Model') or bodyPart.Name == 'Unknown' then return false end
        local partName = bodyPart.Name == 'RootPart' and 'HumanoidRootPart' or bodyPart.Name
        local old = methods.FindFirstChild(character, partName)
        if not old or not api.isA(old, 'BasePart') then return false end
        assert(replacement ~= old and replacement.Name == partName, 'replacement part name must match body part')
        local success = backend('avatar', 'ReplaceBodyPartR15')(self, bodyPart, replacement)
        assert(type(success) == 'boolean', 'avatar adapter must return a boolean')
        if success then
            assert(replacement.Parent == character and old.Parent ~= character,
                'avatar adapter reported success without replacing the body part')
        end
        api.record(self, 'ReplaceBodyPartR15', bodyPart, replacement)
        return success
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
    register('SetInputDevice', {'SoundService'}, function(self, nameOrInstance, guidOrPin)
        instance(self, 'SoundService'); assert(api.internalTest, 'SetInputDevice requires InternalTest capability')
        assert(type(nameOrInstance) == 'string' or (api.objects[nameOrInstance] and not api.destroyed[nameOrInstance]),
            'input device must be a name or live Instance')
        assert(type(guidOrPin) == 'string', 'input device GUID or pin must be a string')
        backend('audio', 'SetInputDevice')(nameOrInstance, guidOrPin)
        api.record(self, 'SetInputDevice', nameOrInstance, guidOrPin)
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
