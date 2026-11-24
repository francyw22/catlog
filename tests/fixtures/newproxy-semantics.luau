local proxy = newproxy(true)
local mt = getmetatable(proxy)
assert(type(proxy) == "userdata" and type(mt) == "table")
mt.__index = { answer = 42 }
mt.__len = function() return 7 end
mt.__call = function(_, n) return n + 1 end
assert(proxy.answer == 42 and #proxy == 7 and proxy(5) == 6)
assert(getmetatable(newproxy(false)) == nil)
print("newproxy semantics passed")
