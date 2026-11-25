-- Unicode 15.1 extended grapheme clusters, derived from the UCD tables.
-- This is a compatibility implementation; Roblox's exact Unicode version and
-- boundary/error semantics have not been independently measured in Studio.
-- Lune 0.8 resolves init.luau relative to this directory; 0.10 resolves
-- the directory module as its parent. Support both resolution conventions.
local ok, data = pcall(function() return require("./data") end)
if not ok then
    data = require("./graphemes/data")
end
local native_utf8 = utf8
local native_byte = string.byte
local native_type = type
local native_error = error
local native_floor = math.floor

local function find_range(ranges, cp)
    local left, right = 1, #ranges
    while left <= right do
        local middle = native_floor((left + right) / 2)
        local r = ranges[middle]
        if cp < r[1] then
            right = middle - 1
        elseif cp > r[2] then
            left = middle + 1
        else
            return r[3]
        end
    end
    return nil
end

local function properties(cp, start_byte, end_byte)
    return {
        start = start_byte, finish = end_byte,
        gcb = find_range(data.grapheme, cp) or "Other",
        incb = find_range(data.incb, cp) or "None",
        ep = find_range(data.emoji, cp) ~= nil,
    }
end

local function is_control(g)
    return g == "Control" or g == "CR" or g == "LF"
end

-- Keep the state for the current cluster bounded even if an input contains
-- millions of combining marks; never retain the complete cluster in memory.
local function extend_state(state, item)
    if item.incb == "Consonant" then
        state.indic = "Consonant"
    elseif item.incb == "Linker" then
        if state.indic ~= "None" then state.indic = "Linker" end
    elseif item.incb ~= "Extend" then
        state.indic = "None"
    end
    state.zwj_after_ep = item.gcb == "ZWJ" and state.emoji_chain
    if item.ep then
        state.emoji_chain = true
    elseif item.gcb ~= "Extend" then
        state.emoji_chain = false
    end
    if item.gcb == "Regional_Indicator" then
        state.regional = state.regional + 1
    else
        state.regional = 0
    end
    state.previous = item.gcb
end

local function breaks(state, current)
    local a, b = state.previous, current.gcb
    if a == "CR" and b == "LF" then return false end
    if is_control(a) or is_control(b) then return true end
    if a == "L" and (b == "L" or b == "V" or b == "LV" or b == "LVT") then return false end
    if (a == "LV" or a == "V") and (b == "V" or b == "T") then return false end
    if (a == "LVT" or a == "T") and b == "T" then return false end
    if b == "Extend" or b == "ZWJ" or b == "SpacingMark" then return false end
    if a == "Prepend" then return false end
    if current.incb == "Consonant" and state.indic == "Linker" then return false end
    if current.ep and a == "ZWJ" and state.zwj_after_ep then return false end
    if a == "Regional_Indicator" and b == "Regional_Indicator" and state.regional % 2 == 1 then
        return false
    end
    return true
end

local function position(n, len, default)
    if n == nil then return default end
    if native_type(n) ~= "number" or n ~= native_floor(n) then
        native_error("byte position must be an integer", 3)
    end
    if n < 0 then return len + n + 1 end
    return n
end

return function(s, first, last)
    if native_type(s) ~= "string" then native_error("string expected", 2) end
    local length = #s
    first = position(first, length, 1)
    last = position(last, length, length)
    if first < 1 or first > length + 1 or last < 0 or last > length then
        native_error("byte position out of range", 2)
    end
    local cursor = first
    local pending = nil
    local function decode()
        if cursor > last then return nil end
        local start = cursor
        -- The runtime's native decoder validates the UTF-8 sequence.
        local cp = native_utf8.codepoint(s, start)
        local lead = native_byte(s, start)
        local width = lead < 0x80 and 1 or (lead < 0xE0 and 2 or (lead < 0xF0 and 3 or 4))
        local finish = start + width - 1
        if finish > last then native_error("invalid UTF-8 byte range", 2) end
        cursor = finish + 1
        return properties(cp, start, finish)
    end
    return function()
        local head = pending or decode()
        pending = nil
        if not head then return nil end
        local state = { previous = "", indic = "None", emoji_chain = false,
                        zwj_after_ep = false, regional = 0 }
        extend_state(state, head)
        local finish = head.finish
        while true do
            local next_item = decode()
            if not next_item then break end
            if breaks(state, next_item) then
                pending = next_item
                break
            end
            extend_state(state, next_item)
            finish = next_item.finish
        end
        return head.start, finish
    end, s, first - 1
end
