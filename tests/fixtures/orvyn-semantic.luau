
local checks = 0
local function check(value, message)
    assert(value, message)
    checks += 1
end
local function cell(value) return {value = value} end
local fetched, compiled, invoked = {}, {}, 0
local mock_game = {}
function mock_game:HttpGet(url)
    fetched[#fetched + 1] = url
    return "MOCK_SOURCE:" .. url
end
local replacement
local original = function(...) return "original", ... end
local prior_env = env
env = setmetatable({
    game = mock_game,
    loadstring = function(source)
        compiled[#compiled + 1] = source
        return function() invoked += 1 end
    end,
    hookfunction = function(target, callback)
        check(target == original, "hook target")
        replacement = callback
        return original
    end,
    _G = {require = function(id) return id, nil, "tail" end},
}, {__index = prior_env})
local object, parent = {}, {}
functions[1]({cell(object), cell(parent)})
check(object.Parent == parent, "captured parent")
object.Text = "before"
functions[4]({cell(object)})
check(object.Text == "", "clear text")
for _, fid in {3, 7, 10, 12} do functions[fid]({}) end
check(#fetched == 4 and #compiled == 4 and invoked == 4, "mocked loader chain")
check(string.find(fetched[1], "Ligma", 1, true) ~= nil, "recovered URL")
for i, source in compiled do check(source == "MOCK_SOURCE:" .. fetched[i], "loader argument") end
local a, b, c = functions[5]({}, 123)
check(a == 123 and b == nil and c == "tail", "tail return preserves nils")
local destroyed = false
object.Destroy = function(self) destroyed = self == object end
functions[15]({cell(object)})
check(destroyed, "method receiver")
local target = {}
functions[17]({}, target, "field", 19)
check(target.field == 19, "packed parallel register assignment")
check(functions[32]({}, "identity", false) == "identity", "fixed parameters")
check(functions[38]({cell("captured")}) == "captured", "captured return")
local result = table.pack(functions[13]({cell(function(...) return ... end), cell("first")}, "second", nil, "fourth"))
check(result.n == 4 and result[1] == "first" and result[2] == "second" and result[3] == nil and result[4] == "fourth", "open varargs")
functions[2]({}, original, function(old, ...) return old(...) end)
local r1, r2 = replacement("callback")
check(r1 == "original" and r2 == "callback", "closure cell written after capture")
check(functions[33]({cell({"x"})}, 12) == string.rep("x", 12), "numeric loop")
local random_name = functions[41]({}, 24)
check(#random_name == 24 and string.match(random_name, "^%w+$") ~= nil, "alphanumeric generator")
local hidden, kept, owner = {}, {}, {}
env.getnamecallmethod = function() return "GetChildren" end
local forwarded = function(self, arg) check(self == owner and arg == "arg", "namecall arguments"); return {hidden, kept} end
local filtered = functions[9]({cell(hidden), cell(forwarded), cell(owner)}, owner, "arg")
check(#filtered == 1 and filtered[1] == kept, "filtered iterator")
print("Mock semantic checks passed: " .. checks)
