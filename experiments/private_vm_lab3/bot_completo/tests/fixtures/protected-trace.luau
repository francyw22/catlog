local count = select("#", pcall(function() return 1, nil, 3, nil end))
assert(count == 5)
local ok, a, b, c, d = pcall(function()
    print("pcall literal must remain")
    return 1, nil, 3, nil
end)
assert(ok and a == 1 and b == nil and c == 3 and d == nil)
local ok2, message = xpcall(function() error("bad", 0) end, function(e) return "handled:" .. e end)
assert(not ok2 and message == "handled:bad")
local success, escaped = pcall(function() return Instance.new("Folder") end)
assert(success)
escaped.Name = "retained"
print(escaped.Name)
for i = 1, 230 do
    pcall(function()
        local p = Instance.new("Part")
        p:Destroy()
    end)
end
print("protected trace semantics passed")
