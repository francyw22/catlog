-- Portable ballistic approximation test (no native Roblox types required).
local Ballistics = require('./ballistics')
local vmt = {}
vmt.__index = function(v, key)
    if key == 'Magnitude' then return math.sqrt(v.X*v.X + v.Y*v.Y + v.Z*v.Z) end
end
local function vec(x, y, z) return setmetatable({X=x, Y=y, Z=z}, vmt) end
vmt.__add = function(a,b) return vec(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
vmt.__mul = function(a,b) return vec(a.X*b,a.Y*b,a.Z*b) end
vmt.__div = function(a,b) return vec(a.X/b,a.Y/b,a.Z/b) end
local fmt = {}
fmt.__index = function(f, key)
    if key == 'Rotation' then return setmetatable({Position=vec(0,0,0), angle=f.angle}, fmt) end
end
fmt.__add = function(f,v) return setmetatable({Position=f.Position+v,angle=f.angle}, fmt) end
fmt.__mul = function(a,b) return setmetatable({Position=a.Position+b.Position,angle=a.angle+b.angle}, fmt) end
local CFrame = {
    new=function(p) return setmetatable({Position=p,angle=0}, fmt) end,
    fromAxisAngle=function(axis, angle)
        assert(math.abs(axis.Z - 1) < 1e-6)
        return setmetatable({Position=vec(0,0,0),angle=angle}, fmt)
    end,
}
local root, falling, anchored, colliding, jointed, weld = {}, {}, {}, {}, {}, {}
local props = {
    [root]={Gravity=10},
    [falling]={Anchored=false, CanCollide=false, CFrame=CFrame.new(vec(0,10,0)),
        AssemblyLinearVelocity=vec(2,0,0), AssemblyAngularVelocity=vec(0,0,math.pi/2)},
    [anchored]={Anchored=true, CanCollide=false, CFrame=CFrame.new(vec(0,10,0))},
    [colliding]={Anchored=false, CanCollide=true, CFrame=CFrame.new(vec(0,10,0))},
    [jointed]={Anchored=false, CanCollide=false, CFrame=CFrame.new(vec(0,10,0))},
    [weld]={Part0=jointed,Part1=anchored},
}
local parts = {[falling]=true,[anchored]=true,[colliding]=true,[jointed]=true}
local physics = Ballistics.new({roblox={Vector3={new=vec},CFrame=CFrame}}, {
    properties=props, parents={}, getDescendants=function() return {falling,anchored,colliding,jointed,weld} end,
    isA=function(o,class) return class == 'BasePart' and parts[o] or class == 'WeldConstraint' and o == weld end,
})
physics.advance(root, 0.2)
assert(math.abs(props[falling].Position.X - 0.4) < 1e-6)
assert(math.abs(props[falling].Position.Y - 9.8) < 1e-6)
assert(math.abs(props[falling].CFrame.angle - math.pi/10) < 1e-6)
assert(math.abs(props[falling].AssemblyLinearVelocity.Y + 2) < 1e-6)
assert(props[anchored].CFrame.Position.Y == 10 and props[colliding].CFrame.Position.Y == 10)
assert(props[jointed].CFrame.Position.Y == 10)
physics.advance(root, 0.2)
assert(math.abs(props[falling].CFrame.angle - math.pi/5) < 1e-6)
assert(math.abs(props[falling].Position.Y - 9.2) < 1e-6)
print('portable ballistics tests passed')
