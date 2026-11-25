-- Partial Roblox DateTime compatibility using Lune's datetime implementation.
-- The API shape is informed by the DateTime documentation shipped with Studio.
-- It is not a native Roblox userdata; formatting supports documented common tokens.
local datetime = require("@lune/datetime")
local date = {}
local methods = {}
local mt = { __typeof = "DateTime" }
local store = setmetatable({}, { __mode = "k" })

local function make(ms)
    assert(type(ms) == "number" and ms == ms and math.abs(ms) < math.huge,
        "timestamp must be a finite number")
    ms = math.floor(ms)
    local whole = math.floor(ms / 1000)
    -- Validate the range using Lune; avoid its negative fractional conversion.
    datetime.fromUnixTimestamp(whole)
    local obj = setmetatable({}, mt)
    store[obj] = ms
    table.freeze(obj)
    return obj
end

local function data(self, localTime)
    local ms = store[self]
    assert(ms ~= nil, "DateTime expected")
    local value = datetime.fromUnixTimestamp(math.floor(ms / 1000))
    local fields = localTime and value:toLocalTime() or value:toUniversalTime()
    return {
        Year = fields.year, Month = fields.month, Day = fields.day,
        Hour = fields.hour, Minute = fields.minute, Second = fields.second,
        Millisecond = ms % 1000,
    }
end

mt.__index = function(self, key)
    if key == "UnixTimestampMillis" then return store[self] end
    if key == "UnixTimestamp" then return math.floor(store[self] / 1000) end
    return methods[key]
end
mt.__newindex = function() error("DateTime values are immutable", 2) end
mt.__eq = function(a, b) return store[a] == store[b] end
mt.__lt = function(a, b) return store[a] < store[b] end
mt.__le = function(a, b) return store[a] <= store[b] end
mt.__tostring = function(self) return tostring(store[self]) end
-- CatLog's typeof reads __typeof through getmetatable, so leave it visible.

function date.now() return make(datetime.now().unixTimestampMillis) end
function date.fromUnixTimestamp(seconds) return make(seconds * 1000) end
function date.fromUnixTimestampMillis(ms) return make(ms) end
function date.fromIsoDate(text)
    local ok, parsed = pcall(datetime.fromIsoDate, text)
    if not ok then return nil end
    return make(parsed.unixTimestampMillis)
end
local function make_components(localTime, year, month, day, hour, minute, second, ms)
    local fields = { year = year, month = month or 1, day = day or 1,
        hour = hour or 0, minute = minute or 0, second = second or 0, millisecond = ms or 0 }
    local parsed = localTime and datetime.fromLocalTime(fields) or datetime.fromUniversalTime(fields)
    return make(parsed.unixTimestampMillis)
end
function date.fromUniversalTime(...) return make_components(false, ...) end
function date.fromLocalTime(...) return make_components(true, ...) end
function methods:ToUniversalTime() return data(self, false) end
function methods:ToLocalTime() return data(self, true) end
function methods:ToIsoDate()
    local t = data(self, false)
    local prefix = string.format("%04d-%02d-%02dT%02d:%02d:%02d",
        t.Year, t.Month, t.Day, t.Hour, t.Minute, t.Second)
    if t.Millisecond == 0 then return prefix .. "Z" end
    return prefix .. string.format(".%03dZ", t.Millisecond)
end
-- Numeric tokens follow Roblox's Moment-style format. Localized month/weekday
-- names are delegated to Lune/chrono, not hard-coded. Long locale-specific
-- patterns (L/LL/LLL/LLLL) are intentionally rejected for now.
local function format_datetime(self, format, locale, localTime)
    assert(type(format) == "string" and type(locale) == "string", "format and locale strings expected")
    local fields = data(self, localTime)
    local native = datetime.fromUnixTimestamp(math.floor(store[self] / 1000))
    local function loc(fmt)
        if localTime then return native:formatLocalTime(fmt, locale) end
        return native:formatUniversalTime(fmt, locale)
    end
    local function two(n) return string.format("%02d", n) end
    local h12 = fields.Hour % 12; if h12 == 0 then h12 = 12 end
    local ms = string.format("%03d", fields.Millisecond)
    local tokens = {
        YYYY = string.format("%04d", fields.Year), YY = two(fields.Year % 100),
        MMMM = function() return loc("%B") end, MMM = function() return loc("%b") end,
        MM = two(fields.Month), M = tostring(fields.Month),
        DDDD = function() return loc("%j") end,
        DDD = function() return tostring(tonumber(loc("%j"))) end,
        DD = two(fields.Day), D = tostring(fields.Day),
        HH = two(fields.Hour), H = tostring(fields.Hour), hh = two(h12), h = tostring(h12),
        mm = two(fields.Minute), m = tostring(fields.Minute), ss = two(fields.Second), s = tostring(fields.Second),
        SSS = ms, SS = ms:sub(1, 2), S = ms:sub(1, 1),
        dddd = function() return loc("%A") end, ddd = function() return loc("%a") end,
        dd = function()
            local name = loc("%a")
            return name:sub(1, (utf8.offset(name, 3) or (#name + 1)) - 1)
        end,
        d = function() return loc("%w") end,
        A = fields.Hour < 12 and "AM" or "PM", a = fields.Hour < 12 and "am" or "pm",
    }
    local result, i = {}, 1
    while i <= #format do
        local c = format:sub(i, i)
        if c == "[" then
            local close = format:find("]", i + 1, true)
            if not close then error("unterminated format literal", 2) end
            table.insert(result, format:sub(i + 1, close - 1)); i = close + 1
        elseif c:match("[%a]") then
            local chosen
            for n = 4, 1, -1 do
                local candidate = format:sub(i, i + n - 1)
                if tokens[candidate] ~= nil then chosen = candidate; break end
            end
            if not chosen then error("unsupported DateTime format token at " .. c, 2) end
            local value = tokens[chosen]
            table.insert(result, type(value) == "function" and value() or value)
            i = i + #chosen
        else
            table.insert(result, c); i = i + 1
        end
    end
    return table.concat(result)
end
function methods:FormatUniversalTime(format, locale)
    return format_datetime(self, format, locale, false)
end
function methods:FormatLocalTime(format, locale)
    return format_datetime(self, format, locale, true)
end
table.freeze(mt)
return date
