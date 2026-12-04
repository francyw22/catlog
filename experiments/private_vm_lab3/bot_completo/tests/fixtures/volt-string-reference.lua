return ({
    ef = function(VV)
        local VB;
        local Vb;
        do
            local Vp = ("")["byte"];
            local Vx = ("")["char"];
            local VA = ("")["sub"];
            local VU = ("")["gsub"];
            local Vm = error;
            local Vv, Vh;
            local Vu = {};
            local VD = {};
            local VW = 0;
            VB = function(Va)
                local VT = Vu[Va];
                if VT ~= nil then
                    return VT;
                end;
                local VH = (Va + 0xb562 + (Vb or 0)) % 0Xfff1;
                local VP = (Va + 0Xb562 + (Vb or 0)) % 0X7fffffff;
                local VG = 0;
                local function Vd(Vy)
                    VH = (VH * 0xd0 + 2836 + VG) % 0Xfff1;
                    VG = VG + 1;
                    local VI = (Vy - VH % 0x100) % 0x100;
                    VH = (VH + Vy) % 65521;
                    if VG <= 0x4 or VG > 8 then
                        VP = (VP * 33 + VI) % 2147483647;
                    end;
                    return VI; 
                end;
                local Vr = Vv[Va];
                local VK = Vr % 0X3ad;
                local Vk = (Vr - VK) / 0X3ad + 1;
                local Vj = VU(VA(Vh, Vk, Vk + VK - 1), ".....", function(VX)
                    local Vq, Vo, VN, Vf, Vz = Vp(VX, 1, 5);
                    local VM = ((((Vq - 0x21) * 0X55 + Vo - 0x21) * 0x55 + VN - 0x21) * 0x55 + Vf - 0x21) * 0X55 + Vz - 0x21;
                    local VY = VM % 16777216;
                    local VS = VM % 65536;
                    local VQ = VM % 0X100;
                    local VJ = Vd((VM - VY) / 0x1000000);
                    local Vl = Vd((VY - VS) / 0x10000);
                    local VL = Vd((VS - VQ) / 256);
                    local Vg = Vd(VQ);
                    return Vx(VJ, Vl, VL, Vg); 
                end);
                local Vn, Vs, Vc, Vt = Vp(Vj, 1, 0x4);
                local VO = Vn + Vs * 0X100 + Vc * 0X10000 + Vt * 0x1000000;
                local Ve, VC, VF, VZ = Vp(Vj, 5, 0x8);
                if not VZ or VG ~= #Vj or VO > #Vj - 8 or #Vj - 0x8 - VO > 3 or VP ~= Ve + VC * 256 + VF * 65536 + VZ * 0x1000000 then
                    Vm("Voltfuscator: C052", 0);
                end;
                Vj = VA(Vj, 9, VO + 8);
                if VO <= 0x40 then
                    VW = VW % 0x100 + 1;
                    local Vi = VD[VW];
                    if Vi then
                        Vu[Vi] = nil;
                    end;
                    VD[VW] = Va;
                    Vu[Va] = Vj;
                end;
                return Vj; 
            end;
            Vv = {};
            do
                local VR = VV.ew;
                if #VR ~= 0x28c then
                    Vm("Voltfuscator: C052", 0);
                end;
                local VE, Vw, BV, BB, Bb = 0, 1, 0, 0, 0x1505;
                local Bp;
                for Bx = 1, #VR do
                    local BA = Vp(VR, Bx);
                    Bb = (Bb * 0X21 + BA) % 2147483647;
                    local BU = (BA - 33 - 0xd) * 23 % 0x54;
                    VE = VE + BU % 0x2a * Vw;
                    if VE > 0X7ffffffe or Vw > 2147483647 then
                        Vm("Voltfuscator: C052", 0);
                    end;
                    if BU >= 42 then
                        Vw = Vw * 0X2a;
                    else
                        if VE < 1 then
                            Vm("Voltfuscator: C052", 0);
                        end;
                        if Bp then
                            if VE < 0xa or VE % 0X5 ~= 0 or VE >= 0x3ad or BV + VE > 3580 or Vv[Bp] ~= nil then
                                Vm("Voltfuscator: C052", 0);
                            end;
                            Vv[Bp] = BV * 0x3ad + VE;
                            BV = BV + VE;
                            BB = BB + 1;
                            Bp = nil;
                        else
                            Bp = VE;
                        end;
                        VE, Vw = 0, 1;
                    end; 
                end;
                if Bp ~= nil or Vw ~= 1 or VE ~= 0 or BB ~= 0X5d or BV ~= 0xdfc or Bb ~= 129968445 then
                    Vm("Voltfuscator: C052", 0);
                end; 
            end;
            Vh = VV.eT;
            if #Vh ~= 0Xdfc then
                Vm("Voltfuscator: C052", 0);
            end;
            return VB, function(Bm)
                Vb = Bm; 
            end; 
        end; 
    end,
ew=__reference_literals[29], eT=__reference_literals[30]
}):ef()
