-- Reconstrucción del programa del ejemplo HoneyLUA; nombres locales reconstruidos.
local config = {
    name = "HoneyLUA Sample",
    version = "1.0.0",
    retries = 3,
    greeting = "Hello from a protected script",
}

local function fib(n)
    if n < 2 then
        return n
    end
    return fib(n - 1) + fib(n - 2)
end

local function makeCounter(start)
    local value = start or 0
    return function()
        value = value + 1
        return value
    end
end

print(config.greeting)
print("name:", config.name, "version:", config.version)

local counter = makeCounter(40)
print("counter:", counter(), counter(), counter())

local total = 0
for i = 1, 100, 1 do
    total = total + i
end
print("sum 1..100 =", total)
print("fib(12) =", fib(12))

local words = {"alpha", "bravo", "charlie", "delta"}
for index, word in ipairs(words) do
    print(index, string.upper(word), #word)
end

local message = string.format("%s loaded successfully (retries=%d)", config.name, config.retries)
print(message)
