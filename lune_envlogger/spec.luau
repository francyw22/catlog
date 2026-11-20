-- Portable core contract test, run with Luau CLI or Lune.
local Logger = require('./logger')
local function loader(source, env)
    local fn, err = loadstring(source, 'Script')
    assert(fn, err)
    setfenv(fn, env)
    return fn
end
local function new(opts)
    return Logger.new({load=loader, roblox={}, typeof=typeof}, opts)
end
-- Independently exercise the fixed-step dispatch budget on both runtimes.
do
    local Fixed = require('./fixed_simulation')
    local family = {}
    local frequency = {Name='Hz60', EnumType=family}
    local now, count, exhausted = 0, 0, false
    local fixed = Fixed.new({enum={StepFrequency=family}, typeof=function() return 'EnumItem' end,
        clock=function() return now end, maxSteps=3,
        connection=function() return {Connected=true} end,
        invoke=function(fn, dt) fn(dt) end,
        limited=function() return exhausted end, exhaust=function() exhausted = true end})
    fixed.bind(function() count += 1 end, frequency, 1)
    now = 10
    fixed.advance()
    assert(count == 3 and exhausted)
end
-- Portable stream lifecycle; the test host only records data, it opens no socket.
do
    local StreamType, State = {}, {}
    local socket = {EnumType=StreamType}; StreamType.WebSocket = socket
    local sse = {EnumType=StreamType}; StreamType.SSE = sse
    for _, name in ipairs({'Connecting', 'Open', 'Closed', 'Error'}) do State[name] = {Name=name} end
    local notify, sent, closed, types = nil, {}, 0, {}
    local stream = require('./web_stream').new({enum={WebStreamClientType=StreamType, WebStreamClientState=State},
        typeof=function(v) return type(v) == 'table' and v.EnumType and 'EnumItem' or typeof(v) end,
        mockTypes=types, signal=function() return {listeners={}} end,
        fire=function(sig, ...) for _, fn in ipairs(sig.listeners) do fn(...) end end,
        open=function(_, _, callback)
            notify = callback
            return {send=function(text) table.insert(sent,text) end, close=function() closed += 1 end}
        end})
    local c = stream.create(socket, {})
    local seen = 0
    table.insert(c.Opened.listeners, function() seen += 1 end)
    table.insert(c.Closed.listeners, function() seen += 10 end)
    assert(c.ConnectionState == State.Connecting and types[c] == 'WebStreamClient')
    assert(not pcall(function() c:Send('early') end))
    assert(notify('Opened', 200, 'headers'))
    c:Send('message'); assert(sent[1] == 'message' and seen == 1)
    c:Close(); c:Close()
    assert(c.ConnectionState == State.Closed and closed == 1 and seen == 11)
    assert(not notify('MessageReceived', 'late'))
end
-- Host-driven receipt routing has a portable Luau core; no transaction is
-- generated, persisted or acknowledged unless a supplied handler returns it.
do
    local ReceiptType, Decision = {}, {}
    local function item(family, name) local v={EnumType=family, Name=name}; family[name]=v; return v end
    local product = item(ReceiptType, 'DeveloperProduct')
    local transfer = item(ReceiptType, 'RobuxTransferSender')
    local processed = item(Decision, 'Processed')
    local pending = item(Decision, 'NotProcessedYet')
    local types = {}
    local router = require('./receipts').new({enum={ReceiptType=ReceiptType, ReceiptDecision=Decision},
        mockTypes=types, typeof=function(v) return type(v) == 'table' and v.EnumType and 'EnumItem' or typeof(v) end})
    local fallback = router.bind(product, function() return pending end)
    local filtered = router.bind(product, function(r) r.ProductId = 99; return processed end, {1, 2})
    assert(types[filtered] == 'RBXScriptConnection' and filtered.Connected)
    assert(not pcall(function() router.bind(product, function() end, {2}) end))
    assert(not pcall(function() router.bind(product, function() end) end))
    assert(not pcall(function() router.bind(transfer, function() end, {1}) end))
    local input = {ReceiptType=product, ProductId=1}
    assert(router.deliver(input) == processed and input.ProductId == 1)
    assert(router.deliver({ReceiptType=product, ProductId=3}) == pending)
    filtered:Disconnect()
    assert(not filtered.Connected and router.deliver(input) == pending)
    fallback:Disconnect()
    local value, reason = router.deliver(input)
    assert(value == nil and reason == 'unhandled')
    local bad = router.bind(product, function() error('failure') end)
    value, reason = router.deliver(input)
    assert(value == nil and reason == 'handler_error')
    bad:Disconnect()
    local yielding = router.bind(product, function() coroutine.yield(); return processed end)
    value, reason = router.deliver(input)
    assert(value == nil and reason == 'handler_yielded')
    yielding:Disconnect()
    router.bind(product, function() return 'Processed' end)
    value, reason = router.deliver(input)
    assert(value == nil and reason == 'invalid_decision')
end
-- Test the join planner itself on both Luau CLI and Lune without depending on
-- Roblox datatypes; the integration tests use real Lune Vector3/CFrame values.
do
    local vectorMeta = {}
    vectorMeta.__index = function(v, key)
        if key == 'Magnitude' then return math.sqrt(v.X*v.X + v.Y*v.Y + v.Z*v.Z) end
        if key == 'Dot' then return function(a, b) return a.X*b.X + a.Y*b.Y + a.Z*b.Z end end
    end
    vectorMeta.__sub = function(a, b) return setmetatable({X=a.X-b.X,Y=a.Y-b.Y,Z=a.Z-b.Z}, vectorMeta) end
    local function vector(x,y,z) return setmetatable({X=x,Y=y,Z=z}, vectorMeta) end
    local function frame(x)
        return {Position=vector(x,0,0), XVector=vector(1,0,0), YVector=vector(0,1,0), ZVector=vector(0,0,1),
            VectorToObjectSpace=function(_, v) return v end}
    end
    local shape, surface = {}, {Name='Weld'}
    local a, b = {}, {}
    local properties = {[a]={CFrame=frame(0), Size=vector(2,2,2), Shape=shape, RightSurface=surface},
        [b]={CFrame=frame(2), Size=vector(2,2,2), Shape=shape, LeftSurface=surface}}
    local api = {objects={[a]='Part', [b]='Part'}, properties=properties, enum={PartType={Block=shape}},
        connected=function() return false end}
    local planner = require('./planar_join')
    local plan = planner.plan({a}, {b}, api)
    assert(#plan == 1 and plan[1][1] == a and plan[1][2] == b)
    properties[b].LeftSurface = {Name='Hinge'}
    assert(not pcall(function() planner.plan({a}, {b}, api) end))
    properties[b].CFrame = frame(10)
    assert(#planner.plan({a}, {b}, api) == 0)
end
-- Opaque secrets are portable Luau values. Only the trusted host owns an
-- unwrap capability; this does not make the logger an isolated secret vault.
do
    local types = {}
    local secrets = require('./secrets').new(types, 64)
    local secret = secrets.new('fixture-value')
    local derived = secret:AddPrefix('Bearer '):AddSuffix('!')
    assert(types[secret] == 'Secret' and secrets.unwrap(secret) == 'fixture-value')
    assert(secrets.unwrap(derived) == 'Bearer fixture-value!')
    assert(tostring(derived) == '<Secret>' and getmetatable(derived) == 'locked')
    assert(not pcall(function() derived.Value = 'bad' end))
    assert(not pcall(function() return derived.Value end))
    assert(not pcall(function() return secret:AddSuffix(string.rep('x', 65)) end))
    assert(not pcall(function() return secrets.unwrap({}) end))
    local injected = Logger.new({load=loader, roblox={}, typeof=typeof,
        getSecret=function(key) if key == 'TEST' then return 'fixture-value' end end}).run([[
local secret = game:GetService('HttpService'):GetSecret('TEST')
assert(typeof(secret) == 'Secret' and tostring(secret) == '<Secret>')
assert(typeof(secret:AddPrefix('p'):AddSuffix('s')) == 'Secret')
assert(not pcall(function() return secret.Value end))
print(secret)
]])
    assert(injected.status == 'finished', injected.error)
    for _, event in ipairs(injected.events) do assert(not string.find(event, 'fixture%-value')) end
    local missing = new().run([[assert(not pcall(function() game:GetService('HttpService'):GetSecret('TEST') end))]])
    assert(missing.status == 'finished', missing.error)
end
local r = new().run([[
local folder = Instance.new('Folder')
folder.Name = 'test'
local part = Instance.new('Part', folder)
part.Name = 'child'
assert(part:IsA('BasePart'))
assert(folder:FindFirstChild('child') == part)
local changed = 0
folder:GetAttributeChangedSignal('x'):Connect(function() changed += 1 end)
folder:SetAttribute('x', 7)
assert(folder:GetAttribute('x') == 7 and changed == 1)
part.Parent = nil
assert(#folder:GetChildren() == 0)
print('ok')
]])
assert(r.status == 'finished', r.status)
assert(table.find(r.events, 'print("ok")'))
local portableSound = new().run([[
local sound = Instance.new('Sound')
sound.TimePosition = 2
sound:Play()
assert(sound.Playing and sound.IsPlaying and sound.TimePosition == 2 and sound.TimeLength == 0)
sound:Pause(); assert(sound.IsPaused and sound.TimePosition == 2)
sound:Resume(); assert(sound.Playing)
sound:Stop(); assert(sound.TimePosition == 0 and not sound.Playing)
]])
assert(portableSound.status == 'finished', portableSound.error)
local portableServices = new().run([[
local run = game:GetService('RunService')
assert(run:IsRunning() and run:IsClient() and not run:IsRunMode() and not run:IsResimulating())
local teams = game:GetService('Teams')
local team = Instance.new('Team', teams)
assert(#teams:GetTeams() == 1 and teams:GetTeams()[1] == team)
team:Destroy()
assert(#teams:GetTeams() == 0)
]])
assert(portableServices.status == 'finished', portableServices.error)
-- Ephemeral server-only DataStore semantics, shared by both runtimes.
do
    local client = new().run([[assert(not pcall(function() game:GetService('DataStoreService'):GetDataStore('x') end))]])
    assert(client.status == 'finished', client.error)
    local server = new({serverMode=true, serverEpoch=1700000000}).run([[
local service = game:GetService('DataStoreService')
local store = service:GetDataStore('profiles')
assert(store == service:GetDataStore('profiles', 'global'))
assert(store ~= service:GetDataStore('profiles', 'other'))
assert(store:GetAsync('absent') == nil)
local notifications, last = 0, nil
local connection = store:OnUpdate('player', function(value) notifications += 1; last = value end)
local opts = Instance.new('DataStoreSetOptions')
opts:SetMetadata({kind='fixture', verified=true})
local initial = {level=3, inventory={'a','b'}}
local version = store:SetAsync('player', initial, {5, 9}, opts)
assert(type(version) == 'string' and notifications == 1 and last.level == 3)
initial.inventory[1] = 'changed'
local got, info = store:GetAsync('player')
assert(got.inventory[1] == 'a' and info.Version == version)
assert(not pcall(function() info.Version = 'forged' end))
assert(info.CreatedTime == 1700000000000 and info.UpdatedTime == info.CreatedTime)
local ids = info:GetUserIds(); ids[1] = 999; assert(info:GetUserIds()[1] == 5)
local metadata = info:GetMetadata(); metadata.kind = 'changed'; assert(info:GetMetadata().kind == 'fixture')
got.level = 99; assert(store:GetAsync('player').level == 3)
local historical, historicalInfo = store:GetVersionAsync('player', version)
assert(historical.level == 3 and historicalInfo.Version == version)
task.wait(0.1)
local changed, newer = store:UpdateAsync('player', function(value, keyInfo)
    assert(keyInfo.Version == version)
    value.level += 1
    return value, keyInfo:GetUserIds(), keyInfo:GetMetadata()
end)
assert(changed.level == 4 and newer.UpdatedTime > info.UpdatedTime and newer.CreatedTime == info.CreatedTime)
assert(newer:GetUserIds()[2] == 9 and newer:GetMetadata().kind == 'fixture')
assert(store:GetVersionAsync('player', version).level == 3)
assert(store:UpdateAsync('player', function() return nil end) == nil)
assert(store:GetAsync('player').level == 4)
local attempts = 0
local result = store:UpdateAsync('counter', function(v)
    attempts += 1
    if attempts == 1 then store:SetAsync('counter', 10) end
    return (v or 0) + 1
end)
assert(attempts == 2 and result == 11)
assert(store:IncrementAsync('counter', -2) == 9)
assert(not pcall(function() store:IncrementAsync('counter', 0.5) end))
store:SetAsync('bool', false)
assert(store:GetAsync('bool') == false)
assert(not pcall(function() store:IncrementAsync('bool') end))
assert(store:UpdateAsync('bool', function(v) assert(v == false); return false end) == false)
assert(not pcall(function() store:UpdateAsync('bool', function() task.wait(); return true end) end))
assert(store:GetAsync('bool') == false)
local cyclic = {}; cyclic.self = cyclic
assert(not pcall(function() store:SetAsync('bad', cyclic) end))
assert(not pcall(function() store:SetAsync('bad', 0/0) end))
assert(not pcall(function() store:SetAsync('bad', string.char(255)) end))
assert(not pcall(function() store:SetAsync('bad', {x=1, [1]=2}) end))
assert(not pcall(function() store:SetAsync('bad', nil) end))
local previous, previousInfo = store:RemoveAsync('player')
assert(previous.level == 4 and previousInfo.Version == newer.Version and store:GetAsync('player') == nil)
assert(store:GetVersionAsync('player', version).level == 3)
connection:Disconnect(); local count = notifications
store:SetAsync('player', {level=10})
assert(not connection.Connected and notifications == count)
assert(service:GetDataStore('profiles', 'other'):GetAsync('player') == nil)
local ordered = service:GetOrderedDataStore('scores')
assert(ordered == service:GetOrderedDataStore('scores', 'global') and ordered:IsA('GlobalDataStore'))
assert(ordered:SetAsync('a', 7) == nil)
ordered:SetAsync('b', 10); ordered:SetAsync('c', 7); ordered:SetAsync('d', -2)
local score, noInfo = ordered:GetAsync('a'); assert(score == 7 and noInfo == nil)
assert(not pcall(function() ordered:SetAsync('bad', 1.5) end))
assert(not pcall(function() ordered:SetAsync('bad', 1, {42}) end))
local pages = ordered:GetSortedAsync(false, 2, 0, 10)
assert(pages:IsA('Pages') and not pages.IsFinished)
assert(not pcall(function() pages.IsFinished = true end))
local first = pages:GetCurrentPage()
assert(#first == 2 and first[1].key == 'b' and first[1].value == 10 and first[2].key == 'a')
first[1].value = 999; assert(pages:GetCurrentPage()[1].value == 10)
pages:AdvanceToNextPageAsync()
assert(pages.IsFinished and #pages:GetCurrentPage() == 1 and pages:GetCurrentPage()[1].key == 'c')
assert(not pcall(function() pages:AdvanceToNextPageAsync() end))
local asc = ordered:GetSortedAsync(true, 10)
assert(asc.IsFinished and asc:GetCurrentPage()[1].key == 'd')
assert(not pcall(function() ordered:GetSortedAsync(true, 101) end))
assert(not pcall(function() Instance.new('DataStore') end))
]])
    assert(server.status == 'finished', server.error)
end
local defaultPlayer = new().run([[
local players = game:GetService('Players')
local player = players.LocalPlayer
assert(player.UserId == 1000000000000 and player.Name == 'Player')
assert(players:GetPlayerByUserId(player.UserId) == player and players:GetPlayerByUserId(0) == nil)
]])
assert(defaultPlayer.status == 'finished', defaultPlayer.error)
local configuredPlayer = new({localPlayerUserId=12345, localPlayerName='TestPlayer'}).run([[
local players = game:GetService('Players')
assert(players.LocalPlayer.Name == 'TestPlayer' and players.LocalPlayer.UserId == 12345)
assert(players:GetPlayerByUserId(12345) == players.LocalPlayer)
assert(players:GetPlayerByUserId(0) == nil)
]])
assert(configuredPlayer.status == 'finished', configuredPlayer.error)
assert(not pcall(function() new({localPlayerUserId=0}) end))
assert(not pcall(function() new({localPlayerUserId=0/0}) end))
assert(not pcall(function() new({localPlayerName=''}) end))
local portableLog = new().run([[
local log = game:GetService('LogService')
local seen = 0
log.MessageOut:Connect(function() seen += 1 end)
print('portable', 7)
warn('careful')
log:Info('value {n}', {n=12})
local history = log:GetLogHistory()
assert(#history == 3 and history[1].message == 'portable\t7' and history[3].message == 'value 12')
assert(seen == 3 and type(history[3].timestamp) == 'number')
history[3].context.n = 99
assert(log:GetLogHistory()[3].context.n == 12)
local ok, err = pcall(function() log:Error('bad {n}', {n=1}) end)
assert(not ok and tostring(err) == 'bad 1' and err.template == 'bad {n}')
log:ClearOutput()
assert(#log:GetLogHistory() == 0)
]])
assert(portableLog.status == 'finished', portableLog.error)
local boundedLog = new().run([[
local log = game:GetService('LogService')
for i = 1, 515 do print(i) end
local entries = log:GetLogHistory()
assert(#entries == 512 and entries[1].message == '4' and entries[512].message == '515')
]])
assert(boundedLog.status == 'finished', boundedLog.error)
-- Portable dependency injection exercises curve storage on the same Luau VM
-- without pretending the standalone CLI provides Lune's CFrame or Enum.
local fakeMode = {}
fakeMode.Linear = {EnumType=fakeMode}
fakeMode.Constant = {EnumType=fakeMode}
fakeMode.Cubic = {EnumType=fakeMode}
local fakeEnum = {KeyInterpolationMode=fakeMode}
local function frame(angle)
    local value = {angle=angle}
    value.Rotation = value
    value.Lerp = function(self, other, alpha) return frame(self.angle + (other.angle - self.angle) * alpha) end
    value.GetComponents = function() return 0,0,0,1,0,0,0,1,0,0,0,1 end
    return value
end
local fakeTypesForCurve = function(value)
    if type(value) == 'table' and value.EnumType == fakeMode then return 'EnumItem' end
    if type(value) == 'table' and value.Rotation == value then return 'CFrame' end
    return typeof(value)
end
local curveCore = Logger.new({load=loader, roblox={Enum=fakeEnum, CFrame={new=function() return frame(0) end}},
    typeof=fakeTypesForCurve}).run([[
local c = Instance.new('RotationCurve')
local a = RotationCurveKey.new(0, CFrame.new(), Enum.KeyInterpolationMode.Linear)
local b = RotationCurveKey.new(1, CFrame.new(), Enum.KeyInterpolationMode.Linear)
c:InsertKey(a); c:InsertKey(b)
assert(#c:GetKeys() == 2 and c:GetValueAtTime(0.5).angle == 0)
assert(c:RemoveKeyAtIndex(1) == 1 and #c:GetKeys() == 1)
]])
assert(curveCore.status == 'finished', curveCore.error)
local entropyCalls = 0
local guidCore = Logger.new({load=loader, roblox={UniqueId={new=function()
    entropyCalls += 1
    return string.format('%016x%016x', entropyCalls, 0)
end}}, typeof=typeof}).run([[
local h = game:GetService('HttpService')
local a, b = h:GenerateGUID(false), h:GenerateGUID(false)
assert(a ~= b and string.sub(a, 15, 15) == '4' and string.sub(a, 20, 20) == '8')
assert(string.sub(h:GenerateGUID(), 1, 1) == '{')
]])
assert(guidCore.status == 'finished', guidCore.error)
assert(not new().run([[game:GetService('HttpService'):GenerateGUID()]]).status:match('finished'))
local r2 = new().run([[local f = assert(loadstring("print('inside')")); f()]])
assert(r2.status == 'finished' and #r2.chunks == 1)
assert(table.find(r2.events, 'print("inside")'))
do
    local guarded = Logger.new({roblox={}, typeof=typeof, load=function(source, env)
        if source == 'limit-fixture' then error('/private/host: exceeded limit 200') end
        if source == 'other-fixture' then error('/private/host: unknown error') end
        return loader(source, env)
    end}).run([[
        local f, err = loadstring('limit-fixture')
        assert(f == nil and err:find('200') and not err:find('private'))
        local g, other = loadstring('other-fixture')
        assert(g == nil and other == 'invalid source')
        assert(loadstring('return 42')() == 42)
    ]])
    assert(guarded.status == 'finished', guarded.error)
end
local r3 = new({maxEvents=2}).run([[print(1); print(2); print(3)]])
assert(r3.status == 'event_limit')
local caughtLimit = new({maxEvents=1}).run([[pcall(function() print(1); print(2) end)]])
assert(caughtLimit.status == 'event_limit')
local r4 = new().run([[assert(require == nil and io == nil and process == nil and setfenv == nil); assert(getfenv().require == nil and debug.getinfo().func == nil); print('restricted')]])
assert(r4.status == 'finished' and table.find(r4.events, 'print("restricted")'))
local r5 = new().run([[local a = Instance.new('Folder'); local b = Instance.new('Folder', a); assert(not pcall(function() a.Parent = b end)); print('no cycle')]])
assert(r5.status == 'finished')
local globalEnv = new().run([[sharedValue = 13; assert(getfenv().sharedValue == 13); assert(loadstring('assert(sharedValue == 13); sharedValue = 14'))(); assert(_G.sharedValue == 14)]])
assert(globalEnv.status == 'finished', globalEnv.error)
local first, second = new(), new()
assert(first.run([[print('first')]]).events[1] == 'print("first")')
assert(second.run([[print('second')]]).events[1] == 'print("second")')
local database = {classes = {
    Instance = {DefaultProperties={Archivable=true}},
    CustomBase = {Superclass='Instance', DefaultProperties={Power=12, Enabled=true}},
    CustomPart = {Superclass='CustomBase', DefaultProperties={Power=18}},
    Abstract = {Superclass='Instance', DefaultProperties={}, Tags={'NotCreatable'}},
}}
function database:GetClass(name) return self.classes[name] end
local withReflection = Logger.new({load=loader, roblox={}, typeof=typeof, reflection=database}).run([[
local thing = Instance.new('CustomPart')
assert(thing:IsA('CustomBase') and thing:IsA('Instance'))
assert(thing.Power == 18 and thing.Enabled == true)
assert(not pcall(function() thing.Power = 'bad' end))
assert(not pcall(function() Instance.new('Abstract') end))
assert(not pcall(function() Instance.new('DefinitelyNotAClass') end))
print('reflection passed')
]])
assert(withReflection.status == 'finished', withReflection.error)
local fakeFrame = {GetComponents=function() return 1,2,3,1,0,0,0,1,0,0,0,1 end}
local fakeItem = setmetatable({}, {__tostring=function() return 'Enum.PartType.Block' end})
local fakeTypes = Logger.new({load=loader, roblox={CFrame={identity=fakeFrame}, Enum={PartType={Block=fakeItem}}},
    typeof=function(v)
        if v == fakeFrame then return 'CFrame' end
        if v == fakeItem then return 'EnumItem' end
        return typeof(v)
    end}).run([[print(CFrame.identity, Enum.PartType.Block)]])
assert(fakeTypes.status == 'finished', fakeTypes.error)
assert(fakeTypes.events[1] == 'print(CFrame.new(1, 2, 3, 1, 0, 0, 0, 1, 0, 0, 0, 1), Enum.PartType.Block)')
assert(fakeTypes.unsupported_values == 0)
local vectors = Logger.new({load=loader, roblox={Vector3={new=vector.create}}, typeof=typeof}).run([[
local part = Instance.new('Part')
assert(typeof(part.Size) == 'Vector3')
assert(not pcall(function() part.Size = 'invalid' end))
part.Size = Vector3.new(2, 3, 4)
assert(part.Size == Vector3.new(2, 3, 4))
print(part.Size)
]])
assert(vectors.status == 'finished', vectors.error)
assert(table.find(vectors.events, 'print(Vector3.new(2, 3, 4))'))
local hierarchy = new().run([[
assert(typeof(game) == 'Instance' and type(game) == 'userdata')
assert(game:IsA('ServiceProvider'))
assert(not pcall(function() Instance.new('DataModel') end))
assert(not pcall(function() Instance.new('BasePart') end))
assert(workspace.Parent == game and game.Workspace == workspace)
assert(workspace == game:GetService('Workspace'))
local players = game:GetService('Players')
assert(players.Parent == game and game.Players == players)
assert(game:FindService('Players') == players)
local root = Instance.new('Folder', workspace)
root.Name = 'Root'
local frame = Instance.new('Frame', root)
local label = Instance.new('TextLabel', frame)
label.Name = 'Label'
assert(label:IsA('GuiObject') and label:IsA('GuiBase2d') and label:IsA('Instance'))
assert(not label:IsA('BasePart'))
assert(root:FindFirstChildWhichIsA('GuiObject') == frame)
assert(root:FindFirstChild('Label', true) == label)
assert(root:FindFirstChildOfClass('Frame') == frame)
assert(label:FindFirstAncestor('Root') == root)
assert(label:IsDescendantOf(root) and root:IsAncestorOf(label))
assert(#root:GetDescendants() == 2)
assert(string.find(label:GetFullName(), 'Root.Frame.Label', 1, true))
local value = Instance.new('BoolValue')
assert(value.Value == false)
local seen = nil
value.Changed:Connect(function(v) seen = v end)
value.Value = true
assert(seen == true)
value.Value = false
assert(seen == false)
local attributeCount = 0
root:GetAttributeChangedSignal('key'):Connect(function() attributeCount += 1 end)
root:SetAttribute('key', 4)
root:SetAttribute('key', 4)
assert(attributeCount == 1)
local snapshot = root:GetAttributes()
snapshot.key = 99
assert(root:GetAttribute('key') == 4)
assert(not pcall(rawset, root, 'Name', 'spoof'))
print('hierarchy passed')
]])
assert(hierarchy.status == 'finished', hierarchy.error)

local signals = new().run([[
local parent = Instance.new('Folder')
local child = Instance.new('Part')
local fired, last, removed = 0, nil, 0
local connection = parent.ChildAdded:Connect(function(obj) fired += 1; last = obj end)
assert(typeof(parent.ChildAdded) == 'RBXScriptSignal')
assert(typeof(connection) == 'RBXScriptConnection' and connection.Connected)
parent.ChildRemoved:Once(function() removed += 1 end)
child.Parent = parent
assert(fired == 1 and last == child)
connection:Disconnect()
assert(not connection.Connected)
child.Parent = nil
child.Parent = parent
child.Parent = nil
assert(fired == 1 and removed == 1)
local event = Instance.new('BindableEvent')
local got
local thread = coroutine.create(function() got = event.Event:Wait() end)
assert(coroutine.resume(thread))
event:Fire(42)
assert(got == 42 and coroutine.status(thread) == 'dead')
local errors = 0
event.Event:Connect(function() error('listener error') end)
event.Event:Connect(function() errors += 1 end)
event:Fire(1)
assert(errors == 1)
local destroyed = false
child.Destroying:Connect(function() destroyed = true end)
child.Parent = parent
parent:Destroy()
assert(destroyed and child.Parent == nil)
assert(not pcall(function() child.Parent = workspace end))
print('signals passed')
]])
assert(signals.status == 'finished', signals.error)
assert(signals.callback_errors == 1, signals.callback_errors)
assert(signals.signal_subscriptions > 0)
local isolated = new()
assert(isolated.run([[print('one')]]).status == 'finished')
assert(not pcall(function() isolated.run([[print('two')]]) end))
local unsupported = new().run([[print({a = 1})]])
assert(unsupported.unsupported_values == 1)
local player = new().run([[
local players = game.Players
assert(players == game:GetService('Players'))
assert(players.LocalPlayer == players.LocalPlayer and players.LocalPlayer.Parent == players)
assert(players:GetPlayers()[1] == players.LocalPlayer)
local part = Instance.new('Part')
assert(not pcall(function() part.Transparency = 'bad' end))
assert(part.Transparency == 0)
assert(part.GetService == nil and part.FireServer == nil)
assert(type(game.GetService) == 'function')
part:AddTag('Tagged')
assert(part:HasTag('Tagged') and #part:GetTags() == 1)
part:RemoveTag('Tagged')
assert(not part:HasTag('Tagged'))
print('player and tags passed')
]])
assert(player.status == 'finished', player.error)
local cloneTest = new().run([[
local folder = Instance.new('Folder')
folder.Name = 'Source'
local part = Instance.new('Part', folder)
part.Name = 'PartA'
part:SetAttribute('score', 5)
local ref = Instance.new('ObjectValue', folder)
ref.Name = 'Ref'
ref.Value = part
local skip = Instance.new('Folder', folder)
skip.Archivable = false
local copy = folder:Clone()
assert(copy ~= folder and copy.Parent == nil and copy.Name == 'Source')
local other = copy:FindFirstChild('PartA')
assert(other ~= part and other:GetAttribute('score') == 5)
assert(copy:FindFirstChild('Ref').Value == other)
assert(#copy:GetChildren() == 2)
assert(skip:Clone() == nil)
local run = game:GetService('RunService')
assert(run:IsClient() and not run:IsServer() and not run:IsStudio())
assert(not pcall(function() return game:HttpGet('https://example.invalid/') end))
print('clone passed')
]])
assert(cloneTest.status == 'finished', cloneTest.error)
local cloneLines = 0
for _, event in ipairs(cloneTest.events) do
    if string.find(event, ':Clone()', 1, true) then cloneLines += 1 end
end
assert(cloneLines == 1)
local compiled, compileError = loadstring(table.concat(cloneTest.events, '\n'))
assert(compiled, compileError)
local callbackLimit = new({maxEvents=1}).run([[
local obj = Instance.new('BindableEvent')
obj.Event:Connect(function() print('over limit') end)
pcall(function() obj:Fire() end)
]])
assert(callbackLimit.status == 'event_limit')
local tasks = new().run([[
local order = {}
task.defer(function() table.insert(order, 'defer') end)
task.delay(0.05, function() table.insert(order, 'delay') end)
local cancelled = task.delay(0.02, function() table.insert(order, 'cancelled') end)
task.cancel(cancelled)
task.spawn(function()
    table.insert(order, 'spawn')
    task.wait(0.04)
    table.insert(order, 'resumed')
end)
assert(table.concat(order, ',') == 'spawn')
local duration = task.wait(0.1)
assert(duration == 0.1 and os.clock() >= 0.1)
assert(table.concat(order, ',') == 'spawn,defer,resumed,delay')
local event = Instance.new('BindableEvent')
task.delay(0.1, function() event:Fire(27) end)
assert(event.Event:Wait() == 27)
local resumed = false
local co = coroutine.create(function() task.wait(0.05); resumed = true end)
assert(coroutine.resume(co))
task.wait(0.1)
assert(resumed and coroutine.status(co) == 'dead')
print('scheduler passed')
]])
assert(tasks.status == 'finished', tasks.error)
assert(tasks.pending_tasks == 0)
assert(tasks.scheduled_callbacks == 5)
local improvements = new().run([[
assert(not pcall(Instance.new, 'Terrain'))
local model = Instance.new('Model')
local folder = Instance.new('Folder', model)
local part = Instance.new('Part', folder)
assert(not pcall(function() model.PrimaryPart = folder end))
assert(model.PrimaryPart == nil)
model.PrimaryPart = part
assert(model.PrimaryPart == part)
model.PrimaryPart = nil
assert(part:FindFirstAncestorOfClass('Model') == model)
assert(part:FindFirstAncestorOfClass('PVInstance') == nil)
assert(part:FindFirstAncestorWhichIsA('PVInstance') == model)
local changes = {}
part.AttributeChanged:Connect(function(name) table.insert(changes, name) end)
part:SetAttribute('x', 1)
part:SetAttribute('x', 1)
part:SetAttribute('y', 2)
assert(table.concat(changes, ',') == 'x,y')
local collection = game:GetService('CollectionService')
collection:AddTag(part, 'hello')
assert(part:HasTag('hello') and collection:HasTag(part, 'hello'))
assert(#collection:GetTags(part) == 1)
part:RemoveTag('hello')
assert(not collection:HasTag(part, 'hello'))
local ran = false
local wrapped = coroutine.wrap(function() task.wait(0.05); ran = true end)
wrapped()
task.wait(0.1)
assert(ran)
local failed = coroutine.wrap(function() error('wrap failure') end)
assert(not pcall(failed))
]])
assert(improvements.status == 'finished', improvements.error)
local health = new().run([[
local model = Instance.new('Model')
local human = Instance.new('Humanoid', model)
assert(human.Health == 100 and human.MaxHealth == 100 and human.WalkSpeed == 16)
local values, deaths = {}, 0
human.HealthChanged:Connect(function(v) table.insert(values, v) end)
human.Died:Connect(function() deaths += 1 end)
human:TakeDamage(25)
assert(human.Health == 75 and values[1] == 75)
local shield = Instance.new('ForceField', model)
human:TakeDamage(10)
assert(human.Health == 75 and #values == 1)
human.Health = 50 -- direct assignment is not protected by ForceField
assert(human.Health == 50 and values[2] == 50)
shield:Destroy()
human:TakeDamage(100)
human:TakeDamage(100)
assert(human.Health == 0 and deaths == 1)
human.Health = 500
assert(human.Health == 100 and values[#values] == 100)
assert(not pcall(function() human.Health = 'bad' end))
assert(Instance.new('Folder').TakeDamage == nil)
]])
assert(health.status == 'finished', health.error)
local bindable = new().run([[
local fn = Instance.new('BindableFunction')
assert(not pcall(function() fn.OnInvoke = 12 end))
local result
local thread = task.spawn(function() result = table.pack(fn:Invoke(6, 7)) end)
assert(coroutine.status(thread) == 'suspended')
fn.OnInvoke = function(a, b) task.wait(0.05); return a + b, nil, a * b end
task.wait(0.1)
assert(result.n == 3 and result[1] == 13 and result[2] == nil and result[3] == 42)
fn.OnInvoke = function() error('callback failure') end
assert(not pcall(function() fn:Invoke() end))
assert(Instance.new('Folder').Invoke == nil)
]])
assert(bindable.status == 'finished', bindable.error)
local tree = new().run([[
local root = Instance.new('Folder')
local branch = Instance.new('Folder')
local leaf = Instance.new('Part', branch)
local added, removing = {}, {}
root.DescendantAdded:Connect(function(obj) table.insert(added, obj) end)
root.DescendantRemoving:Connect(function(obj)
    assert(obj:IsDescendantOf(root))
    table.insert(removing, obj)
end)
branch.Parent = root
assert(#added == 2 and added[1] == branch and added[2] == leaf)
branch.Parent = nil
assert(#removing == 2 and removing[1] == branch and removing[2] == leaf)
branch.Parent = root
leaf:Destroy()
assert(removing[3] == leaf)
local observed
local waiting = task.spawn(function() observed = root:WaitForChild('Target', 2) end)
task.delay(0.2, function() local target = Instance.new('Folder'); target.Name = 'Target'; target.Parent = root end)
task.wait(0.3)
assert(observed == root.Target and coroutine.status(waiting) == 'dead')
local began = os.clock()
assert(root:WaitForChild('Missing', 0.2) == nil)
assert(os.clock() - began >= 0.2)
assert(root:WaitForChild('Target', 0) == observed)
assert(root:WaitForChild('Missing', 0) == nil)
assert(not pcall(function() root:WaitForChild('Bad', 'no') end))
local got
local co = task.spawn(function() got = root:WaitForChild('Later') end)
task.defer(function() local v = Instance.new('Folder'); v.Name = 'Later'; v.Parent = root end)
task.wait()
assert(got == root.Later and coroutine.status(co) == 'dead')
]])
assert(tree.status == 'finished', tree.error)
local collection = new().run([[
local service = game:GetService('CollectionService')
local folder = Instance.new('Folder')
local one = Instance.new('Part', folder)
local two = Instance.new('Part', folder)
one:AddTag('marked')
two:AddTag('marked')
local added, removed = {}, {}
local sig = service:GetInstanceAddedSignal('marked')
assert(sig == service:GetInstanceAddedSignal('marked'))
sig:Connect(function(obj) table.insert(added, obj) end)
service:GetInstanceRemovedSignal('marked'):Connect(function(obj) table.insert(removed, obj) end)
assert(#service:GetTagged('marked') == 0 and #service:GetAllTags() == 0)
folder.Parent = workspace
assert(#added == 2 and #service:GetTagged('marked') == 2)
assert(table.find(service:GetAllTags(), 'marked'))
one:RemoveTag('marked')
assert(#removed == 1 and removed[1] == one and #service:GetTagged('marked') == 1)
one:AddTag('marked')
assert(#added == 3)
folder.Parent = nil
assert(#removed == 3 and #service:GetTagged('marked') == 0)
folder.Parent = workspace
assert(#added == 5)
folder:Destroy()
assert(#removed == 5 and #service:GetTagged('marked') == 0)
assert(Instance.new('Folder').GetTagged == nil)
]])
assert(collection.status == 'finished', collection.error)
local values = new().run([[
local i = Instance.new('IntValue')
local changes = {}
i.Changed:Connect(function(v) table.insert(changes, v) end)
i.Value = 2.75
assert(i.Value == 2 and changes[1] == 2)
i.Value = -3.5
assert(i.Value == -3 and changes[2] == -3)
assert(not pcall(function() i.Value = 0/0 end))
local obj = Instance.new('ObjectValue')
local folder = Instance.new('Folder')
obj.Value = folder
assert(obj.Value == folder)
assert(not pcall(function() obj.Value = 'not an instance' end))
assert(obj.Value == folder)
obj.Value = nil
assert(obj.Value == nil)
]])
assert(values.status == 'finished', values.error)
local suspended = new().run([[coroutine.yield()]])
assert(suspended.status == 'suspended')
local pending = new().run([[task.delay(100, function() print('later') end)]])
assert(pending.status == 'finished' and pending.pending_tasks == 1)
local schedulerLimit = new({maxSchedulerSteps=4}).run([[for _=1,20 do task.defer(function() end) end]])
assert(schedulerLimit.status == 'scheduler_limit')
print('experimental logger core tests passed')
