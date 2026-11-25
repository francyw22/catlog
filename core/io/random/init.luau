-- PCG XSH-RR with independent state. Multiplication uses 16-bit limbs so the
-- intermediate arithmetic remains exact on Luau doubles. Compatible with the
-- Luau math.random PCG seeding/mapping for 32-bit intervals; not certified as
-- identical to every Roblox Random implementation or every 64-bit interval.
local b = bit32
local BASE = 4294967296
local MULT_LO = 0x4c957f2d
local MULT_HI = 0x5851f42d
local INCREMENT = 105
local states = setmetatable({}, { __mode = "k" })
local methods = {}
local mt = { __typeof = "Random", __index = methods }

local function mul32(a, c)
    local a0, a1 = a % 65536, math.floor(a / 65536)
    local c0, c1 = c % 65536, math.floor(c / 65536)
    local p0 = a0 * c0
    local middle = a1 * c0 + a0 * c1 + math.floor(p0 / 65536)
    local lo = (p0 % 65536) + (middle % 65536) * 65536
    local hi = (a1 * c1 + math.floor(middle / 65536)) % BASE
    return lo, hi
end
local function step(state)
    local hi, lo = state.hi, state.lo
    local prodLo, carry = mul32(lo, MULT_LO)
    local a = mul32(hi, MULT_LO)
    local c = mul32(lo, MULT_HI)
    local newLo = prodLo + INCREMENT
    state.lo = newLo % BASE
    state.hi = (carry + a + c + math.floor(newLo / BASE)) % BASE
    -- ((old >> 18) xor old) >> 27, retaining its low 32 bits.
    local shiftedLo = b.bor(b.rshift(lo, 18), b.lshift(hi, 14))
    local shiftedHi = b.rshift(hi, 18)
    local xorLo, xorHi = b.bxor(shiftedLo, lo), b.bxor(shiftedHi, hi)
    local x = b.bor(b.rshift(xorLo, 27), b.lshift(xorHi, 5))
    return b.rrotate(x, b.rshift(hi, 27))
end
local function get(self)
    local state = states[self]
    assert(state, "Random expected")
    return state
end
local function make(state)
    local obj = setmetatable({}, mt)
    states[obj] = state
    return obj
end
local module = {}
function module.new(seed)
    if seed == nil then seed = math.random(0, 2147483647) end
    assert(type(seed) == "number" and seed == seed and math.abs(seed) <= 9007199254740991,
        "seed must be a finite integer within the safe-number range")
    seed = math.floor(seed)
    local state = { hi = 0, lo = 0 }
    step(state)
    local low = state.lo + (seed % BASE)
    state.lo = low % BASE
    state.hi = (state.hi + math.floor(seed / BASE) + math.floor(low / BASE)) % BASE
    step(state)
    return make(state)
end
function methods:NextInteger(min, max)
    assert(type(min) == "number" and type(max) == "number" and min == min and max == max,
        "NextInteger expects two finite numbers")
    min, max = math.floor(min), math.floor(max)
    assert(math.abs(min) <= 9007199254740991 and math.abs(max) <= 9007199254740991 and min <= max,
        "invalid integer interval")
    local range = max - min + 1
    assert(range <= 9007199254740992, "integer interval exceeds 53-bit precision")
    local state = get(self)
    if range <= BASE then
        local draw = step(state)
        -- range == 2^32 cannot be represented as a 32-bit multiplier.
        if range == BASE then return min + draw end
        local _, high = mul32(draw, range)
        return min + high
    end
    local limit = 9007199254740992
    local cutoff = limit - (limit % range)
    local sample
    repeat
        sample = (step(state) % 2097152) * BASE + step(state)
    until sample < cutoff
    return min + (sample % range)
end
function methods:NextNumber(min, max)
    if min == nil and max == nil then min, max = 0, 1 end
    assert(type(min) == "number" and type(max) == "number" and min == min and max == max
        and math.abs(min) < math.huge and math.abs(max) < math.huge and min <= max,
        "invalid number interval")
    local state = get(self)
    local low, high = step(state), step(state)
    local value = high / BASE + low / (BASE * BASE)
    return min + value * (max - min)
end
function methods:Clone()
    local s = get(self)
    return make({ hi = s.hi, lo = s.lo })
end
function methods:Shuffle(array)
    assert(type(array) == "table", "table expected")
    local length = rawlen(array)
    for i = 1, length do assert(rawget(array, i) ~= nil, "array contains a hole") end
    for i = length, 2, -1 do
        local j = self:NextInteger(1, i)
        local a, c = rawget(array, i), rawget(array, j)
        rawset(array, i, c); rawset(array, j, a)
    end
end
function module.bindVector3(vector3)
    methods.NextUnitVector = function(self)
        local z = self:NextNumber(-1, 1)
        local theta = self:NextNumber(0, 2 * math.pi)
        local radius = math.sqrt(math.max(0, 1 - z * z))
        return vector3.new(radius * math.cos(theta), radius * math.sin(theta), z)
    end
    return module
end
return module
