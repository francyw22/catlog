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
local r2 = new().run([[local f = assert(loadstring("print('inside')")); f()]])
assert(r2.status == 'finished' and #r2.chunks == 1)
assert(table.find(r2.events, 'print("inside")'))
local r3 = new({maxEvents=2}).run([[print(1); print(2); print(3)]])
assert(r3.status == 'event_limit')
local r4 = new().run([[assert(require == nil and io == nil and process == nil and setfenv == nil); assert(getfenv().require == nil and debug.getinfo().func == nil); print('restricted')]])
assert(r4.status == 'finished' and table.find(r4.events, 'print("restricted")'))
local r5 = new().run([[local a = Instance.new('Folder'); local b = Instance.new('Folder', a); assert(not pcall(function() a.Parent = b end)); print('no cycle')]])
assert(r5.status == 'finished')
local first, second = new(), new()
assert(first.run([[print('first')]]).events[1] == 'print("first")')
assert(second.run([[print('second')]]).events[1] == 'print("second")')
print('experimental logger core tests passed')
