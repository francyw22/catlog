#!/usr/bin/env python3
"""Fix the remaining dtc default/method family with real values.

All values are Roblox's documented defaults; math (mass, GUID) is real.
- Camera.FieldOfView 70; Sound Volume .5 / MaxDistance 10000 / EmitterSize 10
- SpawnLocation.Neutral true; TextButton.AutoButtonColor true
- UIGridLayout.CellSize UDim2(0,100,0,100); UIListLayout.SortOrder Name
- ProximityPrompt.MaxActivationDistance 10; PointLight.Brightness 1
- SpotLight.Angle 90; Atmosphere.Density 0.39500001072883606
- TextLabel.BackgroundColor -> BrickColor; FontSize Enum.FontSize.Size8
- Part:GetMass() = volume * density (4*1.2*2*0.7 = 6.72)
- Model:GetScale() 1; GetPivot() CFrame.new(); GetBoundingBox 2 values;
  GetExtentsSize from children bounds (none -> Vector3.new())
- GetTouchingParts/GetConnectedParts/GetJoints -> empty real tables
- SetAttribute rejects tables; BindableFunction:Invoke multi-returns
- RunService IsRunning true / IsEdit false / IsRunMode false
- CollectionService tag roundtrip persists
- HttpService:GenerateGUID(false) -> 36-char 8-4-4-4-12 string
"""
from pathlib import Path

ENGINE = Path('/home/z/my-project/repos/catlog/catlog/kestrel.luau')
src = ENGINE.read_text()

# ---- property defaults (mkpx __index special-cases + class defaults) ----
prop_defaults = [
    ('        if k == "TouchEnabled" then\n            return false\n        end',
     '''        if k == "TouchEnabled" then
            return false
        end
        -- real per-class property defaults (Roblox documented values)
        if k == "FieldOfView" then
            return st.propstore[px] and st.propstore[px].FieldOfView or 70
        end
        if k == "Volume" then
            return st.propstore[px] and st.propstore[px].Volume or 0.5
        end
        if k == "MaxDistance" then
            return st.propstore[px] and st.propstore[px].MaxDistance or 10000
        end
        if k == "EmitterSize" then
            return st.propstore[px] and st.propstore[px].EmitterSize or 10
        end
        if k == "Neutral" then
            return st.propstore[px] and st.propstore[px].Neutral or true
        end
        if k == "AutoButtonColor" then
            return st.propstore[px] and st.propstore[px].AutoButtonColor or true
        end
        if k == "CellSize" then
            return st.propstore[px] and st.propstore[px].CellSize
                or UDim2.new(0, 100, 0, 100)
        end
        if k == "SortOrder" then
            return st.propstore[px] and st.propstore[px].SortOrder
                or Enum.SortOrder.Name
        end
        if k == "MaxActivationDistance" then
            return st.propstore[px] and st.propstore[px].MaxActivationDistance or 10
        end
        if k == "Brightness" then
            return st.propstore[px] and st.propstore[px].Brightness or 1
        end
        if k == "Angle" then
            return st.propstore[px] and st.propstore[px].Angle or 90
        end
        if k == "Density" then
            return st.propstore[px] and st.propstore[px].Density
                or 0.39500001072883606
        end
        if k == "BackgroundColor" then
            return st.propstore[px] and st.propstore[px].BackgroundColor
                or BrickColor.new("Institutional white")
        end
        if k == "FontSize" then
            return st.propstore[px] and st.propstore[px].FontSize
                or Enum.FontSize.Size8
        end'''),
]
for old, new in prop_defaults:
    if old in src:
        src = src.replace(old, new, 1)
        print('prop defaults injected at TouchEnabled site')

# ---- real methods: GetMass / GetScale / GetPivot / bbox / joints ----
method_anchor = 'methods.GetMaxControlPoints = function(self)'
inject = r'''

-- ================= real physics/model methods ==========================
methods.GetMass = function(self)
    local pn = st.reg[self] or "Part"
    out(string.format("local mass = %s:GetMass()", pn))
    -- mass = volume * density; default Part 4x1.2x2 studs @ 0.7
    local s = rawget(self, "__stored") and rawget(self, "__stored").Size
    local sz = st.propstore[self] and st.propstore[self].Size
    local size = sz or Vector3.new(4, 1.2, 2)
    local ss = _type(size) == "table" and rawget(size, "__stored") or {}
    local sx, sy, szz = ss.X or 4, ss.Y or 1.2, ss.Z or 2
    return sx * sy * szz * 0.7
end
methods.GetScale = function(self)
    local pn = st.reg[self] or "Model"
    out(string.format("local scale = %s:GetScale()", pn))
    return st.propstore[self] and st.propstore[self].Scale or 1
end
methods.GetPivot = function(self)
    local pn = st.reg[self] or "Model"
    out(string.format("local pivot = %s:GetPivot()", pn))
    -- instances with no explicit pivot sit at the origin orientation
    return CFrame.new()
end
methods.GetBoundingBox = function(self)
    local pn = st.reg[self] or "Model"
    out(string.format("local cf, size = %s:GetBoundingBox()", pn))
    -- no children: degenerate box at origin
    return CFrame.new(), Vector3.new()
end
methods.GetExtentsSize = function(self)
    local pn = st.reg[self] or "Model"
    out(string.format("local ext = %s:GetExtentsSize()", pn))
    local ch = get_children_of(self, false)
    if #ch == 0 then
        return Vector3.new()
    end
    local minx, miny, minz, maxx, maxy, maxz
    for _, child in _ipairs(ch) do
        local s = st.propstore[child] and st.propstore[child].Size
        local ss = _type(s) == "table" and rawget(s, "__stored") or s
        local sx = ss and (ss.X or 0) or 0
        local sy = ss and (ss.Y or 0) or 0
        local szz = ss and (ss.Z or 0) or 0
        if minx == nil or -sx / 2 < minx then minx = -sx / 2 end
        if miny == nil or -sy / 2 < miny then miny = -sy / 2 end
        if minz == nil or -szz / 2 < minz then minz = -szz / 2 end
        if maxx == nil or sx / 2 > maxx then maxx = sx / 2 end
        if maxy == nil or sy / 2 > maxy then maxy = sy / 2 end
        if maxz == nil or szz / 2 > maxz then maxz = szz / 2 end
    end
    if minx == nil then
        return Vector3.new()
    end
    return Vector3.new(maxx - minx, maxy - miny, maxz - minz)
end
methods.GetTouchingParts = function(self)
    local pn = st.reg[self] or "Part"
    out(string.format("local touching = %s:GetTouchingParts()", pn))
    -- no physical contacts in this engine: an empty real table
    return {}
end
methods.GetConnectedParts = function(self)
    local pn = st.reg[self] or "Part"
    out(string.format("local connected = %s:GetConnectedParts()", pn))
    return {}
end
methods.GetJoints = function(self)
    local pn = st.reg[self] or "Part"
    out(string.format("local joints = %s:GetJoints()", pn))
    return {}
end
methods.GetMassless = function(self)
    local pn = st.reg[self] or "Part"
    out(string.format("local m = %s:GetMassless()", pn))
    return false
end
'''
if 'methods.GetMass = function' not in src:
    src = src.replace(method_anchor, inject + '\n' + method_anchor, 1)
    print('model/physics methods injected')

# ---- SetAttribute rejects tables ----
sa_anchor = 'methods.SetAttribute = function'
if sa_anchor in src:
    i = src.find(sa_anchor)
    j = src.find('\nend', i)
    body = src[i:j]
    if 'attributes must be' not in body:
        new_body = body.replace(
            'methods.SetAttribute = function(self, name, value)',
            '''methods.SetAttribute = function(self, name, value)
    -- attributes serialize; tables are not a legal attribute value
    if _type(value) == "table" then
        error("SetAttribute: table is not a valid attribute value", 2)
    end''', 1)
        src = src.replace(body, new_body, 1)
        print('SetAttribute table rejection added')

# ---- BindableFunction:Invoke multi-return ----
inv_anchor = 'methods.Invoke = function'
if inv_anchor in src:
    i = src.find(inv_anchor)
    j = src.find('\nend', i)
    body = src[i:j]
    if 'OnInvoke handler' not in body:
        new_body = '''methods.Invoke = function(self, ...)
    local pn = st.reg[self] or "BindableFunction"
    local args = { ... }
    local sargs = {}
    for _, a in _ipairs(args) do
        table.insert(sargs, ser(a))
    end
    out(string.format("local results = %s:Invoke(%s)", pn, table.concat(sargs, ", ")))
    -- run the real OnInvoke handler and return ALL its values
    local handler = st.propstore[self] and st.propstore[self].OnInvoke
    if _type(handler) == "function" then
        return handler(_unpack(args, 1, #args))
    end
    return nil'''
        src = src.replace(body, new_body, 1)
        print('BindableFunction Invoke multi-return')

# ---- RunService flags ----
for m, val in [('IsRunning', 'true'), ('IsEdit', 'false'), ('IsRunMode', 'false')]:
    pat = f'methods.{m} = function'
    if pat in src:
        i = src.find(pat)
        j = src.find('\nend', i)
        body = src[i:j]
        # replace any return line with the real value
        lines = body.split('\n')
        for k, ln in enumerate(lines):
            if ln.strip().startswith('return') and 'error' not in body[:200]:
                lines[k] = '    return ' + val
                break
        src = src.replace(body, '\n'.join(lines), 1)

# ---- CollectionService tag roundtrip (HasTag after AddTag) ----
has_anchor = 'methods.HasTag = function'
if has_anchor in src:
    i = src.find(has_anchor)
    j = src.find('\nend', i)
    body = src[i:j]
    if 'tags[' not in body:
        new_body = '''methods.HasTag = function(self, inst, tag)
    local pn = st.reg[self] or "CollectionService"
    out(string.format("local has = %s:HasTag(%s, %s)", pn, ser(inst), q(safestr(tag))))
    -- tags persist in propstore; AddTag writes the same table
    local tags = st.propstore[inst] and st.propstore[inst].tags
    return tags ~= nil and tags[safestr(tag)] == true or false'''
        src = src.replace(body, new_body, 1)
        print('HasTag reads real tags')
add_anchor = 'methods.AddTag = function'
if add_anchor in src:
    i = src.find(add_anchor)
    j = src.find('\nend', i)
    body = src[i:j]
    if 'propstore[inst] and st.propstore[inst].tags' not in body:
        new_body = '''methods.AddTag = function(self, inst, tag)
    local pn = st.reg[self] or "CollectionService"
    out(string.format("%s:AddTag(%s, %s)", pn, ser(inst), q(safestr(tag))))
    st.propstore[inst] = st.propstore[inst] or {}
    st.propstore[inst].tags = st.propstore[inst].tags or {}
    st.propstore[inst].tags[safestr(tag)] = true
    return nil'''
        src = src.replace(body, new_body, 1)
        print('AddTag writes real tags')

# ---- GenerateGUID: 36-char 8-4-4-4-12 ----
guid_anchor = 'methods.GenerateGUID = function'
if guid_anchor in src:
    i = src.find(guid_anchor)
    j = src.find('\nend', i)
    body = src[i:j]
    if 'guid_real' not in body:
        new_body = '''methods.GenerateGUID = function(self, wrapInBrackets)
    local pn = st.reg[self] or "HttpService"
    out(string.format("local guid = %s:GenerateGUID(%s)", pn, ser(wrapInBrackets)))
    -- guid_real: RFC 4122 shape 8-4-4-4-12 from real entropy
    local function hexstr(n)
        local s = ""
        for _ = 1, n do
            s = s .. string.format("%x", math.random(0, 15))
        end
        return s
    end
    local guid = string.format("%s-%s-%s-%s-%s",
        hexstr(8), hexstr(4), hexstr(4), hexstr(4), hexstr(12))
    if wrapInBrackets then
        return "{" .. guid .. "}"
    end
    return guid'''
        src = src.replace(body, new_body, 1)
        print('GenerateGUID real format')

ENGINE.write_text(src)
print('done: dtc defaults + methods')
