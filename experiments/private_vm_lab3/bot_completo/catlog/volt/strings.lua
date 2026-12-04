local Bu=_G
local BW=__volt_BW
                            local aZ = __volt_literals[20];
                            do
                                local ai = aZ;
                                aZ = {};
                                local aR = Bu[__volt_outer[576048840]][__volt_outer[495863869]];
                                local aE = Bu[__volt_outer[576048840]][__volt_outer[900944342]];
                                local aw = {
                                    1,
                                    #ai,
                                    1
                                };
                                local function TV()
                                    local TB = aw[1];
                                    if TB > aw[0x2] then
                                        return nil;
                                    end;
                                    local Tb = 0;
                                    local Tp = 1;
                                    while true do
                                        local Tx = aE(ai, TB);
                                        if not Tx then
                                            aw[1] = aw[2] + 1;
                                            return nil;
                                        end;
                                        TB = TB + 1;
                                        if Tx >= 0X50 then
                                            Tb = Tb + (Tx - 0X50) * Tp;
                                            Tp = Tp * 0X2d;
                                        else
                                            Tb = Tb + (Tx - 0x23) * Tp;
                                            break;
                                        end; 
                                    end;
                                    local TA = TB;
                                    aw[1] = TA + Tb;
                                    return aR(ai, TA, TA + Tb - 1); 
                                end;
                                repeat
                                    local TU = TV();
                                    if TU then
                                        aZ[aw[3]] = TU;
                                        aw[0x3] = aw[3] + 1;
                                    end;
                                until not TU; 
                            end;
                            local Po = (function()
                                local Tm = Bu[__volt_outer[1857751477]][__volt_outer[1243907818]];
                                local Tv, Th, Tu = Bu[__volt_outer[576048840]][__volt_outer[900944342]], Bu[__volt_outer[576048840]][__volt_outer[886981028]], Bu[__volt_outer[1358548269]][__volt_outer[387843095]];
                                local TD = BW[1];
                                local TW = BY or Bu[__volt_outer[931787281]];
                                local Ta, TT;
                                if BY and (BY[__volt_outer[1062086443]] and BY[__volt_outer[209660368]]) then
                                    Ta, TT = BY[__volt_outer[1062086443]], BY[__volt_outer[209660368]];
                                elseif TW and (TW[__volt_outer[1062086443]] and (TW[__volt_outer[209660368]] or TW[__volt_outer[484274368]])) then
                                    local TH = TW[__volt_outer[1062086443]];
                                    local TP = TW[__volt_outer[209660368]] or TW[__volt_outer[484274368]];
                                    Ta = function(TG, Td)
                                        return TH(TG, Td) % TD; 
                                    end;
                                    TT = function(Ty, TI)
                                        return TP(Ty, TI) % TD; 
                                    end;
                                else
                                    local Tr = {};
                                    for TK = 0, 15 do
                                        for Tk = 0, 15 do
                                            local TX, Tq, To, TN = TK, Tk, 0, 1;
                                            for Tf = 1, 0x4 do
                                                if TX % 0x2 ~= Tq % 2 then
                                                    To = To + TN;
                                                end;
                                                TX, Tq, TN = Tm(TX / 0X2), Tm(Tq / 2), TN * 0x2; 
                                            end;
                                            Tr[TK * 0x10 + Tk] = To; 
                                        end; 
                                    end;
                                    Ta = function(TM, TY)
                                        local TS, TQ = 0, 1;
                                        while TM > 0 or TY > 0 do
                                            TS = TS + Tr[TM % 0X10 * 16 + TY % 0x10] * TQ;
                                            TM, TY, TQ = Tm(TM / 16), Tm(TY / 0X10), TQ * 0X10; 
                                        end;
                                        return TS; 
                                    end;
                                    TT = function(TJ, Tl)
                                        local TL = 0x2 ^ (32 - Tl);
                                        return TJ % TL * 0X2 ^ Tl + Tm(TJ / TL); 
                                    end;
                                end;
                                local function Tg(Tj, Tn, Ts, Tc, Tt)
                                    local TO, Te, TC, TF, TZ, Ti, TR, TE, Tw, HV, HB, Hb, Hp, Hx, HA, HU = BW[0x45], BW[70], BW[71], BW[0X48], Tj[1], Tj[0x2], Tj[3], Tj[4], Tj[5], Tj[0x6], Tj[0X7], Tj[8], Tn, Ts, Tc, Tt;
                                    local Hm, Hv, Hh, Hu, HD, HW, Ha, HT, HH, HP, HG, Hd, Hy, HI, Hr, HK = TO, Te, TC, TF, TZ, Ti, TR, TE, Tw, HV, HB, Hb, Hp, Hx, HA, HU;
                                    for Hk = 1, 10 do
                                        Hu = (Hu + HT) % TD;
                                        Hm = (Hm + HD) % TD;
                                        Hy = TT(Ta(Hy, Hm), 16);
                                        HH = (HH + Hy) % TD;
                                        Hv = (Hv + HW) % TD;
                                        HI = TT(Ta(HI, Hv), 0X10);
                                        HD = TT(Ta(HD, HH), 0xc);
                                        Hm = (Hm + HD) % TD;
                                        Hy = TT(Ta(Hy, Hm), 0X8);
                                        HP = (HP + HI) % TD;
                                        HK = TT(Ta(HK, Hu), 16);
                                        Hh = (Hh + Ha) % TD;
                                        HH = (HH + Hy) % TD;
                                        HW = TT(Ta(HW, HP), 12);
                                        Hr = TT(Ta(Hr, Hh), 16);
                                        HD = TT(Ta(HD, HH), 0X7);
                                        Hv = (Hv + HW) % TD;
                                        HI = TT(Ta(HI, Hv), 8);
                                        HP = (HP + HI) % TD;
                                        HW = TT(Ta(HW, HP), 0X7);
                                        Hd = (Hd + HK) % TD;
                                        HT = TT(Ta(HT, Hd), 0Xc);
                                        HG = (HG + Hr) % TD;
                                        Hu = (Hu + HT) % TD;
                                        HK = TT(Ta(HK, Hu), 0x8);
                                        Hd = (Hd + HK) % TD;
                                        Ha = TT(Ta(Ha, HG), 12);
                                        HT = TT(Ta(HT, Hd), 7);
                                        Hh = (Hh + Ha) % TD;
                                        Hr = TT(Ta(Hr, Hh), 0X8);
                                        HG = (HG + Hr) % TD;
                                        Ha = TT(Ta(Ha, HG), 0X7);
                                        Hh = (Hh + HT) % TD;
                                        Hu = (Hu + HD) % TD;
                                        Hm = (Hm + HW) % TD;
                                        Hr = TT(Ta(Hr, Hu), 16);
                                        HK = TT(Ta(HK, Hm), 0x10);
                                        HG = (HG + HK) % TD;
                                        HW = TT(Ta(HW, HG), 0Xc);
                                        Hv = (Hv + Ha) % TD;
                                        HI = TT(Ta(HI, Hh), 0X10);
                                        HP = (HP + Hr) % TD;
                                        HD = TT(Ta(HD, HP), 0xc);
                                        HH = (HH + HI) % TD;
                                        Hy = TT(Ta(Hy, Hv), 0x10);
                                        HT = TT(Ta(HT, HH), 0Xc);
                                        Hu = (Hu + HD) % TD;
                                        Hh = (Hh + HT) % TD;
                                        HI = TT(Ta(HI, Hh), 0X8);
                                        Hr = TT(Ta(Hr, Hu), 8);
                                        HH = (HH + HI) % TD;
                                        HT = TT(Ta(HT, HH), 0X7);
                                        HP = (HP + Hr) % TD;
                                        HD = TT(Ta(HD, HP), 7);
                                        Hm = (Hm + HW) % TD;
                                        Hd = (Hd + Hy) % TD;
                                        Ha = TT(Ta(Ha, Hd), 12);
                                        Hv = (Hv + Ha) % TD;
                                        HK = TT(Ta(HK, Hm), 0x8);
                                        Hy = TT(Ta(Hy, Hv), 8);
                                        HG = (HG + HK) % TD;
                                        HW = TT(Ta(HW, HG), 0X7);
                                        Hd = (Hd + Hy) % TD;
                                        Ha = TT(Ta(Ha, Hd), 0X7); 
                                    end;
                                    return {
                                        (Hm + TO) % TD,
                                        (Hv + Te) % TD,
                                        (Hh + TC) % TD,
                                        (Hu + TF) % TD,
                                        (HD + TZ) % TD,
                                        (HW + Ti) % TD,
                                        (Ha + TR) % TD,
                                        (HT + TE) % TD,
                                        (HH + Tw) % TD,
                                        (HP + HV) % TD,
                                        (HG + HB) % TD,
                                        (Hd + Hb) % TD,
                                        (Hy + Hp) % TD,
                                        (HI + Hx) % TD,
                                        (Hr + HA) % TD,
                                        (HK + HU) % TD
                                    }; 
                                end;
                                local function HX(Hq, Ho, HN, Hf, HM, HY)
                                    if #Hq == 0 then
                                        return Hq;
                                    end;
                                    HN, Hf, HM, HY = HN or 1, Hf or 0, HM or 0, HY or 0;
                                    local HS, HQ = {}, 1;
                                    while HQ <= #Hq do
                                        local HJ = Tg(Ho, HN, Hf, HM, HY);
                                        for Hl = 1, 0X10 do
                                            local HL = HJ[Hl];
                                            for Hg = 1, 0X4 do
                                                if HQ > #Hq then
                                                    break;
                                                end;
                                                HS[HQ] = Th(Ta(Tv(Hq, HQ), HL % 256));
                                                HL, HQ = Tm(HL / 256), HQ + 1; 
                                            end; 
                                        end;
                                        HN = (HN + 1) % TD; 
                                    end;
                                    return Tu(HS); 
                                end;
                                local function Hj(Hn, Hs, Hc)
                                    return Tg(Hn, 0, Hs, Hc % TD, Tm(Hc / TD)); 
                                end;
                                local function Ht(HO, He, HC, HF, HZ)
                                    local Hi = Hj(HZ, HC, HF);
                                    local HR = {
                                        Ta(He, Hi[1])
                                    };
                                    for HE = 1, 0x8 do
                                        HR[HE + 1] = Ta(HO[HE], Hi[HE + 1]); 
                                    end;
                                    HR[10] = Hi[0xa];
                                    return HR; 
                                end;
                                local function Hw(PV, PB, Pb, Pp)
                                    local Px = Hj(Pp, PB, Pb);
                                    return {
                                        Ta(PV, Px[1]),
                                        Px[0xa]
                                    }; 
                                end;
                                local function PA(PU, Pm, Pv, Ph, Pu)
                                    local PD = Hj(Pu, Pv, Ph);
                                    return PU[0x2] == PD[0Xa] and PU[1] == Ta(Pm, PD[1]); 
                                end;
                                local function PW(Pa, PT, PH, PP, PG)
                                    local Pd = Hj(PG, PH, PP);
                                    if Pa[0Xa] ~= Pd[0Xa] or Pa[1] ~= Ta(PT, Pd[1]) then
                                        return nil;
                                    end;
                                    local Py = {};
                                    for PI = 1, 0X8 do
                                        Py[PI] = Ta(Pa[PI + 1], Pd[PI + 1]); 
                                    end;
                                    return Py; 
                                end;
                                local function Pr(PK)
                                    local Pk = {};
                                    for PX = 1, #PK do
                                        local Pq = PK[PX];
                                        Pk[PX] = Th(Pq % 0X100, Tm(Pq / 256) % 256, Tm(Pq / 0x10000) % 256, Tm(Pq / BW[0x49]) % 0x100); 
                                    end;
                                    return Tu(Pk); 
                                end;
                                return {
                                    block = Tg,
                                    crypt = HX,
                                    seal = Ht,
                                    sealAdmission = Hw,
                                    admit = PA,
                                    resolve = PW,
                                    packWords = Pr
                                }; 
                            end)();
                            local PN = {
                                BW[0x4a],
                                BW[0x4b],
                                BW[0X4c],
                                BW[77],
                                BW[78],
                                BW[0X4f],
                                BW[80],
                                BW[81]
                            };
                            local function Pf(PM, PY, PS)
                                local PQ = __volt_outer[7373738];
                                local PJ = {};
                                local Pl = Bu[__volt_outer[576048840]][__volt_outer[900944342]];
                                for PL = 1, #PQ do
                                    PJ[Pl(PQ, PL)] = PL - 1; 
                                end;
                                local Pg = Bu[__volt_outer[576048840]][__volt_outer[287468531]];
                                local Pj = Bu[__volt_outer[1857751477]][__volt_outer[1243907818]];
                                local Pn = Bu[__volt_outer[576048840]][__volt_outer[886981028]];
                                local Ps = Bu[__volt_outer[1358548269]][__volt_outer[655871835]];
                                local Pc = Bu[__volt_outer[1358548269]][__volt_outer[387843095]];
                                local function Pt(PO)
                                    return Po[__volt_outer[1105978864]](PO, PY, PS); 
                                end;
                                if Bu[__volt_outer[132189620]](PM) ~= __volt_outer[576048840] then
                                    return PM;
                                end;
                                local Pe = Pg(PM);
                                local PC = {};
                                local PF = 1;
                                while PF <= Pe do
                                    local PZ = Pe - PF + 1;
                                    local Pi = PZ >= 0X5 and 0x5 or PZ;
                                    local PR = 0;
                                    local PE = Pi > 1;
                                    for Pw = 0, 0X4 do
                                        local GV;
                                        if Pw < Pi then
                                            GV = PJ[Pl(PM, PF + Pw)];
                                            if not GV then
                                                PE = false;
                                                break;
                                            end;
                                        else
                                            GV = 0X54;
                                        end;
                                        PR = PR * 85 + GV; 
                                    end;
                                    if PE then
                                        local GB = Pj(PR / BW[0X49]) % 256;
                                        local Gb = Pj(PR / 0X10000) % 256;
                                        local Gp = Pj(PR / 256) % 256;
                                        local Gx = PR % 256;
                                        if Pi == 0X5 then
                                            Ps(PC, Pn(GB, Gb, Gp, Gx));
                                        elseif Pi == 4 then
                                            Ps(PC, Pn(GB, Gb, Gp));
                                        elseif Pi == 3 then
                                            Ps(PC, Pn(GB, Gb));
                                        elseif Pi == 2 then
                                            Ps(PC, Pn(GB));
                                        end;
                                    end;
                                    PF = PF + Pi; 
                                end;
                                return Pt(Pc(PC)); 
                            end;
                            local GA = {};
                            local GQ = (function(GU, Gm, Gv, Gh)
                                local Gu = Pf(Gv, Gh);
                                local GD, GW = Bu[__volt_outer[576048840]][__volt_outer[900944342]], Bu[__volt_outer[576048840]][__volt_outer[495863869]];
                                local function Ga(GT, GH)
                                    local GP, GG, Gd, Gy = GD(GT, GH, GH + 3);
                                    return GP + GG * 0x100 + Gd * 65536 + Gy * BW[73]; 
                                end;
                                local GI = {};
                                local Gr, GK = 1, 1;
                                for Gk = 1, #Gu, 0X4 do
                                    local GX = Ga(Gu, Gk);
                                    local Gq = GX % 0x10000;
                                    local Go = Bu[__volt_outer[1857751477]][__volt_outer[1243907818]](GX / 0x10000);
                                    GI[Gq] = {
                                        Gr,
                                        Go,
                                        GK
                                    };
                                    Gr, GK = Gr + Go, GK + 1; 
                                end;
                                Gu = nil;
                                return function(GN)
                                    local Gf = GI[GN];
                                    if not Gf then
                                        return nil;
                                    end;
                                    local GM = GW(GU, Gf[1], Gf[1] + Gf[2] - 1);
                                    GM = Pf(GM, Gm, Gf[3]);
                                    if #GM ~= 8 and #GM ~= 0X28 then
                                        return nil;
                                    end;
                                    local GY = {};
                                    for GS = 1, #GM / 4 do
                                        GY[GS] = Ga(GM, (GS - 1) * 0X4 + 1); 
                                    end;
                                    return GY; 
                                end; 
                            end)(__volt_literals[21], {
                                BW[0x52],
                                BW[0x53],
                                BW[0x54],
                                BW[0x55],
                                BW[0X56],
                                BW[0x57],
                                BW[88],
                                BW[89]
                            }, __volt_literals[22], {
                                BW[90],
                                BW[0x5b],
                                BW[0x5c],
                                BW[93],
                                BW[94],
                                BW[95],
                                BW[0X60],
                                BW[0X61]
                            });
                            local db = (function()
                                local GJ, Gl, GL, Gg, Gj, Gn = Bu[__volt_outer[132189620]], __volt_outer[982986517], __volt_outer[576048840], Bu[__volt_outer[576048840]][__volt_outer[886981028]], Bu[__volt_outer[576048840]][__volt_outer[900944342]], Bu[__volt_outer[1358548269]][__volt_outer[387843095]];
                                return function(Gs, Gc, Gt)
                                    local GO;
                                    if GJ(Gc) == Gl and Gc == Gc then
                                        GO = GA[Gc];
                                    end;
                                    if GO ~= nil then
                                        if GJ(Gs) ~= Gl then
                                            return nil;
                                        end;
                                        Gs = Gs + -12663;
                                        if GJ(GO) == Gl then
                                            if Gs ~= 0 or GO ~= Gt then
                                                return nil;
                                            end;
                                            return true;
                                        end;
                                        if GO[1] ~= Gs or GO[0x2] ~= Gt then
                                            return nil;
                                        end;
                                        if GO[4] then
                                            if GO[5] ~= aZ[Gs] then
                                                return nil;
                                            end;
                                            return GO[0X3];
                                        end;
                                        local Ge = GO[0x3];
                                        if GJ(Ge) ~= GL then
                                            return Ge;
                                        end;
                                        local GC = {};
                                        local GF = (Gc + Gt + 0xbb) % 256;
                                        for GZ = 1, #Ge do
                                            GF = (GF * 127 + 0xd6 + GZ) % 256;
                                            GC[GZ] = Gg((Gj(Ge, GZ) - GF) % 0x100); 
                                        end;
                                        return Gn(GC);
                                    end;
                                    if GJ(Gt) ~= Gl or Gt < 0 or Gt % 1 ~= 0 or Gt > BW[0x62] then
                                        return nil;
                                    end;
                                    if GJ(Gs) ~= Gl then
                                        return nil;
                                    end;
                                    Gs = Gs + -0x3177;
                                    if GJ(Gs) ~= Gl or Gs < 0 or Gs % 1 ~= 0 then
                                        return nil;
                                    end;
                                    if GJ(Gc) ~= Gl or Gc < 0X1000 or Gc > 0Xffff or Gc % 1 ~= 0 then
                                        return nil;
                                    end;
                                    local Gi = GQ(Gc);
                                    if not Gi then
                                        return nil;
                                    end;
                                    if Gs == 0 then
                                        if #Gi ~= 0x2 or not Po[__volt_outer[1257326091]](Gi, Gs, Gc, Gt, PN) then
                                            return nil;
                                        end;
                                        GA[Gc] = Gt;
                                        return true;
                                    end;
                                    if #Gi ~= 10 then
                                        return nil;
                                    end;
                                    local GR = Po[__volt_outer[1820132194]](Gi, Gs, Gc, Gt, PN);
                                    if not GR then
                                        return nil;
                                    end;
                                    local GE = Pf(aZ[Gs], GR);
                                    if GJ(GE) ~= GL then
                                        GA[Gc] = {
                                            Gs,
                                            Gt,
                                            GE
                                        };
                                    elseif #GE <= 0x400 then
                                        GA[Gc] = {
                                            Gs,
                                            Gt,
                                            GE,
                                            true,
                                            aZ[Gs]
                                        };
                                    elseif #GE <= 0X400 then
                                        local Gw = {};
                                        local dV = (Gc + Gt + 0Xbb) % 0x100;
                                        for dB = 1, #GE do
                                            dV = (dV * 127 + 0xd6 + dB) % 0X100;
                                            Gw[dB] = Gg((Gj(GE, dB) + dV) % 0x100); 
                                        end;
                                        GA[Gc] = {
                                            Gs,
                                            Gt,
                                            Gn(Gw)
                                        };
                                    end;
                                    return GE; 
                                end; 
                            end)();
                            for dp, dx in Bu[__volt_outer[1334087213]]({
                                {
                                    1,
                                    0X56
                                },
                                {
                                    1,
                                    0X38
                                },
                                {
                                    57,
                                    0X56
                                }
                            }) do
                                while dx[1] < dx[0X2] do
                                    aZ[dx[1]], aZ[dx[0X2]], dx[1], dx[2] = aZ[dx[2]], aZ[dx[1]], dx[1] + 1, dx[2] - 1; 
                                end; 
                            end;

return {decode=db,pool=aZ}
