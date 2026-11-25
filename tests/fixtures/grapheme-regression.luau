local function spans(input, ...)
    local all = {}
    for a, b in utf8.graphemes(input, ...) do
        all[#all + 1] = { a, b }
    end
    return all
end
local function check(input, expected, ...)
    local actual = spans(input, ...)
    assert(#actual == #expected)
    for i, pair in ipairs(expected) do
        assert(actual[i][1] == pair[1] and actual[i][2] == pair[2])
    end
end
local family = "\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467}\u{200D}\u{1F466}"
check(family, {{1,25}})
check("a\u{0301}b", {{1,3}, {4,4}})
check("\u{1F1EA}\u{1F1F8}\u{1F1FA}\u{1F1F8}", {{1,8}, {9,16}})
check("\u{1F44D}\u{1F3FD}", {{1,8}})
check("a\r\nb", {{1,1},{2,3},{4,4}})
check("\u{1100}\u{1161}\u{11A8}", {{1,9}})
check("\u{0915}\u{094D}\u{0937}", {{1,9}})
check("", {})
check("abc", {{2,2}, {3,3}}, 2, 3)
check("abc", {{2,2}, {3,3}}, -2, -1)
assert(select("#", gcinfo()) == 1)
assert(select("#", collectgarbage("count")) == 1)
local co = coroutine.create(function() return 10, nil, nil end)
local results = table.pack(coroutine.resume(co))
assert(results.n == 4 and results[1] == true and results[2] == 10
    and results[3] == nil and results[4] == nil)
print("graphemes and compound checks passed")
