--!nocheck
-- Limited geometric surface joins. Pure Luau geometry; no physics engine.
-- Only equally oriented, block-shaped Parts with explicitly known planar
-- surface types are supported. Unsupported nearby geometry fails before any
-- joints are created, rather than silently skipping possible contacts.
local PlanarJoin = {}
function PlanarJoin.plan(selected, outsiders, api)
    local planned = {}
    local names = {{'RightSurface','LeftSurface'}, {'TopSurface','BottomSurface'}, {'BackSurface','FrontSurface'}}
    local welded = {Smooth=true, SmoothNoOutlines=true, Studs=true, Inlet=true, Universal=true, Weld=true, Glue=true}
    local function check(part)
        local p = api.properties[part]
        assert(api.objects[part] == 'Part' and p.Shape == api.enum.PartType.Block and p.CFrame and p.Size,
            'surface joining supports only block Parts')
        return p
    end
    for _, a in ipairs(selected) do
        local pa = check(a)
        for _, b in ipairs(outsiders) do
            local pb = api.properties[b]
            if pb.CFrame and pb.Size then
                local delta = pb.CFrame.Position - pa.CFrame.Position
                -- A bounding-sphere rejection is safe even for rotated boxes.
                if delta.Magnitude <= (pa.Size.Magnitude + pb.Size.Magnitude) / 2 + 1e-5 then
                    pb = check(b)
                    local af, bf = pa.CFrame, pb.CFrame
                    assert(af.XVector:Dot(bf.XVector) > 1-1e-6 and af.YVector:Dot(bf.YVector) > 1-1e-6
                        and af.ZVector:Dot(bf.ZVector) > 1-1e-6, 'surface joining requires aligned part orientations')
                    local localDelta = af:VectorToObjectSpace(delta)
                    local offset = {localDelta.X, localDelta.Y, localDelta.Z}
                    local sizeA, sizeB = {pa.Size.X,pa.Size.Y,pa.Size.Z}, {pb.Size.X,pb.Size.Y,pb.Size.Z}
                    local face, axis, separated = 0, nil, false
                    for i = 1, 3 do
                        local gap = math.abs(offset[i]) - (sizeA[i] + sizeB[i]) / 2
                        if gap > 1e-5 then separated = true; break end
                        if math.abs(gap) <= 1e-5 then face += 1; axis = i end
                    end
                    if not separated and face == 1 and not api.connected(a, b) then
                        local positive = offset[axis] >= 0
                        local surfaceA = pa[names[axis][positive and 1 or 2]]
                        local surfaceB = pb[names[axis][positive and 2 or 1]]
                        assert(surfaceA and surfaceB and welded[surfaceA.Name] and welded[surfaceB.Name],
                            'surface joining requires known weldable surfaces; hinge and motor surfaces are unsupported')
                        table.insert(planned, {a, b})
                    end
                end
            else
                error('surface joining requires part geometry', 2)
            end
        end
    end
    return planned
end
return PlanarJoin
