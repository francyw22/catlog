-- Simulated server fixtures and host-provided transports, never real traffic.
local Logger = require('./logger')
local roblox = require('@lune/roblox')
local luau = require('@lune/luau')
local calls = {}
local function record(kind, ...) table.insert(calls, {kind=kind, values=table.pack(...)}) end
local adapters = {
    network={FireClient=function(...) record('client', ...) end,
             FireAllClients=function(...) record('all', ...) end},
    commerce={PromptBulkPurchase=function(player, items, options)
        record('bulk', player, items[1].Id, options.mode)
        items[1].Id = 'mutated'
        options.mode = 'mutated'
    end},
}
local function make(options, bridges)
    return Logger.new({roblox=roblox, reflection=roblox.getReflectionDatabase(), typeof=typeof, adapters=bridges,
        load=function(source, env)
            local fn = luau.load(source, {environment=env, injectGlobals=false})
            setfenv(fn, env); return fn
        end}, options)
end
local server = make({serverMode=true, serverPlayers={{userId=123,name='One'},{userId=456,name='Two',localeId='es-es'}}}, adapters)
local result = server.run([[
local players = game:GetService('Players')
local one, two = players:GetPlayerByUserId(123), players:GetPlayerByUserId(456)
assert(one.Name == 'One' and two.Name == 'Two' and two.LocaleId == 'es-es')
assert(players.LocalPlayer == nil and #players:GetPlayers() == 2)
assert(players:GetPlayerByUserId(0) == nil)
local remote = Instance.new('RemoteEvent')
remote:FireClient(one, 'hello', nil, 5)
remote:FireAllClients('everyone')
assert(not pcall(function() remote:FireClient(Instance.new('Part'), 'bad') end))
local unreliable = Instance.new('UnreliableRemoteEvent')
unreliable:FireClient(two, 'fast')
local market = game:GetService('MarketplaceService')
local items = {{Type=Enum.MarketplaceProductType.AvatarAsset, Id='123',
    PurchaseOptions={{Type=Enum.PurchaseOption.TimedOption,Value=60}}}}
local options = {mode='test'}
market:PromptBulkPurchase(two, items, options)
assert(items[1].Id == '123' and options.mode == 'test')
assert(not pcall(function() market:PromptBulkPurchase(two, {}, {}) end))
assert(not pcall(function() market:PromptBulkPurchase(two, {{Type=Enum.Material.Plastic,Id='1'}}, {}) end))
assert(not pcall(function() market:PromptBulkPurchase(two, {{Type=Enum.MarketplaceProductType.AvatarAsset,Id='1',
    PurchaseOptions={{Type=Enum.PurchaseOption.TimedOption}}}}, {}) end))
]])
assert(result.status == 'finished', result.error)
assert(#calls == 4)
assert(calls[1].kind == 'client' and calls[1].values.n == 5 and calls[1].values[2].UserId == 123
    and calls[1].values[3] == 'hello' and calls[1].values[4] == nil and calls[1].values[5] == 5)
assert(calls[2].kind == 'all' and calls[2].values[2] == 'everyone')
assert(calls[3].kind == 'client' and calls[3].values[2].UserId == 456)
assert(calls[4].kind == 'bulk' and calls[4].values[1].UserId == 456 and calls[4].values[2] == '123' and calls[4].values[3] == 'test')
local client = make(nil, adapters).run([[
local remote = Instance.new('RemoteEvent')
assert(not pcall(function() remote:FireAllClients('no') end))
assert(not pcall(function() remote:FireClient(game:GetService('Players').LocalPlayer, 'no') end))
assert(not pcall(function() game:GetService('MarketplaceService'):PromptBulkPurchase(game:GetService('Players').LocalPlayer, {}, {}) end))
]])
assert(client.status == 'finished', client.error)
local missing = make({serverMode=true,serverPlayers={{userId=123,name='One'}}}).run([[
local p = game:GetService('Players'):GetPlayerByUserId(123)
assert(not pcall(function() Instance.new('RemoteEvent'):FireClient(p, 'no') end))
assert(not pcall(function() Instance.new('RemoteEvent'):FireAllClients('no') end))
assert(not pcall(function() game:GetService('MarketplaceService'):PromptBulkPurchase(p,
    {{Type=Enum.MarketplaceProductType.AvatarAsset,Id='1'}}, {}) end))
]])
assert(missing.status == 'finished', missing.error)
assert(not pcall(function() make({serverPlayers={{userId=1,name='x'}}}) end))
assert(not pcall(function() make({serverMode=true,serverPlayers={{userId=1,name='x'},{userId=1,name='y'}}}) end))
