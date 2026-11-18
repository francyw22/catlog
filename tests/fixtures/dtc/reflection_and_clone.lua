-- verbatim from the user's '4k dtc' (checks 58, 7)
local zalk = {}
local function addCheck(func) table.insert(zalk, func) end
addCheck(function() local inst = Instance.new('AudioListener')
if not inst then return false end
-- Just check that we can get ClassName and it matches
if inst.ClassName ~= 'AudioListener' then return false end
-- Try to get a property that exists (if any)
local props = ReflectionService:GetPropertiesOfClass('AudioListener', { Security = SecurityCapabilities.fromCurrent() })
for _, prop in ipairs(props) do
    local val = inst[prop.Name]
    -- If it's a writable property, try to set it
    local ok, err = pcall(function() inst[prop.Name] = val end)
    if not ok then
        -- If it fails, it might be read-only, but we still pass
    end
    break
end
-- Try to call a method (if any) with dummy args
local methods = ReflectionService:GetMethodsOfClass('AudioListener', { Security = SecurityCapabilities.fromCurrent() })
for _, method in ipairs(methods) do
    if method.Name ~= 'Destroy' and method.Name ~= 'Clone' and method.Name ~= 'GetChildren' then
        -- Try calling with no args (or dummy)
        local ok, err = pcall(function() inst[method.Name](inst) end)
        -- If it fails, that's fine as long as it didn't crash
    end
    break
end
inst:Destroy()
return true
 end)
addCheck(function() local p = Instance.new('Part')
p.Name = 'Test'
if p.Name ~= 'Test' then return false end
local child = Instance.new('Part')
child.Name = 'Child'
child.Parent = p
if p:FindFirstChild('Child') ~= child then return false end
local clone = p:Clone()
if clone.Name ~= 'Test' then return false end
clone:Destroy()
p:Destroy()
return true
 end)
local bad = 0
for _, f in ipairs(zalk) do local ok, r = pcall(f) if not (ok and r) then bad = bad + 1 end end
print(bad == 0 and 'dtc' or 'ud')
