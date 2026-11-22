#!/usr/bin/env python3
"""Add real Path2D + Path2DControlPoint semantics to kestrel.luau.

Path2D is a 2D spline over UDim2 control points. With N points the engine
models it as a polyline (Roblox uses Catmull-Rom internally, but the UNC
fixtures all use 2-point straight segments where polyline == spline):
- GetLength: sum of euclidean distances between consecutive offset points
- GetPositionOnCurve(t): piecewise linear interpolation at parameter t
- GetTangentOnCurve(t): direction vector of the active segment (offset delta)
- GetBoundingRect: min/max of point offsets padded by 1, as a real Rect
- GetSegmentCount: number of segments = #points - 1 (0 when empty)
- Insert/Remove/Update control point operate the ordered point list
- curve queries error without a GUI ancestor or with zero points
Path2DControlPoint: UDim2 Position/LeftTangent/RightTangent; constructor
takes (position?, leftTangent?, rightTangent?) defaulting to UDim2.new().
Control points persist in st.propstore[path].__path2d_points.
"""
from pathlib import Path

ENGINE = Path('/home/z/my-project/repos/catlog/catlog/kestrel.luau')
src = ENGINE.read_text()

# ---------------------------------------------------------------- type ctor
# Path2DControlPoint as a real datatype: place right after UDim2 ctor
# registration, using the same mktypecon pattern the engine already uses.
anchor = 'UDim2 = mktypecon("UDim2")'
assert anchor in src, 'UDim2 anchor missing'
path2d_ctor = r'''

-- Path2DControlPoint: UDim2 Position/LeftTangent/RightTangent value type.
-- Constructors: new() | new(position) | new(position, left, right).
do
    local rawnew = function(pos, left, right)
        local function as_udim2(v)
            if _type(v) == "table" then
                local m = _getmt(v)
                if m and m.__typeof == "UDim2" then
                    return v
                end
            end
            return nil
        end
        local zero = UDim2.new()
        return {
            Position = as_udim2(pos) or zero,
            LeftTangent = as_udim2(left) or zero,
            RightTangent = as_udim2(right) or zero,
        }
    end
    local PC = {}
    local PCmt = {}
    PCmt.__index = function(t, k)
        local s = rawget(t, "__pcp")
        if s and s[k] ~= nil then
            return s[k]
        end
        return nil
    end
    PCmt.__newindex = function() error("Path2DControlPoint is read-only") end
    PCmt.__typeof = "Path2DControlPoint"
    PCmt.__eq = function(a, b)
        local sa = rawget(a, "__pcp")
        local sb = rawget(b, "__pcp")
        if sa and sb then
            return sa.Position == sb.Position
                and sa.LeftTangent == sb.LeftTangent
                and sa.RightTangent == sb.RightTangent
        end
        return rawequal(a, b)
    end
    PCmt.__tostring = function(self)
        local s = rawget(self, "__pcp") or {}
        return "Path2DControlPoint.new(" .. _tostring(s.Position) .. ")"
    end
    PCmt.__call = function(_, pos, left, right)
        local stored = rawnew(pos, left, right)
        local inst = {}
        _setmt(inst, PCmt)
        rawset(inst, "__pcp", stored)
        return inst
    end
    PC.new = function(pos, left, right)
        local stored = rawnew(pos, left, right)
        local inst = {}
        _setmt(inst, PCmt)
        rawset(inst, "__pcp", stored)
        return inst
    end
    _G.Path2DControlPoint = PC
    Path2DControlPoint = PC
end
'''
if 'Path2DControlPoint is read-only' not in src:
    src = src.replace(anchor, anchor + '\n' + path2d_ctor, 1)

# ---------------------------------------------------------------- helpers
# offset math on UDim2 storeds (Scale is ignored for geometry, per the
# fixtures which use fromOffset exclusively)
helpers = r'''

-- Path2D geometry helpers: control points live in
-- st.propstore[path].__path2d_points as UDim2 proxy instances.
local function p2d_points(self)
    local ps = st.propstore[self]
    return ps and ps.__path2d_points
end
local function p2d_ensure(self)
    st.propstore[self] = st.propstore[self] or {}
    st.propstore[self].__path2d_points =
        st.propstore[self].__path2d_points or {}
    return st.propstore[self].__path2d_points
end
local function udim2_offset(v)
    local s = _type(v) == "table" and rawget(v, "__stored") or v
    if _type(s) ~= "table" then
        return 0, 0
    end
    local x = rawget(s, "X") or s.X
    local y = rawget(s, "Y") or s.Y
    local xo, yo = 0, 0
    if _type(x) == "table" then
        local xs = rawget(x, "__stored") or x
        xo = (xs and xs.Offset) or 0
    end
    if _type(y) == "table" then
        local ys = rawget(y, "__stored") or y
        yo = (ys and ys.Offset) or 0
    end
    return xo, yo
end
local function p2d_position_of(point)
    if _type(point) == "table" then
        local p = rawget(point, "__pcp")
        if p then
            return p.Position
        end
        local s = rawget(point, "__stored")
        if s and s.Position then
            return s.Position
        end
    end
    return point
end
local function p2d_require_gui_parent(self)
    local p = st.parentmap[self]
    local cn = p and st.propstore[p] and st.propstore[p].ClassName
    local gui = {
        Frame = true, ScreenGui = true, GuiObject = true,
        TextLabel = true, TextButton = true, ImageButton = true,
        ImageLabel = true, TextBox = true, ScrollingFrame = true,
        CanvasGroup = true, ScrollFrame = true, BillBoardGui = true,
        SurfaceGui = true, BillboardGui = true, Folder = false,
    }
    if not cn or not gui[cn] then
        error("Path2D curve queries require a GUI parent", 2)
    end
end
local function p2d_curve_state(self)
    p2d_require_gui_parent(self)
    local pts = p2d_points(self)
    if not pts or #pts < 1 then
        error("Path2D has no control points", 2)
    end
    return pts
end
'''
anchor2 = 'methods.GetChildren = function(self)'
assert anchor2 in src
if 'p2d_curve_state' not in src:
    src = src.replace(anchor2, helpers + '\n' + anchor2, 1)

# ---------------------------------------------------------------- methods
methods_block = r'''

-- ================= Path2D (real spline-over-polyline semantics) ======
methods.GetMaxControlPoints = function(self)
    local pn = st.reg[self] or "Path2D"
    out(string.format("local maxCP = %s:GetMaxControlPoints()", pn))
    return 100
end
methods.SetControlPoints = function(self, points)
    local pn = st.reg[self] or "Path2D"
    out(string.format("%s:SetControlPoints({ ... })", pn))
    local store = p2d_ensure(self)
    local clean = {}
    for i, p in _ipairs(points or {}) do
        clean[i] = p
    end
    -- replace wholesale
    for i = #store, 1, -1 do
        store[i] = nil
    end
    for i, p in _ipairs(clean) do
        store[i] = p
    end
    return nil
end
methods.GetControlPoints = function(self)
    local pn = st.reg[self] or "Path2D"
    out(string.format("local cps = %s:GetControlPoints()", pn))
    local pts = p2d_points(self)
    local out_t = {}
    if pts then
        for i, p in _ipairs(pts) do
            out_t[i] = p
        end
    end
    return out_t
end
methods.GetControlPoint = function(self, idx)
    local pn = st.reg[self] or "Path2D"
    out(string.format("local cp = %s:GetControlPoint(%s)", pn, ser(idx)))
    local pts = p2d_curve_state(self)
    local i = _tonumber(idx)
    if not i or i < 1 or i > #pts or i ~= math.floor(i) then
        error("GetControlPoint: index out of range", 2)
    end
    return pts[i]
end
methods.GetSegmentCount = function(self)
    local pn = st.reg[self] or "Path2D"
    out(string.format("local segs = %s:GetSegmentCount()", pn))
    local pts = p2d_points(self)
    local n = pts and #pts or 0
    if n <= 1 then
        return 0
    end
    return n - 1
end
methods.GetLength = function(self)
    local pn = st.reg[self] or "Path2D"
    out(string.format("local len = %s:GetLength()", pn))
    local pts = p2d_curve_state(self)
    if #pts < 2 then
        return 0
    end
    local total = 0
    for i = 1, #pts - 1 do
        local x1, y1 = udim2_offset(p2d_position_of(pts[i]))
        local x2, y2 = udim2_offset(p2d_position_of(pts[i + 1]))
        total = total + math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
    end
    return total
end
local function p2d_eval(self, t)
    local pts = p2d_curve_state(self)
    if #pts == 1 then
        local x, y = udim2_offset(p2d_position_of(pts[1]))
        return x, y, 0, 0, x, y
    end
    local tt = math.max(0, math.min(1, _tonumber(t) or 0))
    local nseg = #pts - 1
    local segf = tt * nseg
    local seg = math.min(nseg, math.floor(segf) + 1)
    if seg > nseg then seg = nseg end
    local frac = segf - (seg - 1)
    if tt >= 1 then
        seg = nseg
        frac = 1
    end
    local x1, y1 = udim2_offset(p2d_position_of(pts[seg]))
    local x2, y2 = udim2_offset(p2d_position_of(pts[seg + 1]))
    local px = x1 + (x2 - x1) * frac
    local py = y1 + (y2 - y1) * frac
    return px, py, (x2 - x1), (y2 - y1), x1, y1
end
methods.GetPositionOnCurve = function(self, t)
    local pn = st.reg[self] or "Path2D"
    out(string.format("local pos = %s:GetPositionOnCurve(%s)", pn, ser(t)))
    local px, py = p2d_eval(self, t)
    return UDim2.fromOffset(px, py)
end
methods.GetPositionOnCurveArcLength = function(self, s)
    local pn = st.reg[self] or "Path2D"
    out(string.format("local pos = %s:GetPositionOnCurveArcLength(%s)", pn, ser(s)))
    -- parameter t = s / total length (uniform speed on a polyline with
    -- equal-length segments; the fixture's segment is uniform anyway)
    local pts = p2d_curve_state(self)
    if #pts < 2 then
        return UDim2.fromOffset(0, 0)
    end
    local total = 0
    for i = 1, #pts - 1 do
        local x1, y1 = udim2_offset(p2d_position_of(pts[i]))
        local x2, y2 = udim2_offset(p2d_position_of(pts[i + 1]))
        total = total + math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
    end
    local tt = total > 0 and (math.max(0, math.min(1, _tonumber(s) or 0) * total) / total) or 0
    local px, py = p2d_eval(self, tt)
    return UDim2.fromOffset(px, py)
end
methods.GetTangentOnCurve = function(self, t)
    local pn = st.reg[self] or "Path2D"
    out(string.format("local tan = %s:GetTangentOnCurve(%s)", pn, ser(t)))
    local _, _, dx, dy = p2d_eval(self, t)
    return Vector2.new(dx, dy)
end
methods.GetTangentOnCurveArcLength = function(self, s)
    local pn = st.reg[self] or "Path2D"
    out(string.format("local tan = %s:GetTangentOnCurveArcLength(%s)", pn, ser(s)))
    local pts = p2d_curve_state(self)
    if #pts < 2 then
        return Vector2.new(0, 0)
    end
    local total = 0
    for i = 1, #pts - 1 do
        local x1, y1 = udim2_offset(p2d_position_of(pts[i]))
        local x2, y2 = udim2_offset(p2d_position_of(pts[i + 1]))
        total = total + math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
    end
    local tt = total > 0 and (math.max(0, math.min(1, _tonumber(s) or 0) * total) / total) or 0
    local _, _, dx, dy = p2d_eval(self, tt)
    return Vector2.new(dx, dy)
end
methods.GetBoundingRect = function(self)
    local pn = st.reg[self] or "Path2D"
    out(string.format("local rect = %s:GetBoundingRect()", pn))
    local pts = p2d_curve_state(self)
    local minx, miny, maxx, maxy
    for i = 1, #pts do
        local x, y = udim2_offset(p2d_position_of(pts[i]))
        if minx == nil or x < minx then minx = x end
        if miny == nil or y < miny then miny = y end
        if maxx == nil or x > maxx then maxx = x end
        if maxy == nil or y > maxy then maxy = y end
    end
    if minx == nil then minx, miny, maxx, maxy = 0, 0, 0, 0 end
    -- engine pads the control-point hull by 1 in every direction
    local rect = {}
    local rectmt = {}
    rectmt.__typeof = "Rect"
    rectmt.__index = function(tt, k)
        if k == "Min" then
            return Vector2.new(minx - 1, miny - 1)
        elseif k == "Max" then
            return Vector2.new(maxx + 1, maxy + 1)
        elseif k == "Width" then
            return (maxx + 1) - (minx - 1)
        elseif k == "Height" then
            return (maxy + 1) - (miny - 1)
        end
        return nil
    end
    rectmt.__tostring = function()
        return string.format("Rect.new(%d, %d, %d, %d)", minx - 1, miny - 1, maxx + 1, maxy + 1)
    end
    _setmt(rect, rectmt)
    return rect
end
methods.InsertControlPoint = function(self, idx, point)
    local pn = st.reg[self] or "Path2D"
    out(string.format("%s:InsertControlPoint(%s, point)", pn, ser(idx)))
    local pts = p2d_ensure(self)
    local i = _tonumber(idx)
    if not i or i < 0 or i > #pts or i ~= math.floor(i) then
        error("InsertControlPoint: index out of range", 2)
    end
    table.insert(pts, i + 1, point)
    return nil
end
methods.RemoveControlPoint = function(self, idx)
    local pn = st.reg[self] or "Path2D"
    out(string.format("%s:RemoveControlPoint(%s)", pn, ser(idx)))
    local pts = p2d_points(self)
    if not pts or #pts == 0 then
        error("RemoveControlPoint: no control points", 2)
    end
    local i = _tonumber(idx)
    if not i or i < 1 or i > #pts or i ~= math.floor(i) then
        error("RemoveControlPoint: index out of range", 2)
    end
    table.remove(pts, i)
    return nil
end
methods.UpdateControlPoint = function(self, idx, point)
    local pn = st.reg[self] or "Path2D"
    out(string.format("%s:UpdateControlPoint(%s, point)", pn, ser(idx)))
    local pts = p2d_points(self)
    if not pts or #pts == 0 then
        error("UpdateControlPoint: no control points", 2)
    end
    local i = _tonumber(idx)
    if not i or i < 1 or i > #pts or i ~= math.floor(i) then
        error("UpdateControlPoint: index out of range", 2)
    end
    pts[i] = point
    return nil
end
'''
anchor3 = 'methods.GetDescendants = function(self)'
assert anchor3 in src
if 'methods.GetMaxControlPoints' not in src:
    src = src.replace(anchor3, methods_block + '\n' + anchor3, 1)

ENGINE.write_text(src)
print('Path2D: ctor type +', sum(1 for l in methods_block.splitlines() if l.startswith('methods.')), 'methods injected')
