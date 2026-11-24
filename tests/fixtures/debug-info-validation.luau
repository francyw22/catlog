local ok, err = pcall(debug.info, "n")
if ok or err ~= "invalid argument #1 to 'info' (function or level expected)" then
    for _ = 1, math.huge do task.wait() end
end
local f = function() end
local s, e = pcall(debug.info, f, "zz")
assert(not s and e == "invalid argument #2 to 'info' (invalid option)")
local s2, e2 = pcall(debug.info, f, "nn")
assert(not s2 and e2 == "invalid argument #2 to 'info' (duplicate option)")
local s3, e3 = pcall(debug.info, f)
assert(not s3 and e3 == "missing argument #2 to 'info' (string expected)")
assert(type(debug.info(f, "s")) == "string")
print("ud")
