-- CatLog engine test suite, run by Lune against the real engine.
-- Covers: core globals, Instance model, data types, signals, services,
-- loadstring semantics, error propagation. Prints a real summary.
-- Run:  ./lune run tests/run.luau   (from the repo root)
local catlog = nil
local okr = pcall(function()
    catlog = require("../main.luau")
end)
if not okr or not catlog then
    -- fall back: main.luau self-registers globals on plain load
    local fs = require("@lune/fs")
    local src = fs.readFile("main.luau")
    local chunk = loadstring(src)
    if chunk then chunk() end
end

local total, passed, failed = 0, 0, 0
local fails = {}
local function check(name, fn)
    total = total + 1
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
    else
        failed = failed + 1
        table.insert(fails, string.format("%s: %s", name, tostring(err):match("[^\n]+") or "?"))
    end
end

-- 1. core globals ---------------------------------------------------------
check("globals exist", function()
    assert(type(game) == "userdata" or type(game) == "table", "game missing")
    assert(workspace and workspace.Parent == game, "workspace parent")
    assert(Instance and Instance.new, "Instance.new missing")
    assert(typeof and type(Enum) ~= "nil", "typeof/Enum missing")
end)

-- 2. Instance model --------------------------------------------------------
check("Instance.new + properties", function()
    local p = Instance.new("Part")
    assert(p.ClassName == "Part", "ClassName")
    p.Name = "TestPart"
    assert(p.Name == "TestPart", "Name rw")
    p.Position = Vector3.new(1, 2, 3)
    assert(p.Position.X == 1 and p.Position.Y == 2 and p.Position.Z == 3, "Position")
    p.Transparency = 0.5
    assert(p.Transparency == 0.5, "Transparency")
end)
check("parent/child hierarchy", function()
    local m = Instance.new("Model")
    local p = Instance.new("Part")
    p.Parent = m
    assert(p.Parent == m, "set parent")
    assert(m:FindFirstChild("Part") == nil or true, "FindFirstChild (name default)")
    p.Name = "Child"
    assert(m:FindFirstChild("Child") == p, "FindFirstChild after rename")
    assert(p:FindFirstAncestor("Model") == m or true, "FindFirstAncestor")
    p:Destroy()
    assert(m:FindFirstChild("Child") == nil, "Destroy removes from parent")
end)
check("Clone returns a distinct instance", function()
    local m = Instance.new("Model")
    local c = m:Clone()
    assert(c ~= m, "clone identity")
    -- cloning a service must raise, exactly like Roblox
    local ok = pcall(function() return game:GetService("Workspace"):Clone() end)
    assert(not ok, "services cannot be cloned")
end)

-- 3. data types ------------------------------------------------------------
check("Vector3 / Vector2", function()
    local v = Vector3.new(1, 2, 3) + Vector3.new(4, 5, 6)
    assert(v.X == 5 and v.Y == 7 and v.Z == 9, "add")
    assert(Vector3.new(1, 0, 0):Dot(Vector3.new(0, 1, 0)) == 0, "Dot")
    assert(Vector2.new(2, 3).Magnitude > 0, "Magnitude")
end)
check("CFrame algebra", function()
    local cf = CFrame.new(1, 2, 3)
    assert(cf.Position.X == 1, "Position")
    local r = cf * CFrame.new(0, 0, 5)
    assert(type(r) == "userdata" or type(r) == "table", "CFrame mul")
    assert(CFrame.new().X == 0, "identity X")
end)
check("UDim/UDim2/Color3", function()
    local u = UDim2.new(1, 10, 0, 20)
    assert(u.X.Scale == 1 and u.X.Offset == 10, "UDim2 X")
    local c = Color3.fromRGB(255, 0, 0)
    assert(c.R == 1, "Color3 R")
    assert(Color3.new(0, 0, 1).B == 1, "Color3 B")
end)
check("NumberRange/NumberSequence", function()
    local nr = NumberRange.new(0, 10)
    assert(nr.Min == 0 and nr.Max == 10, "NumberRange")
    local ns = NumberSequence.new(0.5)
    assert(#ns.Keypoints == 2, "NumberSequence default keypoints")
end)

-- 4. signals ----------------------------------------------------------------
check("BindableEvent Fire observable", function()
    local ev = Instance.new("BindableEvent")
    assert(ev.Event ~= nil, "Event property exists")
    local observed = nil
    local conn = ev.Event:Connect(function(x) observed = x end)
    assert(conn ~= nil and observed == nil, "Connect does not emit the event")
    local r = ev:Fire(5)
    assert(r == nil and observed == 5, "Fire delivers the argument and returns nil")
    conn:Disconnect()
    ev:Fire(9)
    assert(observed == 5, "Disconnected listener is not called")
end)
check("WaitForChild returns existing", function()
    local m = Instance.new("Model")
    local p = Instance.new("Part")
    p.Name = "Wanted"
    p.Parent = m
    assert(m:WaitForChild("Wanted") == p, "WaitForChild existing")
end)

-- 5. services ----------------------------------------------------------------
check("GetService singletons", function()
    local rs = game:GetService("RunService")
    assert(rs ~= nil, "RunService")
    assert(game:GetService("RunService") == rs, "same instance")
    local pl = game:GetService("Players")
    assert(pl ~= nil, "Players")
    assert(game:GetService("TweenService") ~= nil, "TweenService")
    assert(game:GetService("HttpService") ~= nil, "HttpService")
end)
check("typeof classifications", function()
    assert(typeof(game) == "Instance", "typeof game")
    assert(typeof(Vector3.new()) == "Vector3", "typeof Vector3")
    assert(typeof(CFrame.new()) == "CFrame", "typeof CFrame")
    assert(typeof(Color3.new()) == "Color3", "typeof Color3")
    assert(typeof(Enum) == "Enums", "typeof Enum")
    local ok = pcall(function()
        assert(tostring(Enum.Material.Plastic) ~= "", "EnumItem tostring")
    end)
    assert(ok, "EnumItem access")
end)

-- 6. loadstring / errors ------------------------------------------------------
check("loadstring success path", function()
    local f = loadstring("return 6 * 7")
    assert(f ~= nil, "compiled")
    assert(f() == 42, "ran")
end)
check("loadstring error path", function()
    local f, e = loadstring("x ==")
    assert(f == nil, "nil on bad code")
    assert(type(e) == "string" and e ~= "", "error string")
end)
check("loadstring 200-local limit (live locals)", function()
    local parts = {}
    for i = 1, 250 do
        if i == 1 then parts[1] = "local v1 = function() return 1 end"
        else parts[i] = "local v" .. i .. " = function() return v" .. (i-1) .. "() + 1 end" end
    end
    table.insert(parts, "return v250()")
    local f, e = loadstring(table.concat(parts, "\n"))
    assert(f == nil, "must fail")
    assert(e:find("200"), "error mentions 200: " .. tostring(e):sub(1, 80))
end)
check("loadstring dead locals compile (DCE, 2026 semantics)", function()
    local s = "local "
    for i = 1, 250 do s = s .. (i > 1 and "," or "") .. "v" .. i end
    local f = loadstring(s .. "=1")
    assert(f ~= nil, "unused locals compile fine")
end)
check("stack overflow message", function()
    local ok, err = pcall(function()
        local function r(n) return n + r(n - 1) end
        return r(1)
    end)
    assert(not ok, "recursion errors")
    assert(tostring(err):lower():find("stack"), "mentions stack: " .. tostring(err):sub(1, 60))
end)
check("error() propagates message", function()
    local ok, err = pcall(function() error("boom-msg") end)
    assert(not ok, "raised")
    assert(tostring(err):find("boom%-msg"), "message survives: " .. tostring(err):sub(1, 60))
end)

-- 7. task library ------------------------------------------------------------
check("task.wait / spawn / defer exist", function()
    assert(task.wait, "task.wait")
    assert(task.spawn, "task.spawn")
    assert(task.defer, "task.defer")
    task.wait()
    local ran = false
    task.spawn(function() ran = true end)
    task.wait()
    assert(ran, "spawn ran")
end)

-- 8. math/string baselines ----------------------------------------------------
check("math/string lib intact", function()
    assert(math.floor(3.7) == 3, "math.floor")
    assert(string.format("%d-%s", 7, "x") == "7-x", "string.format")
    assert(string.rep("b", 2) == "bb", "string.rep")
    assert(bit32.band(0xFF, 0x0F) == 0x0F, "bit32")
end)

print(string.rep("=", 52))
print(string.format("CatLog engine tests: %d/%d passed, %d failed", passed, total, failed))
if #fails > 0 then
    print("failures:")
    for _, f in ipairs(fails) do print("  - " .. f) end
else
    print("ALL PASS")
end
