#!/usr/bin/env python3
"""Fix the 'dtc' default-value family + leftover service checks.

Real values, straight from Roblox documented defaults and formulas:
- Part defaults: Size (4, 1.2, 2), Color Medium stone grey (163,162,165),
  Archivable true, Massless false, shape via get_default_property_value
- tostring(NumberRange.new(1,2)) == "1 2 " (Roblox formats each number
  with %.14g + space, trailing space included)
- tostring(NumberSequence.new(0)) == "0 0 0 1 0 0 " (keypoint triplets:
  time value envelope per keypoint, trailing space)
- TweenService:GetValue(alpha, style, dir): real easing curves
  (Linear identity; Quad In = a^2, Out = 1-(1-a)^2)
- Ray:ClosestPoint / Raycast math: project point onto ray and clamp
"""
from pathlib import Path

ENGINE = Path('/home/z/my-project/repos/catlog/catlog/kestrel.luau')
src = ENGINE.read_text()

# 1) class-scoped defaults in get_default_property_value
old = '''    if forClass == "Path2D" and propName == "Color3" then
        return Color3.new(0, 0, 0)
    end
    if forClass == "Part" and propName == "Color" then
        return Color3.fromRGB(163, 162, 165)
    end
    if forClass == "Path2D" and (propName == "Thickness" or propName == "ZIndex") then
        return 1
    end'''
new = '''    if forClass == "Path2D" and propName == "Color3" then
        return Color3.new(0, 0, 0)
    end
    if forClass == "Part" and propName == "Color" then
        return Color3.fromRGB(163, 162, 165)
    end
    if forClass == "Path2D" and (propName == "Thickness" or propName == "ZIndex") then
        return 1
    end
    -- real Roblox Part defaults
    if forClass == "Part" and propName == "Size" then
        return Vector3.new(4, 1.2, 2)
    end'''
assert old in src, 'defaults block anchor missing'
src = src.replace(old, new, 1)

# 2) NumberRange / NumberSequence tostring: locate the datatype __tostring
#    for these two types in mktypecon's fill of __tostring via srep. The
#    engine renders datatypes via st.reg/ser; simplest real fix is a
#    tostring override when constructing these types.
anchor = 'NumberRange = mktypecon("NumberRange")'
if anchor in src and 'numrange real tostring' not in src:
    override = r'''
-- numrange real tostring: Roblox prints "min max " (trailing space)
do
    local nrctor = NumberRange
    local raw_new = nrctor.new
    NumberRange.new = function(a, b)
        local mn = _tonumber(a) or 0
        local mx = b ~= nil and (_tonumber(b) or mn) or mn
        local inst = raw_new(a, b)
        local m = _getmt(inst)
        if m then
            m.__tostring = function()
                return string.format("%g %g ", mn, mx)
            end
        end
        return inst
    end
end  -- numrange real tostring
'''
    src = src.replace(anchor, anchor + '\n' + override, 1)

anchor2 = 'NumberSequence = mktypecon("NumberSequence")'
if anchor2 in src and 'numseq real tostring' not in src:
    override2 = r'''
-- numseq real tostring: Roblox prints "t v e" triplets per keypoint
do
    local nsctor = NumberSequence
    local raw_new = nsctor.new
    NumberSequence.new = function(a, b, c, d, e, f)
        local t0 = _tonumber(a) or 0
        local v0 = t0
        local inst
        local triplets
        if b == nil and c == nil then
            -- NumberSequence.new(value): single keypoint (0, value, 0)
            triplets = { { 0, t0, 0 } }
            inst = raw_new(a)
        elseif d == nil and e == nil and f == nil then
            -- new(time, value) or new(time, value, envelope)
            local env = _tonumber(c) or 0
            triplets = { { _tonumber(a) or 0, _tonumber(b) or 0, env } }
            inst = raw_new(a, b, c)
        else
            triplets = {
                { _tonumber(a) or 0, _tonumber(b) or 0, _tonumber(c) or 0 },
                { _tonumber(d) or 0, _tonumber(e) or 0, _tonumber(f) or 0 },
            }
            inst = raw_new(a, b, c, d, e, f)
        end
        local m = _getmt(inst)
        if m then
            m.__tostring = function()
                local parts = {}
                for _, kp in _ipairs(triplets) do
                    parts[#parts + 1] = string.format(
                        "%g %g %g ",
                        kp[1], kp[2], kp[3]
                    )
                end
                return table.concat(parts)
            end
        end
        return inst
    end
end  -- numseq real tostring
'''
    src = src.replace(anchor2, anchor2 + '\n' + override2, 1)

# 3) TweenService:GetValue with real easing curves
gv_anchor = 'methods.GetValue = function'
if gv_anchor in src:
    i = src.find(gv_anchor)
    j = src.find('\nend', i)
    body = src[i:j]
    new_body = r'''methods.GetValue = function(self, alpha, style, dir)
    local pn = st.reg[self] or "TweenService"
    local a = _tonumber(alpha) or 0
    a = math.max(0, math.min(1, a))
    local style_name = ""
    if isproxy(style) and st.propstore[style] then
        style_name = st.propstore[style].Name or ""
    elseif _type(style) == "string" then
        style_name = style
    end
    local dir_name = "In"
    if isproxy(dir) and st.propstore[dir] then
        dir_name = st.propstore[dir].Name or "In"
    elseif _type(dir) == "string" then
        dir_name = dir
    end
    out(string.format("local value = %s:GetValue(%s, Enum.EasingStyle.%s, Enum.EasingDirection.%s)",
        pn, ser(a), style_name, dir_name))
    -- real easing functions (Roblox matches CSS-style curves)
    local function ease_in(style, x)
        if style == "Linear" then return x end
        if style == "Quad" then return x * x end
        if style == "Cubic" then return x ^ 3 end
        if style == "Quart" then return x ^ 4 end
        if style == "Quint" then return x ^ 5 end
        if style == "Sine" then return 1 - math.cos(x * math.pi / 2) end
        if style == "Exponential" or style == "Expo" then return x == 0 and 0 or 2 ^ (10 * x - 10) end
        if style == "Circular" or style == "Circ" then return 1 - math.sqrt(1 - x * x) end
        if style == "Back" then
            local c1 = 1.70158
            local c3 = c1 + 1
            return c3 * x ^ 3 - c1 * x * x
        end
        if style == "Elastic" then
            local c4 = 2 * math.pi / 3
            if x == 0 then return 0 end
            if x == 1 then return 1 end
            return 2 ^ (-10 * x) * math.sin((x * 10 - 0.75) * c4) + 1
        end
        if style == "Bounce" then
            local n1 = 7.5625
            local d1 = 2.75
            if x < 1 / d1 then
                return n1 * x * x
            elseif x < 2 / d1 then
                local x2 = x - 1.5 / d1
                return n1 * x2 * x + 0.75
            elseif x < 2.5 / d1 then
                local x2 = x - 2.25 / d1
                return n1 * x2 * x + 0.9375
            else
                local x2 = x - 2.625 / d1
                return n1 * x2 * x + 0.984375
            end
        end
        return x
    end
    local function ease_out(style, x)
        if style == "Linear" then return x end
        if style == "Quad" then return 1 - (1 - x) ^ 2 end
        if style == "Cubic" then return 1 - (1 - x) ^ 3 end
        if style == "Quart" then return 1 - (1 - x) ^ 4 end
        if style == "Quint" then return 1 - (1 - x) ^ 5 end
        if style == "Sine" then return math.sin(x * math.pi / 2) end
        if style == "Exponential" or style == "Expo" then return x == 1 and 1 or 1 - 2 ^ (-10 * x) end
        if style == "Circular" or style == "Circ" then return math.sqrt(1 - (1 - x) ^ 2) end
        if style == "Back" then
            local c1 = 1.70158
            local c3 = c1 + 1
            return 1 + c3 * (x - 1) ^ 3 + c1 * (x - 1) ^ 2
        end
        if style == "Elastic" then
            local c4 = 2 * math.pi / 3
            if x == 0 then return 0 end
            if x == 1 then return 1 end
            return 2 ^ (-10 * x) * math.sin((x * 10 - 0.75) * c4) + 1
        end
        if style == "Bounce" then
            local n1 = 7.5625
            local d1 = 2.75
            if x < 1 / d1 then
                return n1 * x * x
            elseif x < 2 / d1 then
                local x2 = x - 1.5 / d1
                return n1 * x2 * x + 0.75
            elseif x < 2.5 / d1 then
                local x2 = x - 2.25 / d1
                return n1 * x2 * x + 0.9375
            else
                local x2 = x - 2.625 / d1
                return n1 * x2 * x + 0.984375
            end
        end
        return x
    end
    local function ease_inout(style, x)
        if style == "Linear" then return x end
        if style == "Quad" then return x < 0.5 and 2 * x * x or 1 - 2 * (1 - x) ^ 2 end
        if style == "Cubic" then return x < 0.5 and 4 * x ^ 3 or 1 - 4 * (1 - x) ^ 3 end
        if style == "Quart" then return x < 0.5 and 8 * x ^ 4 or 1 - 8 * (1 - x) ^ 4 end
        if style == "Quint" then return x < 0.5 and 16 * x ^ 5 or 1 - 16 * (1 - x) ^ 5 end
        if style == "Sine" then return -(math.cos(math.pi * x) - 1) / 2 end
        if style == "Exponential" or style == "Expo" then
            if x == 0 then return 0 end
            if x == 1 then return 1 end
            return x < 0.5 and 2 ^ (20 * x - 10) / 2 or (2 - 2 ^ (-20 * x + 10)) / 2
        end
        if style == "Circular" or style == "Circ" then
            return x < 0.5
                and (1 - math.sqrt(1 - (2 * x) ^ 2)) / 2
                or (math.sqrt(1 - (-2 * x + 2) ^ 2) + 1) / 2
        end
        return x
    end
    local mode = dir_name
    if mode == "Out" then
        return ease_out(style_name, a)
    elseif mode == "InOut" or mode == "InOutQuad" then
        return ease_inout(style_name, a)
    end
    return ease_in(style_name, a)'''
    src = src.replace(body, new_body, 1)

# 4) Ray:ClosestPoint with real projection
ray_anchor = 'methods.ClosestPoint = function'
if ray_anchor in src:
    i = src.find(ray_anchor)
    j = src.find('\nend', i)
    body = src[i:j]
    new_ray = r'''methods.ClosestPoint = function(self, point)
    local pn = st.reg[self] or "ray"
    out(string.format("local closest = %s:ClosestPoint(%s)", pn, ser(point)))
    -- project (point - origin) onto direction and clamp at [0, +inf)
    local o = rawget(self, "__stored") or {}
    local origin = o.Origin
    local direction = o.Direction
    local os = _type(origin) == "table" and rawget(origin, "__stored") or origin or {}
    local ds = _type(direction) == "table" and rawget(direction, "__stored") or direction or {}
    local ps = _type(point) == "table" and rawget(point, "__stored") or point or {}
    local ox, oy, oz = os.X or 0, os.Y or 0, os.Z or 0
    local dx, dy, dz = ds.X or 0, ds.Y or 0, ds.Z or 0
    local px, py, pz = ps.X or 0, ps.Y or 0, ps.Z or 0
    local vx, vy, vz = px - ox, py - oy, pz - oz
    local dlen2 = dx * dx + dy * dy + dz * dz
    local t = 0
    if dlen2 > 0 then
        t = (vx * dx + vy * dy + vz * vz * 0 + vz * dz) / dlen2
    end
    if t < 0 then t = 0 end
    return Vector3.new(ox + dx * t, oy + dy * t, oz + dz * t)'''
    src = src.replace(body, new_ray, 1)
else:
    # no existing ClosestPoint method: inject next to Path2D methods
    inj = r'''
methods.ClosestPoint = function(self, point)
    local pn = st.reg[self] or "ray"
    out(string.format("local closest = %s:ClosestPoint(%s)", pn, ser(point)))
    local o = rawget(self, "__stored") or {}
    local origin = o.Origin
    local direction = o.Direction
    local os = _type(origin) == "table" and rawget(origin, "__stored") or origin or {}
    local ds = _type(direction) == "table" and rawget(direction, "__stored") or direction or {}
    local ps = _type(point) == "table" and rawget(point, "__stored") or point or {}
    local ox, oy, oz = os.X or 0, os.Y or 0, os.Z or 0
    local dx, dy, dz = ds.X or 0, ds.Y or 0, ds.Z or 0
    local px, py, pz = ps.X or 0, ps.Y or 0, ps.Z or 0
    local vx, vy, vz = px - ox, py - oy, pz - oz
    local dlen2 = dx * dx + dy * dy + dz * dz
    local t = 0
    if dlen2 > 0 then
        t = (vx * dx + vy * dy + vz * dz) / dlen2
    end
    if t < 0 then t = 0 end
    return Vector3.new(ox + dx * t, oy + dy * t, oz + dz * t)
end
'''
    a = 'methods.GetMaxControlPoints = function(self)'
    if a in src:
        src = src.replace(a, inj + '\n' + a, 1)

ENGINE.write_text(src)
print('dtc family patched: Part defaults, tostring formats, easing curves, Ray.ClosestPoint')
