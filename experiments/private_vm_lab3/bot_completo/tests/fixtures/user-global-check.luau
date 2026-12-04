local names = {
    "getscriptbytecode", "getsenv", "getgenv", "getrenv",
    "getfenv", "getscriptclosure", "getcallingscript"
}
for _, name in ipairs(names) do
    if type(_G[name]) ~= "nil" then error("dtc") end
end
print("ud")
