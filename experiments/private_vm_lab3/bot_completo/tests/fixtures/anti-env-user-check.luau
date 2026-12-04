-- anti env check best
local function boot()
    if pcall(debug.traceback, "m", "bad") then
        return "Unable to cast string to int64"
    end
    if pcall(debug.info, nil, "s") then
        return "invalid argument #1 to 'FindFirstChild' (string expected, got nil)"
    end
    if pcall(debug.info, coroutine.create(function() end), -1, "s") then
        return "attempt to index nil with 'HumanoidRootPart'"
    end
    if pcall(setfenv, -1, {}) or pcall(rawset, {}) then
        return "attempt to modify a readonly table"
    end
    local gf, xf
    string.gsub("a", "a", function() gf = debug.info(2, "f") return "b" end)
    xpcall(function() xf = debug.info(2, "f") error("e") end, function() end)
    if gf ~= string.gsub or xf ~= xpcall then
        return "attempt to call a nil value"
    end
    if game ~= nil then
        if type(CFrame.new()) ~= "userdata" or type(Color3.new()) ~= "userdata" or type(Enum.KeyCode.A) ~= "userdata" then
            return "ReplicatedStorage is not a valid member of DataModel"
        end
    end
end
local msg = boot()
if msg then error(msg, 0) end
print("ud")
