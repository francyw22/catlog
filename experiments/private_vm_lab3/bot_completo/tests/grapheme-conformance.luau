-- Unicode 15.1 GraphemeBreakTest: UAX #29 extended grapheme clusters.
local fs = require("@lune/fs")
local graphemes = require("../core/io/graphemes")
local text = fs.readFile("tests/data/GraphemeBreakTest-15.1.0.txt")
local count, failed = 0, 0
for line in text:gmatch("[^\r\n]+") do
    local spec = line:match("^([^#]*)") or ""
    if spec:match("%S") then
        local parts, boundaries, pos = {}, {}, 1
        for token in spec:gmatch("%S+") do
            if token == "÷" then
                boundaries[#boundaries + 1] = pos
            elseif token ~= "×" then
                local cp = tonumber(token, 16)
                assert(cp, "invalid test data")
                local char = utf8.char(cp)
                parts[#parts + 1] = char
                pos += #char
            end
        end
        local s = table.concat(parts)
        local index, mismatch = 1, false
        for first, last in graphemes(s) do
            if first ~= boundaries[index] or last ~= (boundaries[index + 1] or 0) - 1 then
                mismatch = true
            end
            index += 1
        end
        if index ~= #boundaries then mismatch = true end
        count += 1
        if mismatch then
            failed += 1
            if failed <= 12 then print("FAIL", count, spec) end
        end
    end
end
print("Unicode 15.1 GraphemeBreakTest:", count, "cases;", failed, "failed")
assert(count > 1000 and failed == 0, "grapheme conformance failures")
-- Very long clusters should not require storing a table for every codepoint.
local long = "a" .. string.rep(utf8.char(0x0301), 50000)
local groups = 0
for first, last in graphemes(long) do
    groups += 1
    assert(first == 1 and last == #long)
end
assert(groups == 1)
print("Long combining cluster passed")
