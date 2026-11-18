-- Stable end-to-end trace fixture: a function call with observable output.
local a, b, c = 1, 2, 3
local function double(value)
    return value * 2
end
print(double(a + b + c))
