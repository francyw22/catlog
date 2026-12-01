local Bu=_G
            local BW = {};
            do
                local Ba = "\000\000\000\000\001\000\000\255\255\255\255\000\000\000\025\181A\012\000\000\0004\249\147[\000\000\000\213\171\169)\000\000\000\186\178;l\000\000\000\240+\203O\000\000\000\226mFS\000\000\000<c\138K\000\000\000\166\018_&\000\000\000.:\180t\000\000\000q\000\129\004\000\000\000A\250Ng\000\000\000truY\000\000\000\142n\187D\000\000\000\161\229.\002\000\000\000\028\229\161\017\000\000\000\251\030\236U\000\000\000\202&\210A\000\000\000\211\172c|\000\000\000E\023\186?\000\000\000\148\249(W\000\000\000\211\230\253K\000\000\000b{\206M\000\000\000\155Rp%\000\000\000\169\230\162Y\000\000\000\005\229\134O\000\000\000\194.Q-\000\000\000\160\141\020\023\000\000\000\016\167\180&\000\000\000\230\225\189'\000\000\000\255o\140R\000\000\000YT\134\007\000\000\0002\132\201!\000\000\000y\127\254\006\000\000\000[m&c\000\000\000sL\1399\000\000\000\218\241\030\031\000\000\000\220\225*C\000\000\000V\199\196\022\000\000\000\248\253 D\000\000\000\130l\232\011\000\000\000CM-]\000\000\000(\159\148i\000\000\000e\020\143X\000\000\000\135-\247\001\000\000\000\163'n`\000\000\000\156\205<A\000\000\000\012\221\254V\000\000\000\128\228\201\018\000\000\000\160\189vP\000\000\000<\008\141?\000\000\000h\158\248\005\000\000\000\211\029%L\000\000\000\220\196\254a\000\000\000G\169\002,\000\000\000V\220\190=\000\000\000)H\220k\000\000\000\016\156\2387\000\000\0000\222.\013\000\000\000\249tIO\000\000\000\244P\135F\000\000\000k\001\1659\000\000\000\239\134r]\000\000\000\159\228\174z\000\000\000\000\000\000\004\000\000\000\000\000\000\008\000\000\000\255\255\255\127\000\000\000expa\000\000\000nd 3\000\000\0002-by\000\000\000te k\000\000\000\000\000\000\001\000\000\000\237\016cp\000\000\000\227\223\008\174\000\000\000\183\143\025\196\000\000\00010[\232\000\000\000b$\211\155\000\000\000>\001\201\210\000\000\000J\193\186\221\000\000\000\127N\140o\000\000\000U\205\216F\000\000\000\154=\143p\000\000\000\245\151\188F\000\000\000\025\028\211\022\000\000\000W\172\145\190\000\000\000~\173\154q\000\000\000\147\210w\165\000\000\000X\017$>\000\000\000\241-\221d\000\000\000\235\206n%\000\000\000\140\144\006\249\000\000\000I1T\142\000\000\000\005\188\206\220\000\000\0004\001^z\000\000\000\210\127\129}\000\000\000Y\196IA\000\000\000\255\255\255\255\255\255\031\233cy\012\000\000\000\005<\2126\000\000\000\155\144\209S\000\000\000\171:Vs\000\000\000\034\134O\027\000\000\000\000\000\000\000\000\000\016g\182,h\000\000\000\000\000\000\128\000\000\000";
                local BT = ("").byte;
                for BH = 1, #Ba, 0X7 do
                    local BP, BG, Bd, By, BI, Br, BK = BT(Ba, BH, BH + 6);
                    BW[#BW + 1] = (((((BK * 0x100 + Br) * 0x100 + BI) * 0X100 + By) * 0X100 + Bd) * 0X100 + BG) * 0x100 + BP; 
                end; 
            end;
            local BM = function(Bk)
                local BX = {};
                local Bq, Bo = 0, 1;
                for BN = 1, #Bk do
                    local Bf = (Bu["string"]["byte"](Bk, BN) - 33 - 1) * 0x5 % 0x54;
                    if Bf >= 0x2a then
                        Bq = Bq + (Bf - 42) * Bo;
                        Bo = Bo * 0X2a;
                    else
                        Bq = Bq + Bf * Bo;
                        BX[#BX + 1] = Bq % 0x2 == 0 and Bq / 2 or -(Bq + 1) / 0x2;
                        Bq, Bo = 0, 1;
                    end; 
                end;
                return BX; 
            end;
            local BY;
            do
                local Bl = (function()
                    local BS = Bu["getfenv"];
                    if Bu["type"](BS) == "function" then
                        local BQ, BJ = Bu["pcall"](function()
                            return BS(); 
                        end);
                        if BQ and Bu["type"](BJ) == "table" then
                            return BJ;
                        end;
                    end;
                    if Bu["type"](Bu["_ENV"]) == "table" then
                        return Bu["_ENV"];
                    end;
                    if Bu["type"](Bu["_G"]) == "table" then
                        return Bu["_G"];
                    end;
                    Bu["error"]("Voltfuscator: C014", 0); 
                end)();
                local BL = Bl["bit32"] or {};
                local function Bg(Bj, Bn, Bs)
                    Bj = Bj % BW[1];
                    Bn = Bn % BW[1];
                    local Bc, Bt = 0, 1;
                    while Bj > 0 or Bn > 0 do
                        local BO, Be = Bj % 0x2, Bn % 2;
                        if Bs and BO ~= Be or not Bs and BO == 1 and Be == 1 then
                            Bc = Bc + Bt;
                        end;
                        Bj = (Bj - BO) / 2;
                        Bn = (Bn - Be) / 2;
                        Bt = Bt * 0x2; 
                    end;
                    return Bc; 
                end;
                BY = {
                    lrotate = BL["lrotate"],
                    bxor = BL["bxor"] or function(BC, BF, ...)
                        local BZ = Bg(BC, BF, true);
                        for Bi = 1, Bu["select"]("#", ...) do
                            BZ = Bg(BZ, Bu["select"](Bi, ...), true); 
                        end;
                        return BZ; 
                    end,
                    band = BL["band"] or function(BR, BE, ...)
                        local Bw = Bg(BR, BE, false);
                        for bV = 1, Bu["select"]("#", ...) do
                            Bw = Bg(Bw, Bu["select"](bV, ...), false); 
                        end;
                        return Bw; 
                    end
                }; 
            end;
            local bB, bb, bp, bx;
            local bA, bU, bm, bv, bh;
            local bu, bD, bW, ba, bT, bH, bP;
            local bG, bd, by, bI, br, bK;
            local bk, bX, bq, bo, bN;
            local bf, bM, bY, bS, bQ;
            local bJ, bl, bL, bg, bj, bn, bs;
            local bc;
            local bt = 0x3034;
            while true do
                if bt == 60348 then
                    bv = function(bO)
                        for be, bC in Bu["ipairs"](bO) do
                            if Bu["type"](bC) == "table" then
                                local bF = BY["band"]((bO["_index"] or be) - 1, 0Xff);
                                for bZ = 1, #bC do
                                    bC[bZ] = BY["bxor"](bj[bC[bZ] + 1], BY["band"](bF + bZ - 1, 0Xff)); 
                                end;
                            end; 
                        end; 
                    end;
                    bt = BY["bxor"](BY["bxor"](0x2f18, BW[2]), BW[2]);
                elseif bt == 0X92af then
                    local bi = Bu["rawset"];
                    local bR, bE, bw = {}, {}, 0;
                    local function pV(pB, pb, pp, px)
                        local pA = {};
                        for pU = pp, px do
                            pA[pU - pp + 1] = pB[pb[pU]]; 
                        end;
                        return bs(pA, 1, px - pp + 1); 
                    end;
                    bq = function(pm, pv, ph, pu, pD, pW, pa, pT, ...)
                        local pH, pP, pG, pd, py = 0;
                        local pI, pr = 0, 0;
                        local pK = pv;
                        local pk, pX, pq, po, pN, pf, pz;
                        pm, pv, ph, pD, pW, pa, pk, pX, pq, po, pN, pf, pz = pK(pm, nil, true, by);
                        local pM = 1;
                        local pY = false;
                        local pS, pQ, pJ, pl;
                        pP, pG, pd, py, pS, pQ, pI, pJ = pq(pM, true);
                        pH = pM;
                        if pI then
                            pG, pd, py = pG - pJ, pd - pJ, py - pJ;
                        end;
                        pM = pM + 4;
                        pf[1] = function()
                            return pH, pP, (pG or 0) + (pl or 0), (pd or 0) + (pl or 0), (py or 0) + (pl or 0), pI, pr, pM, pY; 
                        end;
                        ph = ph or {};
                        pu = pu or {};
                        local pL = bk(pW + 0x10);
                        local pg = (pX + (pk or 0) + pW * 0x11 + pD * 0x1f) % 65521;
                        local pj = bR[pg];
                        if not pj then
                            local function pn(ps)
                                local pt = ps - 1;
                                return bn(pt / 0x10) * 0x10 + (pt * (9 + 0X2 * (pg % 8)) + pg) % 0X10 + 1; 
                            end;
                            pj = bA({}, {
                                __index = function(pO, pe)
                                    local pC = pn(pe);
                                    if pe <= 0x1000 then
                                        pO[pe] = pC;
                                    end;
                                    return pC; 
                                end
                            });
                            for pF = 0, pW + 32 do
                                pj[pF] = pn(pF); 
                            end;
                            bw = bw % 64 + 1;
                            local pZ = bE[bw];
                            if pZ then
                                bR[pZ] = nil;
                            end;
                            bE[bw] = pg;
                            bR[pg] = pj;
                        end;
                        local pi, pR, pE, pw, xV, xB, xb, xp, xx, xA, xU, xm, xv, xh, xu, xD = pj[0X9], pj[6], pj[0xe], pj[0X7], pj[1], pj[0xd], pj[26], pj[0X2a], pj[34], pj[2], pj[0X4], pj[0x19], pj[41], pj[0X21], pj[0x3], pj[10];
                        local xW;
                        local function xa(xT)
                            local xH = xW;
                            if not xH then
                                Bu["error"]("Voltfuscator: C062", 0);
                            end;
                            local xP = xH[-2];
                            if not xP then
                                xP = {};
                                bi(xH, -2, xP);
                                bA(xH, {
                                    __index = function(xG, xd)
                                        local xy = xP[xd];
                                        if xy then
                                            return xy[1];
                                        end; 
                                    end,
                                    __newindex = function(xI, xr, xK)
                                        local xk = xP[xr];
                                        if xk then
                                            xk[1] = xK;
                                        else
                                            bi(xI, xr, xK);
                                        end; 
                                    end
                                });
                            end;
                            local xX = xP[-xT];
                            if not xX then
                                local xq = xH[-1][xT];
                                xX = {
                                    xH[xq]
                                };
                                bi(xH, xq, nil);
                                xP[xq] = xX;
                                xP[-xT] = xX;
                            end;
                            return xX; 
                        end;
                        local function xo(xN)
                            local xf = pL[-2];
                            if xf then
                                for xM, xY in bN, xf do
                                    if xM <= -xN then
                                        local xS = pj[-xM];
                                        xf[xS] = nil;
                                        bi(pL, xS, xY[1]);
                                        xf[xM] = nil;
                                    end; 
                                end;
                            end; 
                        end;
                        local xQ = bM("#", ...);
                        if pD == 1 then
                            pL[xV] = ...;
                        elseif pD == 0X2 then
                            pL[xV], pL[xA] = ...;
                        elseif pD == 0X3 then
                            pL[xV], pL[xA], pL[xu] = ...;
                        elseif pD == 0X4 then
                            pL[xV], pL[xA], pL[xu], pL[xU] = ...;
                        elseif pD > 0 then
                            local xJ = {...};
                            for xl = 1, xQ < pD and xQ or pD do
                                pL[pj[xl]] = xJ[xl]; 
                            end;
                        end;
                        local xL;
                        local xg = 0;
                        if pa then
                            xL = {};
                            xg = xQ - pD;
                            if xg < 0 then
                                xg = 0;
                            end;
                            if xg > 0 then
                                local xj = {...};
                                for xn = 1, xg do
                                    xL[xn] = xj[pD + xn]; 
                                end;
                            end;
                        end;
                        local xs;
                        local xc = 0;
                        local xt = 0X77 + 137;
                        local xO = xt - 1;
                        local function xe(xC)
                            if xC >= xt then
                                return pm[xC - xO];
                            else
                                return pL[pj[xC + 1]];
                            end; 
                        end;
                        local AT = {
                            [BW[3]] = function(xF, xZ)
                                return xF + xZ; 
                            end,
                            [BW[4]] = function(xi)
                                return -xi; 
                            end,
                            [BW[0x5]] = function(xR, xE)
                                return xR and xE; 
                            end,
                            [BW[6]] = function(xw, AV)
                                return bn(xw / AV); 
                            end,
                            [BW[7]] = function(AB, Ab)
                                return AB == Ab; 
                            end,
                            [BW[0x8]] = function(Ap, Ax)
                                return bn(Ap / Ax); 
                            end,
                            [BW[0x9]] = function(AA, AU)
                                return AA * AU; 
                            end,
                            [BW[0Xa]] = function(Am)
                                return not Am; 
                            end,
                            [BW[0Xb]] = function(Av, Ah)
                                return Av < Ah; 
                            end,
                            [BW[0xc]] = function(Au, AD)
                                return Au <= AD; 
                            end,
                            [BW[0Xd]] = function(AW, Aa)
                                return AW and Aa; 
                            end
                        };
                        while true do
                            if pP < 0X80 then
                                if pP < 53 then
                                    if pP < 19 then
                                        if pP < 0X7 then
                                            if pP == 1 then
                                                do
                                                    do
                                                        local AH = -0xbe;
                                                        pM = pM + AH * 4; 
                                                    end; 
                                                end;
                                            elseif pP == 2 then
                                                pl = BW[14];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local AP = pS(pQ, 1);
                                                    pI, pG, pd, py = AP[1], AP[2] - pJ - BW[0xe], AP[0x3] - pJ - BW[0xe], AP[0X4] - pJ - BW[0xe];
                                                end;
                                                pr = 0;
                                                local AG = pS(pQ, 0x2);
                                                local Ad, Ay, AI = AG[1] - pJ - BW[15], AG[2] - pJ - BW[0Xf], AG[0X3] - pJ - BW[0Xf];
                                                do
                                                    local Ar, AK, Ak, AX, Aq, Ao, AN, Af;
                                                    do
                                                        Ar = nil;
                                                        AK = nil;
                                                        Ak = nil;
                                                        AX = nil;
                                                        Aq = nil;
                                                        Ao = nil;
                                                        AN = nil;
                                                        Af = nil; 
                                                    end;
                                                    do
                                                        Ar = pL[xD]; 
                                                    end;
                                                    do
                                                        local Az, AM = Ad - pr, Ay - pr;
                                                        Ak = pm[Az - 0xff] * pm[AM - 0xff]; 
                                                    end;
                                                    do
                                                        local AY = AI - pr;
                                                        pM = pH + 0X10;
                                                        do
                                                            local AS = {
                                                                Ak,
                                                                pm[AY - 255]
                                                            };
                                                            pS(pQ, 3, AS);
                                                            pM = AS[0X3]; 
                                                        end; 
                                                    end;
                                                    pL[xm] = Ar; 
                                                end;
                                            elseif pP == 0X4 then
                                                do
                                                    do
                                                        local AQ = -0x37;
                                                        pM = pM + AQ * 4; 
                                                    end; 
                                                end;
                                            elseif pP == 0X5 then
                                                pl = BW[0x10];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local AJ = pS(pQ, 1);
                                                    pI, pG, pd, py = AJ[1], AJ[2] - pJ - BW[0X10], AJ[0x3] - pJ - BW[0X10], AJ[4] - pJ - BW[0x10];
                                                end;
                                                pr = 0;
                                                do
                                                    local Al;
                                                    do
                                                        local AL = pd - pr;
                                                        Al = pm[AL + 1]; 
                                                    end;
                                                    do
 
                                                    end;
                                                    do
                                                        local Ag = -0x49;
                                                        pM = pH + 0xc;
                                                        pM = pM + Ag * 4; 
                                                    end;
                                                    pL[pi] = Al; 
                                                end;
                                            elseif pP == 6 then
                                                pl = BW[17];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local Aj = pS(pQ, 1);
                                                    pI, pG, pd, py = Aj[1], Aj[2] - pJ - BW[0X11], Aj[0X3] - pJ - BW[17], Aj[0x4] - pJ - BW[0X11];
                                                end;
                                                pr = 0;
                                                local An, As, Ac = pG - pr, pd - pr, py - pr;
                                            end;
                                        else
                                            if pP == 0x7 then
                                                do
                                                    do
                                                        local At = 0x4;
                                                        pM = pM + At * 4; 
                                                    end; 
                                                end;
                                            elseif pP == 0xa then
                                                do
                                                    do
                                                        local AO = -23;
                                                        pM = pM + AO * 0X4; 
                                                    end; 
                                                end;
                                            elseif pP == 0Xb then
                                                pl = BW[0X12];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local Ae = pS(pQ, 1);
                                                    pI, pG, pd, py = Ae[1], Ae[0x2] - pJ - BW[18], Ae[3] - pJ - BW[0X12], Ae[4] - pJ - BW[18];
                                                end;
                                                pr = 0;
                                                do
                                                    do
                                                        local AC = pG - pr;
                                                        do
                                                            local AF = {
                                                                pL[pi],
                                                                pm[AC - 0Xff]
                                                            };
                                                            pS(pQ, 2, AF);
                                                            pM = AF[3]; 
                                                        end; 
                                                    end; 
                                                end;
                                            elseif pP == 0Xe then
                                                do
                                                    do
                                                        local AZ = -0xc2;
                                                        pM = pM + AZ * 0x4; 
                                                    end; 
                                                end;
                                            elseif pP == 16 then
                                                do
                                                    do
                                                        local Ai = -166;
                                                        pM = pM + Ai * 4; 
                                                    end; 
                                                end;
                                            end;
                                        end;
                                    else
                                        if pP < 38 then
                                            if pP == 19 then
                                                pl = BW[0X13];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local AR = pS(pQ, 1);
                                                    pI, pG, pd, py = AR[1], AR[0x2] - pJ - BW[19], AR[0x3] - pJ - BW[0X13], AR[0x4] - pJ - BW[0X13];
                                                end;
                                                pr = 0;
                                                do
                                                    do
                                                        local AE = pd - pr;
                                                        do
                                                            local Aw = {
                                                                pL[pi],
                                                                pm[AE - 0xff]
                                                            };
                                                            pS(pQ, 2, Aw);
                                                            pM = Aw[0x3]; 
                                                        end; 
                                                    end; 
                                                end;
                                            elseif pP == 24 then
                                                pl = BW[20];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local UV = pS(pQ, 1);
                                                    pI, pG, pd, py = UV[1], UV[0x2] - pJ - BW[20], UV[0x3] - pJ - BW[0x14], UV[0X4] - pJ - BW[20];
                                                end;
                                                pr = 0;
                                                do
                                                    local UB;
                                                    do
                                                        local Ub = py - pr;
                                                        UB = pm[Ub + 1]; 
                                                    end;
                                                    do
 
                                                    end;
                                                    do
                                                        local Up = 0x7;
                                                        pM = pH + 0Xc;
                                                        pM = pM + Up * 4; 
                                                    end;
                                                    pL[pi] = UB; 
                                                end;
                                            elseif pP == 0x19 then
                                                pl = BW[0X15];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local Ux = pS(pQ, 1);
                                                    pI, pG, pd, py = Ux[1], Ux[2] - pJ - BW[21], Ux[3] - pJ - BW[0x15], Ux[4] - pJ - BW[21];
                                                end;
                                                pr = 0;
                                                do
                                                    local UA, Um, Uv, Uh, Uu, UD, UW, Ua;
                                                    do
                                                        local UT = py - pr;
                                                        do
                                                            UA = pT[pm[UT + 1]]; 
                                                        end; 
                                                    end;
                                                    do
                                                        Um = nil; 
                                                    end;
                                                    do
                                                        Uv = nil;
                                                        Uh = nil;
                                                        Uu = nil; 
                                                    end;
                                                    do
                                                        UD = pL[pE]; 
                                                    end;
                                                    do
                                                        UW = pL[xB]; 
                                                    end;
                                                    do
                                                        Ua = UD + UW; 
                                                    end;
                                                    do
 
                                                    end;
                                                    do
 
                                                    end;
                                                    do
 
                                                    end;
                                                    do
                                                        local UH = -0Xd4;
                                                        pM = pH + 0x28;
                                                        pM = pM + UH * 0x4; 
                                                    end;
                                                    pL[pR] = UA;
                                                    pL[pi] = Ua;
                                                    pL[pE] = Ua; 
                                                end;
                                            elseif pP == 28 then
                                                do
                                                    do
                                                        local UP = 62;
                                                        pM = pM + UP * 4; 
                                                    end; 
                                                end;
                                            elseif pP == 31 then
                                                do
                                                    do
                                                        local UG = -0X8a;
                                                        pM = pM + UG * 0X4; 
                                                    end; 
                                                end;
                                            end;
                                        else
                                            if pP == 0X26 then
                                                do
                                                    do
                                                        do
                                                            local Ud = {
                                                                pL[xb]
                                                            };
                                                            pS(pQ, 1, Ud);
                                                            pM = Ud[0X3]; 
                                                        end; 
                                                    end; 
                                                end;
                                            elseif pP == 0x2a then
                                                do
                                                    do
                                                        local Uy = -0x8c;
                                                        pM = pM + Uy * 0X4; 
                                                    end; 
                                                end;
                                            elseif pP == 0X2b then
                                                pl = BW[22];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local UI = pS(pQ, 1);
                                                    pI, pG, pd, py = UI[1], UI[0X2] - pJ - BW[0x16], UI[3] - pJ - BW[0x16], UI[0X4] - pJ - BW[22];
                                                end;
                                                pr = 0;
                                                local Ur, UK, Uk = py - pr, pd - pr, pG - pr;
                                                pL[pj[Ur + 1]] = UK ~= 0;
                                                if Uk ~= 0 then
                                                    pM = pM + 0x4;
                                                end;
                                            elseif pP == 0X2c then
                                                do
                                                    do
                                                        do
                                                            local UX = {
                                                                pL[xp]
                                                            };
                                                            pS(pQ, 1, UX);
                                                            pM = UX[3]; 
                                                        end; 
                                                    end; 
                                                end;
                                            elseif pP == 45 then
                                                pl = BW[0x17];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local Uq = pS(pQ, 1);
                                                    pI, pG, pd, py = Uq[1], Uq[2] - pJ - BW[23], Uq[0X3] - pJ - BW[23], Uq[0x4] - pJ - BW[0X17];
                                                end;
                                                pr = 0;
                                                do
                                                    local Uo;
                                                    do
                                                        local UN, Uf = pd - pr, py - pr;
                                                        Uo = pm[UN - 0Xff] + pm[Uf - 255]; 
                                                    end;
                                                    do
                                                        local UM = pS(pQ, 0X2)[1] - pJ - BW[24] - pr;
                                                        pM = pH + 8;
                                                        do
                                                            local UY = {
                                                                Uo,
                                                                pm[UM - 255]
                                                            };
                                                            pS(pQ, 0x3, UY);
                                                            pM = UY[0x3]; 
                                                        end; 
                                                    end; 
                                                end;
                                            end;
                                        end;
                                    end;
                                else
                                    if pP < 92 then
                                        if pP < 78 then
                                            if pP == 0x35 then
                                                pl = BW[25];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local US = pS(pQ, 1);
                                                    pI, pG, pd, py = US[1], US[2] - pJ - BW[0x19], US[0X3] - pJ - BW[0X19], US[0x4] - pJ - BW[0X19];
                                                end;
                                                pr = 0;
                                                do
                                                    do
                                                        local UQ = pG - pr;
                                                        do
                                                            local UJ = {
                                                                pL[xv],
                                                                pm[UQ - 0xff]
                                                            };
                                                            pS(pQ, 2, UJ);
                                                            pM = UJ[0X3]; 
                                                        end; 
                                                    end; 
                                                end;
                                            elseif pP == 61 then
                                                pl = BW[0X1a];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local Ul = pS(pQ, 1);
                                                    pI, pG, pd, py = Ul[1], Ul[0X2] - pJ - BW[0x1a], Ul[0x3] - pJ - BW[0x1a], Ul[0x4] - pJ - BW[26];
                                                end;
                                                pr = 0;
                                                do
                                                    do
                                                        local UL = pG - pr;
                                                        do
                                                            local Ug = {
                                                                pL[pi],
                                                                pm[UL - 255]
                                                            };
                                                            pS(pQ, 0x2, Ug);
                                                            pM = Ug[0X3]; 
                                                        end; 
                                                    end; 
                                                end;
                                            elseif pP == 0X48 then
                                                pl = BW[0x1b];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local Uj = pS(pQ, 1);
                                                    pI, pG, pd, py = Uj[1], Uj[2] - pJ - BW[27], Uj[0x3] - pJ - BW[0X1b], Uj[0X4] - pJ - BW[27];
                                                end;
                                                pr = 0;
                                                do
                                                    do
                                                        local Un = py - pr;
                                                        do
                                                            local Us = {
                                                                pL[xv],
                                                                pm[Un - 0Xff]
                                                            };
                                                            pS(pQ, 2, Us);
                                                            pM = Us[0X3]; 
                                                        end; 
                                                    end; 
                                                end;
                                            elseif pP == 73 then
                                                pl = BW[28];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local Uc = pS(pQ, 1);
                                                    pI, pG, pd, py = Uc[1], Uc[0X2] - pJ - BW[28], Uc[0X3] - pJ - BW[0x1c], Uc[0X4] - pJ - BW[0x1c];
                                                end;
                                                pr = 0;
                                                do
                                                    local Ut;
                                                    do
                                                        local UO, Ue = pG - pr, pd - pr;
                                                        Ut = pm[UO - 0Xff] + pm[Ue - 0xff]; 
                                                    end;
                                                    do
                                                        local UC = pS(pQ, 0X2)[1] - pJ - BW[0x1d] - pr;
                                                        pM = pH + 8;
                                                        do
                                                            local UF = {
                                                                Ut,
                                                                pm[UC - 0xff]
                                                            };
                                                            pS(pQ, 0x3, UF);
                                                            pM = UF[0x3]; 
                                                        end; 
                                                    end; 
                                                end;
                                            elseif pP == 0x4c then
                                                do
                                                    do
                                                        local UZ = 255;
                                                        pM = pM + UZ * 0x4; 
                                                    end; 
                                                end;
                                            end;
                                        else
                                            if pP == 78 then
                                                pl = BW[0X1e];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local Ui = pS(pQ, 1);
                                                    pI, pG, pd, py = Ui[1], Ui[0X2] - pJ - BW[0x1e], Ui[0x3] - pJ - BW[30], Ui[0x4] - pJ - BW[0X1e];
                                                end;
                                                pr = 0;
                                                do
                                                    local UR, UE, Uw, mV, mB;
                                                    do
                                                        do
                                                            local mb = pL[pR];
                                                            mb(pL[pw]); 
                                                        end; 
                                                    end;
                                                    do
                                                        local mp = pS(pQ, 0X2)[1] - pJ - BW[0X1f] - pr;
                                                        do
                                                            UR = pT[pm[mp + 1]]; 
                                                        end; 
                                                    end;
                                                    do
                                                        UE = nil; 
                                                    end;
                                                    do
                                                        Uw = nil;
                                                        mV = nil;
                                                        mB = nil; 
                                                    end;
                                                    do
                                                        mV = pL[pE]; 
                                                    end;
                                                    do
                                                        mB = pL[xB]; 
                                                    end;
                                                    do
                                                        Uw = mV + mB; 
                                                    end;
                                                    do
 
                                                    end;
                                                    do
 
                                                    end;
                                                    do
 
                                                    end;
                                                    do
                                                        local mx = -0Xc0;
                                                        pM = pH + 0x2c;
                                                        pM = pM + mx * 4; 
                                                    end;
                                                    pL[pR] = UR;
                                                    pL[pi] = Uw;
                                                    pL[pE] = Uw; 
                                                end;
                                            elseif pP == 0X54 then
                                                do
                                                    do
                                                        local mA = -0x85;
                                                        pM = pM + mA * 0X4; 
                                                    end; 
                                                end;
                                            elseif pP == 88 then
                                                pl = BW[0x20];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local mU = pS(pQ, 1);
                                                    pI, pG, pd, py = mU[1], mU[0X2] - pJ - BW[32], mU[3] - pJ - BW[32], mU[0x4] - pJ - BW[32];
                                                end;
                                                pr = 0;
                                                local mm, mv, mh = pG - pr, pd - pr, py - pr;
                                            elseif pP == 0X59 then
                                                pl = BW[0x21];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local mu = pS(pQ, 1);
                                                    pI, pG, pd, py = mu[1], mu[2] - pJ - BW[33], mu[0x3] - pJ - BW[0x21], mu[0X4] - pJ - BW[0x21];
                                                end;
                                                pr = 0;
                                                local mD = pS(pQ, 0x2);
                                                local mW, ma = mD[1] - pJ - BW[0X22], mD[2] - pJ - BW[0x22];
                                                do
                                                    local mT, mH;
                                                    do
                                                        do
                                                            local mP = pL[pR];
                                                            mP(pL[pw]); 
                                                        end; 
                                                    end;
                                                    do
                                                        local mG = mW - pr;
                                                        do
                                                            mT = pT[pm[mG + 1]]; 
                                                        end; 
                                                    end;
                                                    do
                                                        local md = ma - pr;
                                                        mH = pm[md + 1]; 
                                                    end;
                                                    do
                                                        do
                                                            local my = mT;
                                                            my(mH); 
                                                        end; 
                                                    end;
                                                    do
                                                        do
                                                            pN(pz);
                                                            return; 
                                                        end; 
                                                    end; 
                                                end;
                                            elseif pP == 90 then
                                                do
                                                    do
                                                        local mI = 0X3;
                                                        pM = pM + mI * 4; 
                                                    end; 
                                                end;
                                            end;
                                        end;
                                    else
                                        if pP < 105 then
                                            if pP == 0X5c then
                                                pl = BW[0x23];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local mr = pS(pQ, 1);
                                                    pI, pG, pd, py = mr[1], mr[2] - pJ - BW[0x23], mr[3] - pJ - BW[0x23], mr[0x4] - pJ - BW[0X23];
                                                end;
                                                pr = 0;
                                                do
                                                    local mK;
                                                    do
                                                        local mk = pd - pr;
                                                        do
                                                            mK = pT[pm[mk + 1]]; 
                                                        end; 
                                                    end;
                                                    do
                                                        local mX = pS(pQ, 0X2)[1] - pJ - BW[0x24] - pr;
                                                        pM = pH + 8;
                                                        do
                                                            local mq = {
                                                                pm[mX - 0Xff],
                                                                pL[xU]
                                                            };
                                                            pS(pQ, 0x3, mq);
                                                            pM = mq[0X3]; 
                                                        end; 
                                                    end;
                                                    pL[pR] = mK; 
                                                end;
                                            elseif pP == 0x5d then
                                                pl = BW[0x25];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local mo = pS(pQ, 1);
                                                    pI, pG, pd, py = mo[1], mo[0X2] - pJ - BW[37], mo[0X3] - pJ - BW[0X25], mo[4] - pJ - BW[0X25];
                                                end;
                                                pr = 0;
                                                do
                                                    local mN;
                                                    do
                                                        local mf = py - pr;
                                                        mN = pm[mf + 1]; 
                                                    end;
                                                    do
 
                                                    end;
                                                    do
                                                        local mz = 0x8d;
                                                        pM = pH + 0Xc;
                                                        pM = pM + mz * 0X4; 
                                                    end;
                                                    pL[pi] = mN; 
                                                end;
                                            elseif pP == 99 then
                                                do
                                                    do
                                                        local mM = 101;
                                                        pM = pM + mM * 0X4; 
                                                    end; 
                                                end;
                                            elseif pP == 103 then
                                                do
                                                    local mY, mS;
                                                    do
                                                        mY = true; 
                                                    end;
                                                    do
                                                        mS = not mY; 
                                                    end;
                                                    do
                                                        pM = pH + 0xc;
                                                        do
                                                            local mQ = {
                                                                mS
                                                            };
                                                            pS(pQ, 1, mQ);
                                                            pM = mQ[3]; 
                                                        end; 
                                                    end; 
                                                end;
                                            elseif pP == 0x68 then
                                                pl = BW[0X26];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local mJ = pS(pQ, 1);
                                                    pI, pG, pd, py = mJ[1], mJ[2] - pJ - BW[38], mJ[3] - pJ - BW[0x26], mJ[0X4] - pJ - BW[38];
                                                end;
                                                pr = 0;
                                                local ml, mL, mg = pd - pr, pG - pr, py - pr;
                                                pM = pM + mL * 4;
                                            end;
                                        else
                                            if pP == 0x69 then
                                                pl = BW[39];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local mj = pS(pQ, 1);
                                                    pI, pG, pd, py = mj[1], mj[0X2] - pJ - BW[0x27], mj[0X3] - pJ - BW[39], mj[0x4] - pJ - BW[39];
                                                end;
                                                pr = 0;
                                                local mn, ms, mc = pG - pr, py - pr, pd - pr;
                                                pL[pj[mn + 1]] = pm[ms + 1];
                                            elseif pP == 0x6d then
                                                pl = BW[0X28];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local mt = pS(pQ, 1);
                                                    pI, pG, pd, py = mt[1], mt[0x2] - pJ - BW[40], mt[0X3] - pJ - BW[0X28], mt[0X4] - pJ - BW[0X28];
                                                end;
                                                pr = 0;
                                                do
                                                    do
                                                        local mO = pd - pr;
                                                        do
                                                            local me = {
                                                                pL[xm],
                                                                pm[mO - 0xff]
                                                            };
                                                            pS(pQ, 2, me);
                                                            pM = me[0X3]; 
                                                        end; 
                                                    end; 
                                                end;
                                            elseif pP == 115 then
                                                pl = BW[41];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local mC = pS(pQ, 1);
                                                    pI, pG, pd, py = mC[1], mC[2] - pJ - BW[0x29], mC[0X3] - pJ - BW[0x29], mC[4] - pJ - BW[41];
                                                end;
                                                pr = 0;
                                                do
                                                    local mF;
                                                    do
                                                        local mZ, mi = pG - pr, pd - pr;
                                                        mF = pm[mZ - 0Xff] + pm[mi - 0xff]; 
                                                    end;
                                                    do
                                                        local mR = pS(pQ, 2)[1] - pJ - BW[0X2a] - pr;
                                                        pM = pH + 0x8;
                                                        do
                                                            local mE = {
                                                                mF,
                                                                pm[mR - 255]
                                                            };
                                                            pS(pQ, 0x3, mE);
                                                            pM = mE[0x3]; 
                                                        end; 
                                                    end; 
                                                end;
                                            elseif pP == 0X75 then
                                                pl = BW[43];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local mw = pS(pQ, 1);
                                                    pI, pG, pd, py = mw[1], mw[0X2] - pJ - BW[0X2b], mw[3] - pJ - BW[0x2b], mw[4] - pJ - BW[0X2b];
                                                end;
                                                pr = 0;
                                                do
                                                    local vV;
                                                    do
                                                        local vB = pd - pr;
                                                        vV = pm[vB + 1]; 
                                                    end;
                                                    do
 
                                                    end;
                                                    do
                                                        local vb = -0x9;
                                                        pM = pH + 0Xc;
                                                        pM = pM + vb * 0X4; 
                                                    end;
                                                    pL[pi] = vV; 
                                                end;
                                            elseif pP == 0X7c then
                                                do
                                                    do
                                                        local vp = 0x71;
                                                        pM = pM + vp * 4; 
                                                    end; 
                                                end;
                                            elseif pP == 126 then
                                                do
                                                    do
                                                        local vx = 77;
                                                        pM = pM + vx * 0X4; 
                                                    end; 
                                                end;
                                            end;
                                        end;
                                    end;
                                end;
                            else
                                if pP < 0Xc6 then
                                    if pP < 158 then
                                        if pP < 0X8c then
                                            if pP == 0X80 then
                                                do
                                                    do
                                                        do
                                                            local vA = {
                                                                pL[xb]
                                                            };
                                                            pS(pQ, 1, vA);
                                                            pM = vA[3]; 
                                                        end; 
                                                    end; 
                                                end;
                                            elseif pP == 129 then
                                                do
                                                    do
                                                        local vU = -0X5a;
                                                        pM = pM + vU * 4; 
                                                    end; 
                                                end;
                                            elseif pP == 130 then
                                                pl = BW[44];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local vm = pS(pQ, 1);
                                                    pI, pG, pd, py = vm[1], vm[2] - pJ - BW[44], vm[3] - pJ - BW[44], vm[4] - pJ - BW[0x2c];
                                                end;
                                                pr = 0;
                                                do
                                                    local vv;
                                                    do
                                                        do
                                                            local vh = pL[pR];
                                                            vh(pL[pw]); 
                                                        end; 
                                                    end;
                                                    do
                                                        local vu = pS(pQ, 0x2)[1] - pJ - BW[0X2d] - pr;
                                                        vv = pm[vu + 1]; 
                                                    end;
                                                    do
                                                        pM = pH + 0Xc;
                                                        do
                                                            local vD = {
                                                                vv
                                                            };
                                                            pS(pQ, 3, vD);
                                                            pM = vD[0X3]; 
                                                        end; 
                                                    end;
                                                    pL[xU] = vv; 
                                                end;
                                            elseif pP == 0x83 then
                                                pl = BW[0X2e];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local vW = pS(pQ, 1);
                                                    pI, pG, pd, py = vW[1], vW[2] - pJ - BW[0x2e], vW[3] - pJ - BW[0X2e], vW[0x4] - pJ - BW[0x2e];
                                                end;
                                                pr = 0;
                                                local va = pS(pQ, 0X2);
                                                local vT, vH, vP, vG = va[1] - pJ - BW[0x2f], va[0X2] - pJ - BW[0x2f], va[3] - pJ - BW[47], va[4] - pJ - BW[0x2f];
                                                local vd = pS(pQ, 0x3);
                                                local vy = vd[1] - pJ - BW[47];
                                                do
                                                    local vI, vr, vK, vk, vX, vq, vo, vN, vf, vM, vY, vS, vQ;
                                                    do
                                                        do
                                                            local vJ = pL[pR];
                                                            vJ(pL[pw]); 
                                                        end; 
                                                    end;
                                                    do
                                                        local vl = vT - pr;
                                                        do
                                                            vI = pT[pm[vl + 1]]; 
                                                        end; 
                                                    end;
                                                    do
                                                        vr = nil; 
                                                    end;
                                                    do
                                                        local vL = vH - pr;
                                                        vK = pm[vL + 1]; 
                                                    end;
                                                    do
                                                        do
                                                            vk = -vK; 
                                                        end; 
                                                    end;
                                                    do
                                                        vX = nil;
                                                        vq = nil;
                                                        vo = nil;
                                                        vN = nil;
                                                        vf = nil;
                                                        vM = nil;
                                                        vY = nil;
                                                        vS = nil; 
                                                    end;
                                                    do
 
                                                    end;
                                                    do
                                                        local vg, vj = vP - pr, vG - pr;
                                                        vQ = pm[vg - 0Xff] * pm[vj - 0Xff]; 
                                                    end;
                                                    do
                                                        local vn = vy - pr;
                                                        pM = pH + 0x24;
                                                        do
                                                            local vs = {
                                                                vQ,
                                                                pm[vn - 255]
                                                            };
                                                            pS(pQ, 0X4, vs);
                                                            pM = vs[3]; 
                                                        end; 
                                                    end;
                                                    pL[pR] = vI;
                                                    pL[xh] = vk; 
                                                end;
                                            elseif pP == 134 then
                                                pl = BW[0X30];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local vc = pS(pQ, 1);
                                                    pI, pG, pd, py = vc[1], vc[0X2] - pJ - BW[0x30], vc[3] - pJ - BW[0X30], vc[4] - pJ - BW[0X30];
                                                end;
                                                pr = 0;
                                                do
                                                    local vt, vO;
                                                    do
                                                        local ve = pd - pr;
                                                        do
                                                            vt = pT[pm[ve + 1]]; 
                                                        end; 
                                                    end;
                                                    do
                                                        local vC = pS(pQ, 2)[1] - pJ - BW[49] - pr;
                                                        vO = pm[vC + 1]; 
                                                    end;
                                                    do
                                                        do
                                                            local vF = vt;
                                                            vF(vO); 
                                                        end; 
                                                    end;
                                                    do
                                                        local vZ = -0xe;
                                                        pM = pH + 16;
                                                        pM = pM + vZ * 4; 
                                                    end; 
                                                end;
                                            end;
                                        else
                                            if pP == 140 then
                                                pl = BW[50];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local vi = pS(pQ, 1);
                                                    pI, pG, pd, py = vi[1], vi[0x2] - pJ - BW[0x32], vi[3] - pJ - BW[0X32], vi[0X4] - pJ - BW[0x32];
                                                end;
                                                pr = 0;
                                                do
                                                    local vR;
                                                    do
                                                        local vE = py - pr;
                                                        vR = pm[vE + 1]; 
                                                    end;
                                                    do
 
                                                    end;
                                                    do
                                                        local vw = 0X14;
                                                        pM = pH + 12;
                                                        pM = pM + vw * 0x4; 
                                                    end;
                                                    pL[pi] = vR; 
                                                end;
                                            elseif pP == 148 then
                                                pl = BW[0X33];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local hV = pS(pQ, 1);
                                                    pI, pG, pd, py = hV[1], hV[2] - pJ - BW[0x33], hV[3] - pJ - BW[51], hV[4] - pJ - BW[51];
                                                end;
                                                pr = 0;
                                                do
                                                    do
                                                        local hB = py - pr;
                                                        do
                                                            local hb = {
                                                                pL[xh],
                                                                pm[hB - 0Xff]
                                                            };
                                                            pS(pQ, 0X2, hb);
                                                            pM = hb[0X3]; 
                                                        end; 
                                                    end; 
                                                end;
                                            elseif pP == 149 then
                                                pl = BW[52];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local hp = pS(pQ, 1);
                                                    pI, pG, pd, py = hp[1], hp[0x2] - pJ - BW[0X34], hp[0x3] - pJ - BW[52], hp[4] - pJ - BW[52];
                                                end;
                                                pr = 0;
                                                do
                                                    local hx;
                                                    do
                                                        local hA = pG - pr;
                                                        hx = pm[hA + 1]; 
                                                    end;
                                                    do
 
                                                    end;
                                                    do
                                                        local hU = -146;
                                                        pM = pH + 12;
                                                        pM = pM + hU * 0x4; 
                                                    end;
                                                    pL[pi] = hx; 
                                                end;
                                            elseif pP == 0x98 then
                                                pl = BW[0X35];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local hm = pS(pQ, 1);
                                                    pI, pG, pd, py = hm[1], hm[0X2] - pJ - BW[0X35], hm[3] - pJ - BW[0x35], hm[4] - pJ - BW[53];
                                                end;
                                                pr = 0;
                                                do
                                                    local hv, hh, hu, hD, hW, ha;
                                                    do
                                                        do
                                                            local hT = pL[pR];
                                                            hT(pL[pw]); 
                                                        end; 
                                                    end;
                                                    do
                                                        local hH = pS(pQ, 0X2)[1] - pJ - BW[0x36] - pr;
                                                        do
                                                            hv = pT[pm[hH + 1]]; 
                                                        end; 
                                                    end;
                                                    do
                                                        hh = nil; 
                                                    end;
                                                    do
                                                        hu = nil; 
                                                    end;
                                                    do
                                                        hD = nil;
                                                        hW = nil;
                                                        ha = nil; 
                                                    end;
                                                    do
                                                        hW = pL[pE]; 
                                                    end;
                                                    do
                                                        ha = pL[xB]; 
                                                    end;
                                                    do
                                                        hD = hW + ha; 
                                                    end;
                                                    do
 
                                                    end;
                                                    do
 
                                                    end;
                                                    do
 
                                                    end;
                                                    do
                                                        local hP = -0x68;
                                                        pM = pH + 0X30;
                                                        pM = pM + hP * 0x4; 
                                                    end;
                                                    pL[pR] = hv;
                                                    pL[xD] = hD; 
                                                end;
                                            elseif pP == 0x99 then
                                                do
                                                    do
                                                        local hG = 0X45;
                                                        pM = pM + hG * 0x4; 
                                                    end; 
                                                end;
                                            end;
                                        end;
                                    else
                                        if pP < 168 then
                                            if pP == 0x9e then
                                                pl = BW[0X37];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local hd = pS(pQ, 1);
                                                    pI, pG, pd, py = hd[1], hd[0x2] - pJ - BW[55], hd[0x3] - pJ - BW[0X37], hd[4] - pJ - BW[0X37];
                                                end;
                                                pr = 0;
                                                do
                                                    do
                                                        local hy = py - pr;
                                                        do
                                                            local hI = {
                                                                pL[pi],
                                                                pm[hy - 0xff]
                                                            };
                                                            pS(pQ, 2, hI);
                                                            pM = hI[3]; 
                                                        end; 
                                                    end; 
                                                end;
                                            elseif pP == 159 then
                                                do
                                                    do
                                                        do
                                                            local hr = {
                                                                pL[xx]
                                                            };
                                                            pS(pQ, 1, hr);
                                                            pM = hr[0x3]; 
                                                        end; 
                                                    end; 
                                                end;
                                            elseif pP == 0Xa0 then
                                                pl = BW[0x38];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local hK = pS(pQ, 1);
                                                    pI, pG, pd, py = hK[1], hK[0X2] - pJ - BW[56], hK[0x3] - pJ - BW[56], hK[0X4] - pJ - BW[0x38];
                                                end;
                                                pr = 0;
                                                do
                                                    do
                                                        local hk = pG - pr;
                                                        do
                                                            local hX = {
                                                                pL[xh],
                                                                pm[hk - 0xff]
                                                            };
                                                            pS(pQ, 0x2, hX);
                                                            pM = hX[0X3]; 
                                                        end; 
                                                    end; 
                                                end;
                                            elseif pP == 0Xa3 then
                                                pl = BW[57];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local hq = pS(pQ, 1);
                                                    pI, pG, pd, py = hq[1], hq[2] - pJ - BW[57], hq[0X3] - pJ - BW[57], hq[0X4] - pJ - BW[0x39];
                                                end;
                                                pr = 0;
                                                do
                                                    local ho;
                                                    do
                                                        local hN = pd - pr;
                                                        ho = pm[hN + 1]; 
                                                    end;
                                                    do
 
                                                    end;
                                                    do
                                                        local hf = -0x62;
                                                        pM = pH + 0Xc;
                                                        pM = pM + hf * 0X4; 
                                                    end;
                                                    pL[pi] = ho; 
                                                end;
                                            elseif pP == 0xa6 then
                                                do
                                                    do
                                                        local hz = 68;
                                                        pM = pM + hz * 0X4; 
                                                    end; 
                                                end;
                                            end;
                                        else
                                            if pP == 0xa8 then
                                                pl = BW[58];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local hM = pS(pQ, 1);
                                                    pI, pG, pd, py = hM[1], hM[2] - pJ - BW[58], hM[3] - pJ - BW[58], hM[4] - pJ - BW[0X3a];
                                                end;
                                                pr = 0;
                                                do
                                                    local hY;
                                                    do
                                                        local hS = pd - pr;
                                                        hY = pm[hS + 1]; 
                                                    end;
                                                    do
 
                                                    end;
                                                    do
                                                        local hQ = -133;
                                                        pM = pH + 0Xc;
                                                        pM = pM + hQ * 4; 
                                                    end;
                                                    pL[pi] = hY; 
                                                end;
                                            elseif pP == 173 then
                                                pl = BW[59];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local hJ = pS(pQ, 1);
                                                    pI, pG, pd, py = hJ[1], hJ[0x2] - pJ - BW[0X3b], hJ[3] - pJ - BW[59], hJ[4] - pJ - BW[0x3b];
                                                end;
                                                pr = 0;
                                                do
                                                    do
                                                        local hl = py - pr;
                                                        do
                                                            local hL = {
                                                                pL[pi],
                                                                pm[hl - 0Xff]
                                                            };
                                                            pS(pQ, 0x2, hL);
                                                            pM = hL[3]; 
                                                        end; 
                                                    end; 
                                                end;
                                            elseif pP == 181 then
                                                do
                                                    do
                                                        local hg = -0Xba;
                                                        pM = pM + hg * 0X4; 
                                                    end; 
                                                end;
                                            elseif pP == 0Xbc then
                                                do
                                                    do
                                                        local hj = -0X86;
                                                        pM = pM + hj * 4; 
                                                    end; 
                                                end;
                                            elseif pP == 192 then
                                                do
                                                    do
                                                        local hn = 143;
                                                        pM = pM + hn * 0X4; 
                                                    end; 
                                                end;
                                            end;
                                        end;
                                    end;
                                else
                                    if pP < 222 then
                                        if pP < 212 then
                                            if pP == 198 then
                                                do
                                                    do
                                                        do
                                                            local hs = {
                                                                pL[xb]
                                                            };
                                                            pS(pQ, 1, hs);
                                                            pM = hs[3]; 
                                                        end; 
                                                    end; 
                                                end;
                                            elseif pP == 0Xc7 then
                                                pl = BW[60];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local hc = pS(pQ, 1);
                                                    pI, pG, pd, py = hc[1], hc[0X2] - pJ - BW[0x3c], hc[0X3] - pJ - BW[0X3c], hc[0x4] - pJ - BW[0X3c];
                                                end;
                                                pr = 0;
                                                do
                                                    local ht;
                                                    do
                                                        local hO = pd - pr;
                                                        ht = pm[hO + 1]; 
                                                    end;
                                                    do
 
                                                    end;
                                                    do
                                                        local he = 0x5a;
                                                        pM = pH + 12;
                                                        pM = pM + he * 0X4; 
                                                    end;
                                                    pL[pi] = ht; 
                                                end;
                                            elseif pP == 0Xc8 then
                                                pl = BW[61];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local hC = pS(pQ, 1);
                                                    pI, pG, pd, py = hC[1], hC[2] - pJ - BW[61], hC[0X3] - pJ - BW[61], hC[4] - pJ - BW[61];
                                                end;
                                                pr = 0;
                                                local hF = pS(pQ, 0x2);
                                                local hZ, hi = hF[1] - pJ - BW[0X3e], hF[0X2] - pJ - BW[0X3e];
                                                do
                                                    local hR, hE, hw, uV, uB, ub, up, ux, uA;
                                                    do
                                                        hR = nil; 
                                                    end;
                                                    do
                                                        hE = nil; 
                                                    end;
                                                    do
                                                        hw = nil; 
                                                    end;
                                                    do
                                                        local uU = hZ - pr;
                                                        uV = pm[uU + 1]; 
                                                    end;
                                                    do
                                                        uB = nil;
                                                        ub = nil;
                                                        up = nil; 
                                                    end;
                                                    do
 
                                                    end;
                                                    do
                                                        local um = hi - pr;
                                                        ub = pm[um + 1]; 
                                                    end;
                                                    do
                                                        ux = nil; 
                                                    end;
                                                    do
                                                        uA = nil; 
                                                    end;
                                                    do
                                                        local uv = 0x6b;
                                                        pM = pH + 0x28;
                                                        pM = pM + uv * 0x4; 
                                                    end;
                                                    pL[pE] = ub;
                                                    pL[xB] = uV; 
                                                end;
                                            elseif pP == 0Xcc then
                                                do
                                                    do
                                                        do
                                                            local uh = {
                                                                pL[xp]
                                                            };
                                                            pS(pQ, 1, uh);
                                                            pM = uh[0x3]; 
                                                        end; 
                                                    end; 
                                                end;
                                            elseif pP == 0Xd0 then
                                                do
                                                    do
                                                        local uu = -25;
                                                        pM = pM + uu * 0x4; 
                                                    end; 
                                                end;
                                            end;
                                        else
                                            if pP == 212 then
                                                do
                                                    do
                                                        do
                                                            local uD = {
                                                                pL[xx]
                                                            };
                                                            pS(pQ, 1, uD);
                                                            pM = uD[3]; 
                                                        end; 
                                                    end; 
                                                end;
                                            elseif pP == 0xd6 then
                                                do
                                                    do
                                                        local uW = 144;
                                                        pM = pM + uW * 0X4; 
                                                    end; 
                                                end;
                                            elseif pP == 0xd8 then
                                                do
                                                    do
                                                        local ua = 0x60;
                                                        pM = pM + ua * 0x4; 
                                                    end; 
                                                end;
                                            elseif pP == 0xdc then
                                                do
                                                    do
                                                        do
                                                            local uT = {
                                                                pL[xx]
                                                            };
                                                            pS(pQ, 1, uT);
                                                            pM = uT[0x3]; 
                                                        end; 
                                                    end; 
                                                end;
                                            elseif pP == 0xdd then
                                                do
                                                    do
                                                        local uH = 125;
                                                        pM = pM + uH * 4; 
                                                    end; 
                                                end;
                                            end;
                                        end;
                                    else
                                        if pP < 0Xf5 then
                                            if pP == 0xde then
                                                do
                                                    do
                                                        do
                                                            local uP = {
                                                                pL[xp]
                                                            };
                                                            pS(pQ, 1, uP);
                                                            pM = uP[3]; 
                                                        end; 
                                                    end; 
                                                end;
                                            elseif pP == 223 then
                                                do
                                                    do
                                                        local uG = 257;
                                                        pM = pM + uG * 0x4; 
                                                    end; 
                                                end;
                                            elseif pP == 0xe1 then
                                                do
                                                    do
                                                        do
                                                            local ud = {
                                                                pL[xp]
                                                            };
                                                            pS(pQ, 1, ud);
                                                            pM = ud[0X3]; 
                                                        end; 
                                                    end; 
                                                end;
                                            elseif pP == 231 then
                                                do
                                                    do
                                                        do
                                                            local uy = {
                                                                pL[xx]
                                                            };
                                                            pS(pQ, 1, uy);
                                                            pM = uy[0X3]; 
                                                        end; 
                                                    end; 
                                                end;
                                            elseif pP == 0xe8 then
                                                do
                                                    do
                                                        local uI = -0x44;
                                                        pM = pM + uI * 4; 
                                                    end; 
                                                end;
                                            end;
                                        else
                                            if pP == 245 then
                                                do
                                                    do
                                                        local ur = -0Xb3;
                                                        pM = pM + ur * 0x4; 
                                                    end; 
                                                end;
                                            elseif pP == 248 then
                                                do
                                                    do
                                                        local uK = -91;
                                                        pM = pM + uK * 0X4; 
                                                    end; 
                                                end;
                                            elseif pP == 0xfc then
                                                do
                                                    do
                                                        local uk = -0X5c;
                                                        pM = pM + uk * 0X4; 
                                                    end; 
                                                end;
                                            elseif pP == 0xfd then
                                                pl = BW[0X3f];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local uX = pS(pQ, 1);
                                                    pI, pG, pd, py = uX[1], uX[2] - pJ - BW[0x3f], uX[0X3] - pJ - BW[63], uX[0x4] - pJ - BW[63];
                                                end;
                                                pr = 0;
                                                local uq = pS(pQ, 2);
                                                local uo, uN, uf, uM = uq[1] - pJ - BW[0x40], uq[2] - pJ - BW[64], uq[3] - pJ - BW[0X40], uq[0x4] - pJ - BW[0X40];
                                                local uY = pS(pQ, 0x3);
                                                local uS = uY[1] - pJ - BW[0x40];
                                                do
                                                    local uQ, uJ, ul, uL, ug, uj, un, us, uc, ut, uO, ue;
                                                    do
                                                        do
                                                            local uC = pL[pR];
                                                            uC(pL[pw]); 
                                                        end; 
                                                    end;
                                                    do
                                                        local uF = uo - pr;
                                                        do
                                                            uQ = pT[pm[uF + 1]]; 
                                                        end; 
                                                    end;
                                                    do
                                                        uJ = nil; 
                                                    end;
                                                    do
                                                        local uZ = uN - pr;
                                                        ul = pm[uZ + 1]; 
                                                    end;
                                                    do
                                                        uL = nil;
                                                        ug = nil;
                                                        uj = nil;
                                                        un = nil;
                                                        us = nil;
                                                        uc = nil;
                                                        ut = nil;
                                                        uO = nil; 
                                                    end;
                                                    do
 
                                                    end;
                                                    do
                                                        local ui, uR = uf - pr, uM - pr;
                                                        ue = pm[ui - 0xff] * pm[uR - 0xff]; 
                                                    end;
                                                    do
                                                        local uE = uS - pr;
                                                        pM = pH + 0x20;
                                                        do
                                                            local uw = {
                                                                ue,
                                                                pm[uE - 0xff]
                                                            };
                                                            pS(pQ, 0x4, uw);
                                                            pM = uw[0X3]; 
                                                        end; 
                                                    end;
                                                    pL[pR] = uQ;
                                                    pL[xv] = ul; 
                                                end;
                                            elseif pP == 254 then
                                                pl = BW[65];
                                                if pI then
                                                    pG, pd, py = pG - pl, pd - pl, py - pl;
                                                end;
                                                if not pI then
                                                    local DV = pS(pQ, 1);
                                                    pI, pG, pd, py = DV[1], DV[2] - pJ - BW[65], DV[3] - pJ - BW[0X41], DV[0x4] - pJ - BW[0x41];
                                                end;
                                                pr = 0;
                                                do
                                                    do
                                                        local DB = py - pr;
                                                        do
                                                            local Db = {
                                                                pL[xm],
                                                                pm[DB - 255]
                                                            };
                                                            pS(pQ, 0X2, Db);
                                                            pM = Db[0x3]; 
                                                        end; 
                                                    end; 
                                                end;
                                            elseif pP == 0xff then
                                                do
                                                    do
                                                        do
                                                            local Dp = {
                                                                pL[xb]
                                                            };
                                                            pS(pQ, 1, Dp);
                                                            pM = Dp[0X3]; 
                                                        end; 
                                                    end; 
                                                end;
                                            end;
                                        end;
                                    end;
                                end;
                            end;
                            if pM > po then
                                break;
                            end;
                            pY = true;
                            pP, pG, pd, py, pS, pQ, pI, pJ = pq(pM, true);
                            if pI then
                                pG, pd, py = pG - pJ, pd - pJ, py - pJ;
                            end;
                            pY = false;
                            pH = pM;
                            pM = pM + 0x4; 
                        end;
                        pN(pz); 
                    end;
                    bt = BY["bxor"](BY["bxor"](0xebbc, BW[0x2]), BW[0X2]);
                elseif bt == 0Xa4ef then
                    bg = BM(".DtDT4rEXLf`UdUbgnD.3.fNEPf,ET3`4BE0V04@fR5^F<50U@#.$^U.Vn5<$2#nV`f^$,$tgt$pV2$bfnE>g05pg>fn#:RE`V@4&@E>5L$t#dVr3<g25TVZ.4n4");
                    bt = BY["bxor"](BY["bxor"](0x6eec, 0Xfc97), 6362);
                elseif bt == 0x8a3 then
                    by = {};
                    bt = BY["bxor"](BY["bxor"](30753, 52338), 52338);
                elseif bt == 0X7179 then
                    bj = {};
                    local Dx = {
                        bX,
                        bg,
                        bY,
                        bT
                    };
                    for DA = 0, 255 do
                        local DU = DA >= 0xc0 and 4 or DA >= 0x80 and 0X3 or DA >= 64 and 0x2 or 1;
                        bj[DA + 1] = Dx[DU][DA - (DU - 1) * 64 + 1]; 
                    end;
                    bt = 0x5ec3;
                elseif bt == 0xe956 then
                    local Dm = {};
                    for Dv = 0, 86 do
                        Dm[Dv + 1] = BY["bxor"](Dv * 0Xe3 + 0xb4, BY["band"](Dv, 255)); 
                    end;
                    bt = 0xae7 + 0X1979;
                elseif bt == 0x4f47 then
                    bH = function(Dh)
                        for Du, DD in Bu["ipairs"](Dh) do
                            if Bu["type"](DD) == "table" then
                                local DW = BY["band"]((Dh["_index"] or Du) - 1, 0xff);
                                for Da = 1, #DD do
                                    DD[Da] = BY["bxor"](DD[Da], ((Da - 1) * 0Xdf + 0xc6 + DW) % 0Xfb); 
                                end;
                            end; 
                        end; 
                    end;
                    bt = BY["bxor"](BY["bxor"](0x8a3, BW[2]), BW[0x2]);
                elseif bt == 0x7821 then
                    bS = function(DT)
                        for DH, DP in Bu["ipairs"](DT) do
                            if Bu["type"](DP) == "table" then
                                if #DP > 0X100 then
                                    local DG = {};
                                    for Dd = 1, #DP do
                                        DG[Dd] = Bu["string"]["char"](DP[Dd]); 
                                    end;
                                    DT[DH] = Bu["table"]["concat"](DG);
                                else
                                    local Dy = "";
                                    for DI = 1, #DP do
                                        Dy = Dy .. Bu["string"]["char"](DP[DI]); 
                                    end;
                                    DT[DH] = Dy;
                                end;
                            end; 
                        end; 
                    end;
                    bt = 0Xee7f;
                elseif bt == 15517 then
                    local Dr = BY["bxor"](0X6b, BY["band"](0X6b, 187));
                    local DK = BY["band"](107, BY["bxor"](187, BW[2]));
                    if Dr ~= DK then
                        for Dk = 1, 3 do
                            Dr = BY["bxor"](Dr, BY["band"](Dr, 0X1550)); 
                        end;
                    end;
                    bt = BY["bxor"](BY["bxor"](0Xdf, 0X8a82), 0X3864);
                elseif bt == 0x65f1 then
                    do
                        local DX = ba({
                            101,
                            0Xe7,
                            102,
                            0Xe2,
                            118,
                            240,
                            0X71,
                            0xeb,
                            0x6f,
                            231
                        });
                        if not bp[DX] then
                            bp[DX] = bp[ba({
                                101,
                                0Xe7,
                                102,
                                226
                            })];
                        end; 
                    end;
                    bt = 0X1a53 + 0X5768;
                elseif bt == 13066 then
                    ba = function(Dq)
                        local Do = "";
                        for DN = 1, #Dq do
                            Do = Do .. Bu["string"]["char"](bm(Dq[DN], bo(9 + (DN - 1) * 0X7f, 0Xff))); 
                        end;
                        return Do; 
                    end;
                    bt = 61042;
                elseif bt == 0x2f18 then
                    bp = bA({}, {
                        [ba({
                            0x56,
                            0Xd7,
                            0X6e,
                            0xe8,
                            0X61,
                            0xe1,
                            0X7b
                        })] = bf,
                        [ba({
                            0x56,
                            0Xd7,
                            105,
                            227,
                            0X72,
                            0Xed,
                            0X6d,
                            230,
                            0X64,
                            0Xf8
                        })] = bf
                    });
                    bt = BY["bxor"](BY["bxor"](0X9471, BW[2]), BW[0X2]);
                elseif bt == 8704 then
                    bP = function(Df, DM, DY, DS, DQ, DJ, Dl, DL)
                        local WT, WH = (function()
                            local Dg, Dj, Dn = Bu["string"]["byte"], Bu["string"]["char"], Bu["table"]["concat"];
                            local Ds, Dc, Dt, DO = Bu["math"]["floor"], Bu["math"]["abs"], Bu["math"]["frexp"], Bu["math"]["ldexp"];
                            local De = Bu["type"];
                            local function DC(DF, DZ)
                                local Di, DR = 0, nil;
                                local DE = De(DF);
                                if DE == "string" then
                                    Di = 0x3;
                                    local Dw = {};
                                    for WV = 1, #DF do
                                        Dw[WV] = Dj((Dg(DF, WV) + DZ + WV * 0x11) % 0x100); 
                                    end;
                                    DR = Dn(Dw);
                                elseif DE == "number" then
                                    if DF ~= DF then
                                        Di = 0X6;
                                    elseif DF == 1 / 0 then
                                        Di = 4;
                                    elseif DF == -1 / 0 then
                                        Di = 5;
                                    elseif DF == 0 then
                                        Di = 1 / DF < 0 and 0x7 or 8;
                                        DR = {
                                            DZ % BW[66],
                                            DZ % BW[67],
                                            DZ
                                        };
                                    elseif Dc(DF) <= BW[0X44] and DF % 1 == 0 then
                                        Di = 0X9;
                                        DR = DF + DZ;
                                    else
                                        Di = 8;
                                        local WB, Wb = Dt(Dc(DF));
                                        local Wp = WB * 9007199254740992;
                                        DR = {
                                            (Wp % BW[66] + DZ) % BW[0X42],
                                            (Ds(Wp / BW[66]) + DZ) % BW[0X43],
                                            Wb * 0X2 + (DF < 0 and 1 or 0) + DZ
                                        };
                                    end;
                                elseif DE == "boolean" then
                                    Di = DF and 0x2 or 1;
                                end;
                                return {
                                    Di + DZ,
                                    DR
                                }; 
                            end;
                            local function Wx(WA, WU)
                                local Wm, Wv = WA[1] - WU, WA[2];
                                if Wm == 0X9 then
                                    return Wv - WU;
                                elseif Wm == 3 then
                                    if #Wv == 1 then
                                        return Dj((Dg(Wv) - WU - 0x11) % 0X100);
                                    end;
                                    local Wh = {};
                                    for Wu = 1, #Wv do
                                        Wh[Wu] = Dj((Dg(Wv, Wu) - WU - Wu * 0x11) % 256); 
                                    end;
                                    return Dn(Wh);
                                elseif Wm == 8 then
                                    local WD = (Wv[1] - WU) % BW[0x42] + (Wv[0x2] - WU) % BW[67] * BW[0x42];
                                    local WW = Wv[0x3] - WU;
                                    local Wa = DO(WD / 9007199254740992, Ds(WW / 2));
                                    return WW % 2 == 1 and -Wa or Wa;
                                elseif Wm == 1 then
                                    return false;
                                elseif Wm == 0X2 then
                                    return true;
                                elseif Wm == 4 then
                                    return 1 / 0;
                                elseif Wm == 5 then
                                    return -1 / 0;
                                elseif Wm == 6 then
                                    return 0 / 0;
                                elseif Wm == 0X7 then
                                    return -1 / (1 / 0);
                                end; 
                            end;
                            return DC, Wx; 
                        end)();
                        local WP, WG, Wd = {}, {}, 0;
                        return bA({}, {
                            __index = function(Wy, WI)
                                if not DJ[1] then
                                    WP = {};
                                    return DJ[0x2]("Voltfuscator: C004", 0);
                                end;
                                local Wr, WK, Wk, WX, Wq, Wo, WN, Wf, WM = DQ();
                                if DL and (DL[1] ~= Wo or DL[2] == nil or WM ~= false) then
                                    WP = {};
                                    return DJ[2]("Voltfuscator: C018", 0);
                                end;
                                local WY = WP[WI];
                                if WY then
                                    local WS = WY[4];
                                    local WQ = WY[0x5];
                                    if WQ[1] - WS == Wr and WQ[0X2] - WS == WK and WQ[3] - WS == Wk and WQ[4] - WS == WX and WQ[0x5] - WS == Wq and WQ[0x6] == Wo and WQ[7] - WS == WN then
                                        if WY[6] == 9 then
                                            return WY[7] - WS;
                                        end;
                                        return WH(WY[3], WS);
                                    end;
                                end;
                                local WJ, Wl = DY(WI);
                                if not WJ then
                                    Bu["error"]("Voltfuscator: C071", 0);
                                end;
                                local WL = ((Dl or 0) + Wl * 65537 + (DM or 0) * 257) % BW[0x44] + 1;
                                local Wg = DS[1][Wl];
                                local Wj;
                                if Wg and Wg[1] == WJ then
                                    Df(Wl, WJ, true);
                                    Wj = Wg[2];
                                else
                                    local Wn = Df(Wl, WJ);
                                    local Ws = Bu["type"](Wn);
                                    if Ws == "string" or Ws == "table" then
                                        local Wc = {
                                            Wn,
                                            _index = Wl + (DM or 0)
                                        };
                                        bh(Wc);
                                        bK(Wc);
                                        Wn = Wc[1];
                                    end;
                                    if Bu["type"](Wn) == "string" and #Wn > 64 then
                                        return Wn;
                                    end;
                                    Wj = WT(Wn, WL);
                                    local Wt = DS[0x3] % 64 + 1;
                                    DS[0X3] = Wt;
                                    local WO = DS[0X2][Wt];
                                    if WO then
                                        DS[1][WO] = nil;
                                    end;
                                    DS[0x2][Wt] = Wl;
                                    DS[1][Wl] = {
                                        WJ,
                                        Wj
                                    };
                                end;
                                Wd = Wd % 64 + 1;
                                local We = WG[Wd];
                                if We then
                                    WP[We] = nil;
                                end;
                                WG[Wd] = WI;
                                WP[WI] = {
                                    WJ,
                                    Wl,
                                    Wj,
                                    WL,
                                    {
                                        Wr + WL,
                                        WK + WL,
                                        Wk + WL,
                                        WX + WL,
                                        Wq + WL,
                                        Wo,
                                        WN + WL
                                    },
                                    Wj[1] - WL,
                                    Wj[0x2]
                                };
                                return WH(Wj, WL); 
                            end,
                            __newindex = function()
                                DY(-1);
                                Bu["error"]("Voltfuscator: C071", 0); 
                            end,
                            __metatable = false
                        }); 
                    end;
                    bt = BY["bxor"](BY["bxor"](0X1d3b, 15923), 0Xfff8);
                elseif bt == 0xda6d then
                    bT = BM(",4D,gLVtVpUP5<EL523d4PD2g2Vr4LF>Dt4,DN#^ER4BDT5RUNg`3.#ng^Vp5<U2Dp3p#,5t5R#p4Bf0#(R3rgdDbE<4T#n$,#6B$<DRDJ>3N42fr#l>Ef>URV");
                    bt = BY["bxor"](BY["bxor"](42223, 7482), 0x1d3a);
                elseif bt == 0X2460 then
                    local WC = 0X2 * BY["band"](0x20, 0xb7) + BY["bxor"](0X20, 183);
                    local WF = BY["bxor"](BY["bxor"](WC, 0xca64), 51534);
                    bt = 0X8fdc;
                elseif bt == 0xb189 then
                    bY = BM("pD<#b$`D^f\092R$TU2U@VND8,UF.E^4b5>VP$LEdgTD,fHd5pE^DLgnU<F0fPgB5`$n3BU03r5`5rfP4N$d3TgL4B#N5.5PE@gRgrU*rD<V@$nFPUPVRf0$@5BVr$");
                    bt = BY["bxor"](BY["bxor"](0x6728, 0xc1d1), 0xe9be);
                elseif bt == 0x32cc then
                    local WZ = {
                        0Xdf,
                        0X58,
                        66,
                        29,
                        69,
                        47,
                        0X4e,
                        57,
                        177,
                        173,
                        178,
                        0x3b
                    };
                    local Wi = "";
                    for WR = 1, #WZ do
                        Wi = Wi .. Bu["string"]["char"](BY["band"](BY["bxor"](WZ[WR], WR * 11 + 0x6d), 0X7f) + 0X20); 
                    end;
                    bt = 114 + 0X14c1;
                elseif bt == 0X3034 then
                    do
                        local WE = ("")["char"];
                        local ab = (function()
                            local Ww = Bu["getfenv"];
                            if Bu["type"](Ww) == "function" then
                                local aV, aB = Bu["pcall"](function()
                                    return Ww(); 
                                end);
                                if aV and Bu["type"](aB) == "table" then
                                    return aB;
                                end;
                            end;
                            if Bu["type"](Bu["_ENV"]) == "table" then
                                return Bu["_ENV"];
                            end;
                            if Bu["type"](Bu["_G"]) == "table" then
                                return Bu["_G"];
                            end;
                            Bu["error"]("Voltfuscator: C014", 0); 
                        end)();
                        bu = ab[WE(0X78, 0X70, 99, 116 - 0X13, 0X63 + 0X9, 0X6c)];
                        bU = ab[WE(0x72, 0x61, 119, 0X67, 0X70 - 0Xb, 0x74)];
                        bA = ab[WE(0x81 - 0xe, 0X67 - 0x2, 116, 109, 0X5f + 6, 125 - 0x9, 98 - 1, 0X74, 0X61, 98, 0X6c, 0x65)];
                        bb = ab[WE(0X62 + 5, 0X5f + 0x6, 0x74, 0X6b + 0x2, 0x5c + 0x9, 0X74, 84 + 13, 116, 0x52 + 15, 0X62, 108, 0x74 - 0xf)];
                        bl = ab[WE(130 - 14, 108 + 0xd, 112, 101)];
                        bN = ab[WE(110, 101, 120, 98 + 0x12)];
                        bc = ab[WE(0x70, 0x63, 0X61, 108, 0x6c)];
                        bJ = ab[WE(111 + 0x5, 0x6f, 115, 0x74, 0x72, 0x69, 115 - 5, 0X60 + 7)];
                        bB = ab[WE(103 + 2, 0X61 + 0Xf, 0X61, 0x65 + 4, 0X72, 0x84 - 0x11)];
                        bM = ab[WE(115, 0x65, 114 - 0X6, 101, 0x55 + 0Xe, 0x74)];
                        local ap = ab[WE(98, 0x69, 107 + 0X9, 0X33, 50)] or {};
                        bm = ap[WE(0x62, 120, 91 + 20, 119 - 0X5)];
                        bo = ap[WE(98, 0x69 - 0X8, 0x6e, 102 - 0x2)];
                        local ax = ab[WE(0X60 + 0X14, 107 - 10, 0X62, 108, 0x65)] or {};
                        bW = ax[WE(112, 97, 97 + 2, 107)];
                        bs = ax[WE(0x6b + 10, 110, 0x70, 0x61, 0X63, 0x7d - 0X12)];
                        bk = ax[WE(109 - 0Xa, 127 - 0xd, 0x6d - 0x8, 97, 0X66 + 0xe, 101)];
                        br = ax[WE(0x6e - 11, 0x7b - 0Xc, 0x7e - 16, 0X63, 97, 0x78 - 4)];
                        local aA = ab[WE(109, 97, 0x74, 106 - 2)] or {};
                        bn = aA[WE(111 - 0x9, 108, 94 + 17, 104 + 0x7, 125 - 11)];
                        bW = bW or function(...)
                            return {
                                n = Bu["select"]("#", ...),
                                ...
                            }; 
                        end;
                        bs = bs or Bu["unpack"];
                        bk = bk or function(aU, am)
                            local av = {};
                            if am ~= nil then
                                for ah = 1, aU do
                                    av[ah] = am; 
                                end;
                            end;
                            return av; 
                        end;
                        bm = bm or BY["bxor"];
                        bo = bo or BY["band"];
                        if Bu["type"](bc) ~= "function" or Bu["type"](bu) ~= "function" or Bu["type"](bM) ~= "function" or Bu["type"](bl) ~= "function" or Bu["type"](bB) ~= "function" or Bu["type"](bJ) ~= "function" or Bu["type"](bU) ~= "function" or Bu["type"](bA) ~= "function" or Bu["type"](bb) ~= "function" or Bu["type"](bN) ~= "function" or Bu["type"](bW) ~= "function" or Bu["type"](bs) ~= "function" or Bu["type"](bk) ~= "function" or Bu["type"](br) ~= "function" or Bu["type"](bn) ~= "function" or Bu["type"](bm) ~= "function" or Bu["type"](bo) ~= "function" then
                            Bu["error"]("Voltfuscator: C063", 0);
                        end; 
                    end;
                    local au = bl(bA) == "function" and bl(bb) == "function" and br({
                        "a",
                        "b"
                    }) == "ab" and bM("#", bs({
                        7,
                        0X8
                    })) == 0x2 and bl(bB) == "function" and bo(0xff, 0xf) == 0xf and bM("#", 1, 0x2, 0x3) == 0x3 and bn(1.9) == 1 and bW(1, 2, 3)["n"] == 3 and bm(0, 0) == 0 and bl(bk(0)) == "table" and bU({
                        x = 1
                    }, "x") == 1 and bl("") == "string" and bu(function()
                        return 1; 
                    end, function()
 
                    end) and bc(function()
 
                    end) and bJ(0X2a) == "42" and bl(1) == "number";
                    if not au then
                        Bu["error"]("Voltfuscator: C065", 0);
                    end;
                    bt = 45449;
                elseif bt == 24259 then
                    bf = (function()
                        local aD = Bu["getfenv"];
                        if Bu["type"](aD) == "function" then
                            local aW, aa = Bu["pcall"](function()
                                return aD(); 
                            end);
                            if aW and Bu["type"](aa) == "table" then
                                return aa;
                            end;
                        end;
                        if Bu["type"](Bu["_ENV"]) == "table" then
                            return Bu["_ENV"];
                        end;
                        if Bu["type"](Bu["_G"]) == "table" then
                            return Bu["_G"];
                        end;
                        Bu["error"]("Voltfuscator: C014", 0); 
                    end)();
                    bt = Bu["math"]["floor"](0X64d85 / 11);
                elseif bt == 8782 then
                    local aT = {
                        163,
                        152,
                        150,
                        122,
                        176,
                        157,
                        237,
                        132,
                        0X3c,
                        167,
                        0xa3,
                        0X88,
                        101,
                        0x7e,
                        0X23,
                        50,
                        0Xfe,
                        90,
                        138
                    };
                    local aH = 0;
                    for aP = 1, #aT do
                        aH = BY["bxor"](aH, aT[aP]); 
                    end;
                    bt = BY["bxor"](BY["bxor"](0X32cc, 0x1508), 5384);
                elseif bt == 38001 then
                    bK = function(aG)
                        bH(aG);
                        bG(aG);
                        bx(aG);
                        bD(aG);
                        bv(aG);
                        bS(aG); 
                    end;
                    bt = 23778 + 2319;
                elseif bt == 0X71bb then
                    do
                        local ad = ba({
                            124,
                            230,
                            119,
                            0xe7,
                            102,
                            0xef
                        });
                        if not bp[ad] then
                            local ay = bp[ba({
                                0x7d,
                                0Xe9,
                                101,
                                0Xea,
                                96
                            })];
                            if ay then
                                bp[ad] = ay[ad];
                            end;
                        end; 
                    end;
                    bt = BY["bxor"](BY["bxor"](0x2200, BW[0X2]), BW[0x2]);
                elseif bt == 0x8fdc then
                    local aI = {};
                    for ar = 0, 0X73 do
                        aI[ar + 1] = BY["bxor"](ar * 0x83 + 0x79, BY["band"](ar, 0Xff)); 
                    end;
                    bt = BY["bxor"](BY["bxor"](52245, 43992), 0Xe811);
                elseif bt == 0X1533 then
                    local aK = 0x2 * BY["band"](0xa7, 74) + BY["bxor"](0Xa7, 74);
                    local ak = BY["bxor"](BY["bxor"](aK, 0X57a2), 1950);
                    bt = 0xe956;
                elseif bt == 0Xb239 then
                    local aX = {
                        0x2d,
                        0xea,
                        31,
                        150,
                        0x6,
                        0X24,
                        216,
                        90,
                        0x53
                    };
                    local aq = "";
                    for ao = 1, #aX do
                        aq = aq .. Bu["string"]["char"](BY["band"](BY["bxor"](aX[ao], ao * 0x9 + 0x44), 0X7f) + 0x20); 
                    end;
                    bt = 42049 + 3576;
                elseif bt == 61055 then
                    bh = function(aN)
                        for af = 1, #aN do
                            if Bu["type"](aN[af]) == "string" then
                                local aM = aN[af];
                                local aY = {};
                                for aS = 1, #aM do
                                    aY[aS] = Bu["string"]["byte"](aM, aS); 
                                end;
                                aN[af] = aY;
                            end; 
                        end; 
                    end;
                    bt = 0x3199 + 0x171;
                elseif bt == 54288 then
                    bD = function(aQ)
                        for aJ, al in Bu["ipairs"](aQ) do
                            if Bu["type"](al) == "table" then
                                local aL = BY["band"]((aQ["_index"] or aJ) - 1, 255);
                                local ag = 37 + aL;
                                for aj = 1, #al do
                                    al[aj] = BY["band"](al[aj] - BY["band"](ag, 255) + 256, 0Xff);
                                    ag = ag + 0Xf8; 
                                end;
                            end; 
                        end; 
                    end;
                    bt = Bu["math"]["floor"](377637 / 0xd);
                elseif bt == 0Xdcf0 then
                    bd, bQ, bL = (function(...)
                        local aO = (function()
                            local an = Bu["getfenv"];
                            if Bu["type"](an) == "function" then
                                local as, ac = Bu["pcall"](function()
                                    return an(); 
                                end);
                                if as and Bu["type"](ac) == "table" then
                                    return ac;
                                end;
                            end;
                            if Bu["type"](Bu["_ENV"]) == "table" then
                                return Bu["_ENV"];
                            end;
                            if Bu["type"](Bu["_G"]) == "table" then
                                return Bu["_G"];
                            end;
                            Bu["error"]("Voltfuscator: C014", 0); 
                        end)();
                        return (function(ae, aC, aF, ...)
                            local aZ = [=[:F.4]t6jth.N!u4q3^7iI"#K':qR\:]oj.C85A4>+1c2-_H9!p+ofa810Hrq5a._b;ndnNGhg]XZ(2#c=ffd+NQ^h)iZB83,dl&&igB0iDDO9H&Lq:deCT',N]KZ6a)",cqDON[b.hII&*b/e`6n4#.9$67aJD/*%kXtp73/ksc&^!9#PP.f2UPtUIVOQF[<p9]Z3.Q,'r;T)0U853n%"+lrlIKaR\5-?98kccHS`N-`-j%J4sAJ.]?],oV+Xk$*Tu^B&40CsDEX"^[m)j&Pgj0I@I<lBpTK44meMZ+Ba@9\op!sjs2RqdZ4ipm5D\dR?-U4'Y'JF?aEg(k?EDOAooI*2i&:3'\>SKn*VkIq3WKL+&E?.4uHGHqkGn0Z*l0=,12ujU9jM_f[imO'ai=C/;blq^bZGh@63_+%rGBkFnRVbLWcYal?"73r_*@3(\ohrY+f\STHLGl3GfC0tbYXndY;Npf>TDa>:Qej[)P'SWoI:,p-gj:lAVBOLI=WAeRkto0$LYa=bu1ETlAJ3tGAI&,nXK^j+Fr8&8c7CpX1N62X.Wh[7SLd9',Wf$c#JU=+<LC9oTW[u1+44HZ&Pp2#:EIVBeQS&4JtjJQq1"'1Q[nEeM8s@ZofC<&r%8/ZD.Z=CZ2n:"9:SRG^1k-MI!3=c[2jf#q\C33DU1e20'XH79Mis\J5XZU8srpI\TU:[.<,,dZJ5N_7jOCHNuk"Ad'\FOC=6F2u[t:j8USM&eBZ47>,dtjcDmqCd^7GfRr<BOI\0hm7";KO]ie!!(,efK(#)TFE5_YL#="-ZHDE2'e`'2KlPa:@/0/<cj2J=BGA4ICHX3jeIg0Od4jc`Li<W+G8unC8l8bo5ef.]Cj=7g?I2kno#MPP,C!>>QJGm-d-c\PS^q<Q5A^5L8t#o/n_q(SSY=j(kQ^5<IdZUOCXb!R,\`AP%+BBh5&Uu63uSPjRK93'VfI"'>Un\No/#j<7"P8qE#kS!Bt`gir8W:rXHIlM;[sS=ruU'eYo+g\&:(m<$ZU:6BG(kkKZ4sctEaLjtk.i%ij;ci)6konh4QQRi*/,%"--1k5-53fBN14l9Qg!YOMO9sR:u`*Z)Q7I8oG4cu`b#j("u$]:a.E6'Z/Y+@SonSDH;hX+Z5o:702:WSG>a`\&iceP$>$`)F*98[b/:K\7!L:H-!Xh.:]aNs%=)O<%HN?n3ZDr*US^C^Q';tLcL\GKfe%*_^%!I[8$V%<lS#(e0:>;-r=sT"2XD'a1!6M+oC')a6`5La+\'`@(Ki71V@E7nqIf:U$u9n:=rq-3VsHUEDAgQ4<oWF-W2GDI#l9q)-+gbF9LJ@i-HQD2BeZfY"P\"j].'X&h+:ZE.h:WB%`L:'Pf4(sjNDh$/,@-V\Kd$Se(",rq+''UCc%Uc%ab:ke,35Ii2,iH0/+i]RD3rDQN:KPg.8-l-;L**je.6VO>>aLeHWZ,ud*&=7LM+g[,I--:5faW>GFhIuU>)OfZ-j:RW3U!D6/9eS-6K9"5NNR5)7*EomJu**</-;n@U*Hl>1HnUhWV[LcZ60@V#-BZ*@n&lHDs+$>9us$QV:;H9%7<*%M#=oWIIs4@RUHo3:'Hle5k`/'rN_Ro4Kj5Z&HQ.:R*J@iP,'QDDm&]S9+Zf?;75:oOWi>%M3,/\Wl1qj47jSq'h%;T+ML4TmtV1:PA_L)#I6ZX8<\1)fX8&j%kI0>CD6`iW:h*l=.*Kud01W`:]g4lW6.?7@O!?smK:liW$>G:lVhj!l/24'M)R=96JT]j;*Q9kR`TR=j/eVE=Wm"Qp'H*:i:LJag!A?nTVaBKpYa0T)[S6s:<1FS@kG?0k-(+Eu\qh_I8Y\++#IhBU8Y:m_egU9t,1SuRJ3'aZAd1sqo+:%M,hY8H+D9NOu`ho+Vg5p2*<QF--o$%cGG8>$2XqYDG)bfW;o-sfkU4p,_1^M*eVMa)e!:t6JMI,!RbrPuGXhh4(BS!L;%W`:<f06&2n93[Yd>M$%E6N@`-i@Irq:eB;X18(%>Vhl<'^;o+K+oh<Rs:P^f2Cnlq)rO8faef'[n#W_W:%Dg$Q$"Op'a5]+\3]0?`B9,/>Y/Z%$ORl'"(-^%Qd4O?i^t:Z_?d9bMH!SMpW<XKGQk+A%W:$[VGK9ij()[tDLBaCd%B<ph:Vims^`B&Lm;B@-AjN:$SViRD/:'G[Vbgfqh340ILuJeV3-BQ7ALB[@`[R:D,^L]X$0R6R9MFu1e>8PD%;,,N'*6*%Xb:L8,a(24bamKq;4ia"KXhaV#:iN'StqUC>`Z[b9H(jU3>RCQ:u]:(ZP=SX5HCbWI0hL,R6?W;*ZeK6`2-$g-r%dX/XQe^hRt;:Xt.bsU>2=^fND;6Xte;r:/E:'t_m7!8i(3N5&,MOB3UGr?U-:^0#`WVN7S(HYsR1+a9KQ_k)_(N+R68%do:+'9N6OLAU^*9o@RW_O\@63h+?u\`1Krr:=9Wp&>XZ]BZM3:i%:])0i.(]=];
                            do
                                local ai = aZ;
                                aZ = {};
                                local aR = Bu["string"]["sub"];
                                local aE = Bu["string"]["byte"];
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
                                local Tm = Bu["math"]["floor"];
                                local Tv, Th, Tu = Bu["string"]["byte"], Bu["string"]["char"], Bu["table"]["concat"];
                                local TD = BW[1];
                                local TW = BY or Bu["bit"];
                                local Ta, TT;
                                if BY and (BY["bxor"] and BY["lrotate"]) then
                                    Ta, TT = BY["bxor"], BY["lrotate"];
                                elseif TW and (TW["bxor"] and (TW["lrotate"] or TW["rol"])) then
                                    local TH = TW["bxor"];
                                    local TP = TW["lrotate"] or TW["rol"];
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
                                local PQ = "%hSlO`5M#LqU?<s:u(o>)d&@V_tE-RpP1DX4iGZ.krFA;b$Y\034/\092j,+*IC[79]mfnK=aeH!B6g3QcN^2W'80JT";
                                local PJ = {};
                                local Pl = Bu["string"]["byte"];
                                for PL = 1, #PQ do
                                    PJ[Pl(PQ, PL)] = PL - 1; 
                                end;
                                local Pg = Bu["string"]["len"];
                                local Pj = Bu["math"]["floor"];
                                local Pn = Bu["string"]["char"];
                                local Ps = Bu["table"]["insert"];
                                local Pc = Bu["table"]["concat"];
                                local function Pt(PO)
                                    return Po["crypt"](PO, PY, PS); 
                                end;
                                if Bu["type"](PM) ~= "string" then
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
                                local GD, GW = Bu["string"]["byte"], Bu["string"]["sub"];
                                local function Ga(GT, GH)
                                    local GP, GG, Gd, Gy = GD(GT, GH, GH + 3);
                                    return GP + GG * 0x100 + Gd * 65536 + Gy * BW[73]; 
                                end;
                                local GI = {};
                                local Gr, GK = 1, 1;
                                for Gk = 1, #Gu, 0X4 do
                                    local GX = Ga(Gu, Gk);
                                    local Gq = GX % 0x10000;
                                    local Go = Bu["math"]["floor"](GX / 0x10000);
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
                            end)([=[kP<Xl;#HYf\Y/*QZn7\>)!TKC9)AYcac:^ta8r7<&aJ`'X)2M;'pUfV_Si$h\u`SMA,KPj`@L_FC,6pk:X(2f#oPBr<e8]TjM(&ca)jsP3_ZBM:D$d4Q7d[Wqs05ifo$;pbo6%aBkFkF%QLcDt_^AC+^94QaS]AgS9MdacOD$-Bf"<Xl/sVHhl6EkYYnT*n-&ek_=rAhp+U6_.VZ*J,+u^7#7iR.VFOMLaDjn<Yr<;23a'SA[EWY!BBUU-BQ^T,NfslMQ('"H%Uk15KYir7B&u.ZGV<$GL-[(KiD)Ae\@W>PlfO[j[tPHYK.ncV$c*bu:rNK_d+mnCr!\rJNDdhA=l)L/DAJ9R!"k..CpT9[ohI@#:fD'@d3WdF3<pF9o'$8oPF<U(X7SN-S%e*@2E=2<hF!A4V$(4'94:[Q5/?)q%hRj9kAda`.,DQ%mN=nX#dmZ%7`?YO]=fMNIG6lb>K-?$Vg@uk3'.t6KtHI^\CBB=V7<WMEMig&IQqC3)5#>YBJ7U(sqZdr>1A`-rK,Fe_,M$uOVWT=RM#)jm;uZ/AaS]RH)oZ;D2$1:[qHUV]P=i;0($d*=A%L8,=[0Zo3LF6.?kKMuHgE-S`1G4UYrk1-WaFo+/k5Wm,cotDj]S>;Wp48nU]^HmZc#EsmbJC?Bd(+D)FUVCFTQm/598o>0c<Ak/Xl%dCO90H#NoOP:bT\BMr7Y\J6/?KNj5@eitBt#DiWo]/_]@#/o[:]jr#+9IZDgW[5`C#mL+t(4R8h@Vq%:;9.n/kj'IE*[22l61Yo?)JXqif7;,b]AS@#mbX\(_8:M:F^1E%['BS4)&Yr;_X<@*sGN^jF?JffmL4$qnPgXh,@oQ8KKdk8jScmiGH\*8>/%'Nc+;n=Blu3&W4<%!Sd:f%MO[aXM'&\oX&,rL:S9,gh!53^FF6uC1HC=M4f!#"\Sec4Q71X#V'aAc6=0dAgtr?)u%!u3pcE[;j9B`-`jH7VdHK[kiYiCSDh7RmV4\Di.+_e#%2H;;;f2MF(2ofc2!c\4:0B@8qTT-tdQN$1W\_(0^Hok[&c781#D+p(=`jD'<`'3cX_jN7mla=[4YR*Q_FJ,q#=%)r7)DmqsLJE0DtAQp7uaH%&qiAW'KcA*SF\&L%lc5UM3qAHjr$+nDZesN.eh*Nnd0Q9*7jl"]Do`#jD6A')W3qR?HaCTo]e>k`Ns=mOg[I`dt9mr[HLU3*MKGS@p)?rp)ht_mgHZ<ZI^lB?k6oESl@Lt#l%;9W7[JHHannm'`bu+*J1p/PZ'0c<htnE=Mj^HhJqILfuiWDA.Y)q2bu#Q/3L$^Qs.!!tA`\0j.cgUOF"6KScpPAIk>u:H7LH$''(YY>\VE@rG_]:SnKkUpfq66tEQ0jU.0WFWDCAu*MU5W[CgsSh?JO'c6:MMdPuo=4@$Ug`p+)3edN/idSB%3?;N60M`W@e!""89UC>UIa56C;q?j9%4gs2ps\)&l&KLan.<3bYd?`=)'uXl^H$,D@VsSdUsmDL<sM#"Z$4Jd6iPd>(S1p!+&2ut^EE_WZaR=\2u"5L2n&bPa7*9Z/\CusX/Tn4el1M`H8;%i1ChC-8X/a2"6gGb"*Gul-'`4OEDST4l4[Xgu#?fWYj`r'BK\i[b++etgrE!skU7riCF)$%8l\+9W`U56g.P3V>clS)c?4eYBNF8+Fj-Cb@-q'bdALdtkc+A%=K[m#-6:S,S>t[8qe`L.330QiD:k^un5OKIukSI_bNKPID@Y&P[g@*4rZagdj)6Yt*NC^9)-@PqW=b?n!?`9"u9/pZip92K`5^ZVmr5$7=ijF8:D\]`G=XXG%e$dmuOBNnnd1d`o`0drR%78]su56\,BOBRj2L@^d:?k<=BM?fa%qtCijifCP-!/27,TlTqF"%F=K35:A>j\EaD1'o?+_T0-n@prBi$@@NKgr6hXb`0GS;-ij,2(Ab&!EAcgHd)A2$5Opb#Bpu-o.(2D6;rdN]@Q@:P8L!2,A"2"?'fJ98lMt&[-F[YHCt3\='A+bB0NpMF+soVL_1(pLV3LDu,t>pO!s68E+o[=Kb0jCZa,Ib:Nn[u`TrJdh^r2hDr9O%uEHn;?lYUHUP*XH"=IkiWD,2u.^-dtTZf8*Y^1JFf;*]@DtDdhOT;CrfsnHgXa]FkLFfdW+2,0?e<QVBu$+gfTuuM\XJ^.Xt*HV_X@;rk1+ou?K(-*6:n_/2VkoDFTXrHHH:eUM$X(6!huf#bpr%<$:.BAEn8l*UP<F<4VO2R.MR8hEK!V+b_Z0>OJ?GVU5]1j`eY*eL%LLdVla4tfH)pM?2T9!S#[I/I3T(4WJ\L%oZ@3"(+!1m"1fdneWY9d3cmKP,PmBTWoX!)m2O3%;&)G.XV1.a5QQPr;Z*`Li^[jHRhmX`"u?>e1.5?GegIXf[!2]s1$(ITuG6[-po[?C*A9(O#^4#.\oqi*NpXhpNntJ^5,JDc@8&52BTb]>GJe2sBFs-:-QaY?mUNh/XYi3GlVqRbZ0)%'S(-6jB'QEA'GX[:;pO2Fm&R21hEl>YXn2<A=Ke*W*kZLjk3.e$d:9_IMI4*@#kOq\m9HA4#@M2WpfYB.BFse:kl3.\4?0NA?gMfI?%uo#*G.[;BC,lpBdc8HL@(Q%.n2kQS'2\$!l&GY,05Aj<4;<;2T2$qNA/Pdu4H6hQrOoH;)D[B3C?Xk-E]L1stiPRHF].c"#E,S/i@1DFeY9^rn;QJMkp'OVio)N#Z\9H?g,j9Po*]3:,hgsAfa0OH:['=Bk-qVA5!ILANsp5bD$hA[RmYtR3ucWO]L*5inj>;HE20eF_d]if%RO41WcAuos]6B'@g,0)S/Hg"6qft$T6l@.EQa3nIk6]eQHXHq@(e]QF+A4<Be[I,lY@K!)=rRk"q/m54'uut.FAP7p+.i6KAt+O1(>9ZT5l_:;9i>9(N-jMqNdfN:MAPV76gPbZ>-J@EjMM+CI3J+TfTo5r`%bKHIbd"#d+W3j&V%$c8o$@1O+Y4kE:<V1h_]/",V6.\@_j)7:Y\>DR<0H+UpOW!]YQLbEk($FP`oA8(*$8UOph)j<Q>ZPIVU4A&S_iSgBKLi+`(mtp]?s_[*dRE];pqsZHBqcIbD:b'tEp['FkR?)+i4)GJFF9:s%B1@SBNM3]p@c"gGo<:^g[nJP*/Y"g'mcT_eMI;#-@Fd:0^dRb()FrR;Db)jGu\8cs;#F8*Z`UUtmOj#&!5pJTBLT-FD;q$`.EI>+5JG#kf&\A8d/.NFG7`:27dLkOU]:ZiEBL\3M"tL7ZKqmLFL1`-ZT&=$0:a1=1SAZS#Kofe"3UQa8K=d1+;["9]+RG;.:EbBGbA'U9grH`Vg?5kP*[g6OU[f0@_uXQ1$$O;nKZf>EYnc<$^3h,f<I`GWt.^nEG"'-U>>uTjGbBo'5%7)(?H2NXNlhn+h'Hh:^kh*,$B.alHeucsGuCR.-`p/F84uu$NhrR/0sm23@I[UbWIc[L*p::hm(0'Y24WB?7KMF&1jsc^9ll]p&4&Hc'1gJ4HaC_W[8@ZI]hTY]>JK0'rJk]Z+%BnXPW/l=,Q,A(Q\DMCJO"TU#&Oh$,2r/G_Y@(5'#FaV>.*[M>(RiFDj5<!/OuP-25l'@W]=nkU%<0on79U&-tnXEe&6`%=j=,EiV9G)PD8Pdr<</`#TG%Zm.J?FrCaL!+jml/9t\l[7-,(9c9>?EkX0^W1;aaNc^md.3O]oRJMa']I[6A+JnOK]s?_qd?[-S4T_rr+asGl)tHrMaOfdmp/[EgkkSS*iEWV+=K#o]I,`cI?a!,NO];;t]NWG8LX?_+>i\NT4,/pMKRWVF't0Z)NRILNc6Hl&Vl7,8+.H)QI<b'g@>2f6N"4X))8F,b7`&d.ZT5X)A)]<Vg)4\Q_B`:H?8)A=PsQ3tcaV:kK>f]_%h$N)+0CEKc8pG5Z'NgDa!>krl&1f[["0aJ'+-K+fj,$"cu9kBA865np$E_L'Qun2*-#fQ\j_@)W]Z?sW7`W09k*)8X)0J2a;^([>Cs%V*;IuhCNue*lpP>\D`WK*^OWb7"G-gQ,N\1BcD$Rb/<,$t.0YbKQ\&McQ&`JN<YR.E"`X\U!e#$0KAeH9GU@29PFiM*oedMDK>-`!6>SIeNsh&H`"S;ki51i2Me0+L^;oVBq]`]ZtQj?g'Coi.ogNrK/1n[\/ho/KZ-nn"[?lG(u(@P,iluoL+OPEpVLDX+3+rMsD[tH%_:XX1CL-""]t[#ilUa;/so`DXe$\/4nQ[@#QO4&MHDRkucdA]YM4UJB`_d%7[[;I.HuMK"pB(VQDU/REiq[ZroRRP+9b(BJe,&Qjm&PP*4fZmt*YUkFa9[9,^)ugN"]@Dh)V?10M#OLPYCP?NR?g$,FT?"[DMSJD=/$:$4gV<bqgGAojd1_6R9QD%\!p2&'9&5nFl7XJ3[Q>rmG:DF/bsWgDS'%:X%+c6DJ[nhShB^Y9LLu_BFr?cnKZBK$*1MGW?%3,:W.rgo=<snP#F&+YU1?c>dYGL,o!1Dh^'6\et\8tqYElK,kIT0j!<R$o"V;RFoL[Y5A[KY@EcOr,q57SkWM\"jpR8064gloXqjbV($ZR6leYf@N<4,A;g1Kpq\HV3$D8'.D0allK(4GU9bTi]OJ`I>n<q3b%iTZF:kKbg,CJKV#GToPoVe%&iJ.g"oK,n>HQuo,K#0%B't-c)-tjbfc+<W?FXs.^Nb1j.]m\>Ag=#PLPTh9=*F&Z`qJ(j!_KD1:.();.DHjEArfg"]\EHf&Y,cC:@u=q2m"THT#mn''qK&lQD;*bCP>VmlZ\(5h8d=3p76TpdFKh=6GHQ!:6\WiD&:ueY/K*D?rrn_3BfAb;Yd+CpE%gYo;e6SoA5$PoAb@(6K1=DaQ\e8U.Bu>(@1UE@b:D^1N&;qi@Hi:e)C/u'+(5-ZOp5gK!VJXHLY[enaA[aF!.1GY2ecTHt>C\eE0hE<K&leBe,oq=*/\gDL(<@ThX]h5(^GM:4M)8-+!:8M/-gJH@qcTn6X>0<kHq,.!>76ncO9j@L7<q>iJlhc&[f"^2]qBbLj+I#YeDsZSo1n5"27O.Ngu@o#Eo#pIPVlaBh/oJuJ>%C"R.D'&UfI]Z4Y*P&LUid**%*(spS"m@m?At;cUYVa[Z)sY-/M2K/_u.5mK\^ZB%9QU=PrJtF-F/.Ug[`<Hc/_1hAM`46pj7e09H8ukC,<k=q]4d(#_n:BBf_k0l2+q3WiO;Jp5*:0[d?\C?q#m,e`nUsAQjh!5)_klU9`oNYH]b`536(UuqeR.cl.okb-P`qsNT&'Q!#uUt<nj?uCP0@laaF!q>B!!<g)!WFuL$p^+^#;PWjq\5-17!Hr:)0DTqdk?4OIKJW;bc,a:]]a63$^^V!nO1D17E3<25jn)),_]f%qH5Oep+LAUnI[%Jm5?%`?%Q.(a2.QNhE`]jhYs#2s@1goS^mB,HoQU;Ed+]X[p'DO4"Z:iRQR\!(cTiqMt42XP&t(JhRO,68kG*`'Rqg<lOtD=/c4H[#&e">XGH3nf>=Eri.'d$R>N?Ua(<Ysqd5c",ZAe%sijSbgP%_n0?#AA_);HGRo<O\9kn=,f$rW`E!C8>I$LPMPW,sa_cisCS3%@%$!;7EtjkD"8;\sPYi5J8Ln(VtB77XG>Q8(??L]sgq2!)SEl<rXEq`##^.S5!En8fts<`V"\L",E*RQj%M:M2*Gh8T2)V&cASW*h:=Jg`CYO4A!]uIFd>Bd'82siU@75_fQW`Xf]UARaIV,:$#Bs:0?O5bH6[Yb>YCH\nGQl5bA]7@TA9q4Xb,S%?;l'A],fPUZT-M%hGWn>Ih9ugJTE5k@$&T5O4mt7&/mR:aPrBk0@fZDA).EZ)F9-\7jd30n(Qgg%]XiR4tXYi$jO4&Tf+[Ejp&:a>"f^ljH\A9#M)l!9\*X_\;jKp9Ji>L*Vl?/:a--#_:hK?pD['\_*&?:d,*_82;?Y*l/Lg`In+%6%Wc6'U(uClG2r`,4iqjN/XGN$-6)+pRJ%IUPEhs_h*fUP!L(8@<seIos9M2HbK[<#IM\bk51am8m\O0kA5ME2qM"^ES-ol*67^9)e1Rr$7?#,?SSnRgs2m<t)cs/+%K@qf@`&T#OFUQQ:t7A[Q(lbFJH\qNC]>Y0IRK,CH^W#/5.XR%=a]:Dk,KJ`(%-8p2[6B*[_kI7+<+2Ju_C04].g8>V,%,me]Q';*2s_u2_4JSl^Uqb2t(B+$0B%Q-TRKgm%8DTL=s43LD1Xs^e-PCJ_V($/knIC198HFI[Si-]oI"6%)FU[C4_"-:Uf-3$A(DkjMaZ;(@Y.BUX<n4fn#K8/YPY=qpR'-E&5PZ=3d*N_ha*)d3Nk_dfDH7V_Z#9$$@HYSk(_0UW*Rcn"+-<&\`<7j"u%670t[DXj7)8nDG9V_==nZ]&"JAQf2&rjBoGH$b,k#(U(kl5^XG$Z]OmQb!u_.j#V]?'77?Zr;fHT0EGj,@5Fe>aPW_-_t4%ptRtq@]Nao*'E']$A78BqBclOFEbhGPfD$#q_IBraEkE?W(X%3+u_a"/8''LEG^fRFnQ9Z5\`q9<bX\Q)jX20L.qF)DKHW2%ilD;dTUq]EpDqDg*QFDn92fFQa$o[10H<[b2<5]YL#G#>1#f_Kc,Q.b2)K2uVmucR`h$QA4I=Y)_\h=[!QpALf#!sdSfVWOlO]$^09c\q=q*Y4aeb?9BPP+GR#2nm:o`)<L4Hph^Yt^aeWm9JUI6Gq#*K>$Jg7Y^tWCL`?.-`Mn&j>GM&5seYeM(J;$A*=9JchRIb^lsUNYUH$`U7HWb"BjH*ct:Fdh8O$^1=!Vu:(d`Repq9-EnP`]DNEL!bMdo%ct=`OD5KZ:_&3iRi?W#W8#O.8o5e2q,`N>slU=2h#j;4KhHF#<hlBAK@[_.g<RApG-qPKYcl1REB_ZcN+gdlV1WPhR$D+A4tZh`%%orSTF951K0>s$e!_8BX`.%[0@l6O-7.qI>>o<,O'6\9(<<Orc;E2K"UZ6A\0&SJ1K6EM-DDn+#eEe]GIG'Df$qXk6H>fp5SE)@:U'7m[+7n(^@X:H2,YA&g>MAm;@i#<n1@fT2Eo7,'t$Wj5O+?Dn/ZC_b6YrI[#iB'O@T9V&NlbbEukLYP@13g)Z;(<dl;("21U5l;mL=s7#O'@e:ORX.KOIb=fX>&e^A#@8N%LDmoU\^!-!'4*BkXH;*;W@i?Dak++63(O.k;KWV<QGZeF[>&LR=;j801!q,0Jt=p=,_ZI\t:/7`iWjqe0fQAfCFo];'.HU@6a(SeC<dpGC7p5oSIcm[^>>I\/1@ZDu6/cWB0d,q-aGL0D76`e2B7g"s1riqd=)#=[Tr<dTh("`".tE<9bgnrMhL*`;d@<A2[]j_P7.75S:4hh2n3QE38$D]'tQ,X0afQESCNL]Q3sFcX4TD$!/LF9?ASXfhkXMoZX`XRkcsN@AI$%j#U7&f6K""RWrH^?9i_EeTR*CU7r\<.>&5%f[S4Q!FV:lDi2hj]<8kCj[#6D3iQ9*#c<j4krc,j=`GN3Wtt&,C0`M:@SOC.L7fB]&/d99'Utl%MVL$2&2JnmUcX&#uCo(a-l4'g,.<i%qM59h/],ZU[EM)VVd.4ht#P-oTRerdBC/K8@V:^9)U.1s^!QptX<ZC';'0;$h3eI\ujqM6-dIR\8&$t=G!=p6l7deFliP0.+*c%kkg^!_>R[+e6O#h/Pgq)+!3#X!JafNkkqplH(hgm+t`"+&@_Km%OLmU2OI(.Ea+JM!_WA:WpMjN/==7X;9$M0c1]>ZmC15kpST?b`^+F3p:\:7,h:Ek7.i3Ct+\(=F(nd2s>$cG'S8Z>F&%N%qkmQJ^,Wh5o%*oc5i_@p.TY7Fu?*kgVg9>Peh]!a'Z$[nX@#<SjdQ6Q.m:_g`D<s'0&1N:j#cg1j80<iKk\9^Fml^0%([`)5P'A$b%Rcp&?beR@=[_gN@4BPCuJm^j9YV7^'K:rsu`D?b\\\t+4,\f/IoX+4t:%V;5VXbbMc.(u)@_E@PjcW8cFWP\koU%l@$hrk:h$4$;_&+6Y=RlOY`.<%-oa=sSc9nYl*d0bHR,b,TbJ)@2R8DMnc1e0)UM>&U>'ccP(G4#hk:/1HIo'o(5)$Zm'".M.jXDR9SR5`081m@Hl#)"CVUsAL*9De.QhR\d_oO&&bcgRoJMn/Z_XG<3=!f[2lr*EUGCYYJ@L!7h%EUfNWO75PPmggWhkCh!GB!,_7+'a]!B4amF_1=W6U"5f*i>/L]M6f$.V[t>ualp8tZ_V-u[>4pSl&nh[)(KN_I.H17El;Lh)_Q>74^`>?>,R3iXsD^k>`af"\\n#]?gpSXc1D%1^+s;%9bOD*Am>u;7qC\%&oVe.45t4C^j.PF=.#BiUess@d6gjl->A3)0VIcNJmDI>&<8@#&p_PZ@s[,c.qtgGg1.Agi?uZjku0M=b2FBm>*2_8>3L=jj0LsLj:4n,WPh1Y`k;m:VdRabKfrs*eQ^<Qu>aFfMPu**Y4PJCjSIIC3g-o[b*7`_AaCPfIe`p/9>?YpUQ@a('5Hqd>BLIAW%(cLs/Cn0j'PT+X0_\JLO+i2?q(a_ZLh?g][3*:Z[rX->9to?9Gqt>$.I+mB/%8b%RubEZkoVj%7to2F)GPR:UP\l?U,K6cLI[+bAR&jg]cgX^2A_D^S3pGt#sWFRS*`lnDkO_co?Y]]U,4QStf612**gLuY-k5tmi]h$_bLXn9<9du<hpTdd]g`u^Uf,hPcM-/38Chk&#<<<<GB?,6WL;-CYk4Q"5Fd!2AWt<<qU$Qo%61_QRT&4VtMH*oqC1/X33?C^4HCgMOA7^HiqHcp)n+/=cnA4]gX9EFCUAbBkNAsl#$c>$XeRE**Y"FFn)2+R/mgZ4";BiR>=J4M;>Js@9X=aU`iD_PEjRnD"@/9C9TX,S3=`9Oh`ge`Unj_FjB!7mOXp'__K;d*h2U!(,s2#Bu8JLSfUR^C=*>Lj'j&0nWcp1#;&8roaE(L9A6]4>(\nk3Gtf*>_qo;YX@90o%[iCi'd^!ht@_<kK19u,n,jQ+flA35)[MuN^hBCZeB+:SkJP@W.`%@@)-5I4hUh(iQF*D[!A$5#Pj<"A&j;d-bk7r5F*;O=nq9rMO41NMtuT5LAAU9j%]Gu`Rp\oH%<@KYl;2Q0#%^H*^bQ\TKj/VA4GBmur"CE18M&0Yn<TW`QQt<Z]O&8k/st'b'@!f9[b5R0B%lhfO!HbM_Ifo_b9U&JWIHZ$9#9Lep-b\r$GWp?1M==?=<I0f!`D39"73/81fPhV.jBWO%#hFZb=!%#H1sjA.hTiBd5gif\,!1+@-1lom(;fF]=], {
                                BW[0x52],
                                BW[0x53],
                                BW[0x54],
                                BW[0x55],
                                BW[0X56],
                                BW[0x57],
                                BW[88],
                                BW[89]
                            }, [=[Y5MetL=V275YiqHY0q`hc+@mP<^Y*Lr?%1+D1t!]:9cY^eJ1a>RGf19P<.!Q.2/E['?@9-U]9bSj#eg)4%=P#31**N,OmT)`h[i5#n-`4.ARQ4t3h$1r&tQAN'_GQIR"1q=H]2TKpsKn5`?`^70%cm^`]8":=H,\`TFW9t]/""Vjr:K6FlQP5B,et>&Qt6,kr&d"M_T<&6cr9k@d*.UM.Z5RSSq(-]AP!9I0>5X/XkmKH)t?f2s$/V&8#QaFbsFK?P(>W+&o*i"M+aQuWdBNS,1W_6KY;110kOZ@#TqRH;YaehLTQuL_1iFl\H:76FJdEogu'OKW^KSj/,)!b$Wafb-6qgC?sie%.T+9N<^0kGM'b^HH$.ES>1?Z]Zc-1]p=!N<K-N5>saoC@n9!Mr.?s_mE,$&<J$\WM6S3lZ,`N;#XfM+3n1C\@Yhk,MtqN=1hRC/N2al?jOK`^s^;(FpoX)$<S8'IO534CPpFntFh&N?0u)2Si#X)fKcR\_XHN>)d1g;'3>&X3052V9"&_=Pah%W]r.PGYt""-)ri9lgcrirD"_Pem8]U(eMZMd7W+N-]6Vb$(,!Gjt_kEm5_IlZ/*34E:iZZ;*N9jA;qdrIXeDp!nREG.@S5;]Fkci#:SdCpPp%2?p>Ziq9J/R+"F.(PDeM_itUr5cLn<$;h"a2Mf:.n8tn!$#<u=,\Xir!kn;UM)%;&W2#.Y\ndN;!*\[FE7dA\e7gf.mm=apmX^IN4`D7cTZ[85T?E]-l(:0"4eHUNU%`^B0]u:8c9<<tFENJ=kUpZ>2tD.(3jVqXWK,nXXdEZG#E-tLNQal38i6r>KkYEP4(\[Q7K_1_P@]8j_8ATnn@9=!6p&9hqiXcT'emgOUj;1<,&MflP#l)6dDF(%i(Sf:JF5%B(h\qi4m_%1WhujI_Y@iX?l]=], {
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
                                local GJ, Gl, GL, Gg, Gj, Gn = Bu["type"], "number", "string", Bu["string"]["char"], Bu["string"]["byte"], Bu["table"]["concat"];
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
                                        if #Gi ~= 0x2 or not Po["admit"](Gi, Gs, Gc, Gt, PN) then
                                            return nil;
                                        end;
                                        GA[Gc] = Gt;
                                        return true;
                                    end;
                                    if #Gi ~= 10 then
                                        return nil;
                                    end;
                                    local GR = Po["resolve"](Gi, Gs, Gc, Gt, PN);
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
                            for dp, dx in Bu["ipairs"]({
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
                            local dA;
                            do
                                local dU, dm, dv, dh = Bu["pcall"], Bu["select"], Bu["error"], Bu["type"];
                                if dh(Bu["string"]) ~= "table" or dh(Bu["table"]) ~= "table" then
                                    dv("Voltfuscator: C064", 0);
                                end;
                                local du, dD, dW, da = Bu["string"]["byte"], Bu["string"]["sub"], Bu["table"]["concat"], Bu["string"]["char"];
                                local dT, dH, dP, dG, dd, dy = Bu["setmetatable"], Bu["getmetatable"], Bu["rawget"], Bu["rawset"], Bu["rawequal"], Bu["xpcall"];
                                do
                                    local dI = {
                                        dU,
                                        dm,
                                        du,
                                        dD,
                                        dW,
                                        da,
                                        dT,
                                        dH,
                                        dP,
                                        dG,
                                        dd,
                                        dy
                                    };
                                    for dr = 1, 0Xc do
                                        if dh(dI[dr]) ~= "function" then
                                            dv("Voltfuscator: C064", 0);
                                        end; 
                                    end; 
                                end;
                                local yN, yf, yM = dU(function()
                                    local dK = true;
                                    local dk = 53369;
                                    do
                                        local dX, dq, dN = {}, {}, {};
                                        local df = 0;
                                        local function dM()
                                            df = df + 1;
                                            return dq; 
                                        end;
                                        dT(dX, {
                                            ["__index"] = dM,
                                            ["__newindex"] = dM,
                                            ["__metatable"] = dq
                                        });
                                        dG(dX, dq, dN);
                                        local dY = dd(dP(dX, dq), dN) and (dP(dX, dN) == nil and (df == 0 and (not dd(dX, dq) and (dH(dX) == dq and (dX[dN] == dq and df == 1)))));
                                        local dQ, dJ = dy(function()
                                            dv(dX, 0); 
                                        end, function(dS)
                                            df = df + 1;
                                            if dS == dX then
                                                return dN;
                                            end; 
                                        end);
                                        dY = dY and (not dQ and (dJ == dN and df == 0x2));
                                        dK = dK and dY;
                                        if dY then
                                            dk = (dk * 0x46 + 2526) % 125881;
                                        end; 
                                    end;
                                    do
                                        local dl = Bu["coroutine"];
                                        local dL = true;
                                        if Bu["type"](dl) == "table" and (Bu["type"](dl["create"]) == "function" and (Bu["type"](dl["resume"]) == "function" and (Bu["type"](dl["yield"]) == "function" and Bu["type"](dl["status"]) == "function"))) then
                                            local dg, dj = {}, {};
                                            local dt = dl["create"](function(dn)
                                                local ds, dc = dl["yield"](dn, dg);
                                                return ds, dc; 
                                            end);
                                            local dO, de, dC = dl["resume"](dt, dj);
                                            local dF, dZ, di = dl["resume"](dt, dg, dj);
                                            dL = dO and (de == dj and (dC == dg and (dF and (dZ == dg and (di == dj and dl["status"](dt) == "dead")))));
                                        end;
                                        dK = dK and dL;
                                        if dL then
                                            dk = (dk * 125 + 0Xa5e) % 125881;
                                        end; 
                                    end;
                                    do
                                        local dR, dE, dw = {}, {}, {};
                                        local yV = 0;
                                        local function yB(...)
                                            return {
                                                ["n"] = dm("#", ...),
                                                ...
                                            }; 
                                        end;
                                        dT(dR, {
                                            ["__call"] = function(yb, yp, yx, yA)
                                                yV = yV + 1;
                                                if yb ~= dR or yp ~= dE or yx ~= nil or yA ~= dw then
                                                    dv(dR, 0);
                                                end;
                                                return dE, nil, dw, nil; 
                                            end
                                        });
                                        local yU = yB(dU(dR, dE, nil, dw));
                                        local ym = yB(dU(function()
                                            return dR(dE, nil, dw); 
                                        end));
                                        local yv = yB(dU(function()
                                            dv(dw, 0); 
                                        end));
                                        local yh = yV == 2 and (yU["n"] == 0x5 and (yU[1] == true and (yU[0x2] == dE and (yU[0x3] == nil and (yU[0X4] == dw and (yU[5] == nil and (ym["n"] == 0X5 and (ym[1] == true and (ym[2] == dE and (ym[0X3] == nil and (ym[0X4] == dw and (ym[5] == nil and (yv["n"] == 2 and (yv[1] == false and yv[0X2] == dw))))))))))))));
                                        dK = dK and yh;
                                        if yh then
                                            dk = (dk * 0X48 + 5275) % 125881;
                                        end; 
                                    end;
                                    do
                                        local yu = dW({
                                            dD("UXPTCS", 0x4, 0x5),
                                            dD("UXPTCS", 1, 1)
                                        }, "");
                                        local yD, yW = du("UXPTCS", 0x4, 5);
                                        local ya, yT = {}, {};
                                        local yH, yP = dm(-0X2, ya, nil, yT);
                                        local yG = yu == "TCU" and (yD == 0X54 and (yW == 0X43 and (yH == nil and (yP == yT and dW({
                                            "skip",
                                            "a",
                                            "b",
                                            "skip"
                                        }, ":", 0x2, 0X3) == "a:b"))));
                                        dK = dK and yG;
                                        if yG then
                                            dk = (dk * 167 + 0X194f) % 0X1ebb9;
                                        end; 
                                    end;
                                    do
                                        local yd = {};
                                        local yI, yr, yK, yk = dU(function(yy)
                                            return yy, nil, yy; 
                                        end, yd);
                                        local yX, yq = dU(function()
                                            dv(yd, 0); 
                                        end);
                                        local yo = yI and (yr == yd and (yK == nil and (yk == yd and (dm("#", yr, yK, yk) == 0x3 and (not yX and yq == yd)))));
                                        dK = dK and yo;
                                        if yo then
                                            dk = (dk * 0xc2 + 0X400) % 0x1ebb9;
                                        end; 
                                    end;
                                    return dK, dk; 
                                end);
                                if not yN or not yf or yM ~= 49444 then
                                    dv("Voltfuscator: C064", 0);
                                end;
                                dA = {
                                    yM,
                                    du,
                                    da,
                                    dW
                                }; 
                            end;
                            local yY = dA[1] + 1;
                            local yS = {};
                            for yQ = 1, 0x8 do
                                yY = yY * 0Xbc8f % BW[0X44];
                                yS[yQ] = dA[0x3](0x21 + (dA[2](">p6j$]T[", yQ) - 33 - yY % 0X5e) % 0x5e); 
                            end;
                            yS = dA[0x4](yS);
                            return ({
                                ["PNIXWWEC"] = function(...)
                                    do
                                        local yg = (function()
                                            local yJ = ae;
                                            if Bu["type"](yJ) == "function" then
                                                local yl, yL = Bu["pcall"](function()
                                                    return yJ(); 
                                                end);
                                                if yl and Bu["type"](yL) == "table" then
                                                    return yL;
                                                end;
                                            end;
                                            if Bu["type"](aF) == "table" then
                                                return aF;
                                            end;
                                            if Bu["type"](aC) == "table" then
                                                return aC;
                                            end;
                                            Bu["error"]("Voltfuscator: C014", 0); 
                                        end)();
                                        if false then
                                            Bu["error"]("Voltfuscator: C076", 0);
                                        end;
                                        yg["__voltfuscator_GbxebHcLYbZjEF"] = nil; 
                                    end;
                                    return function(yj, yn, ys, yc, yt, yO)
                                        local ye, yC;
                                        local rd, ry = (function()
                                            ye = BW[99];
                                            yC = BW[100];
                                            local yF, yZ = {}, {};
                                            local yi = "\187k\212\212QK\137\161\025\138\190?\005:\0273S\194\168o\006\022\148{kg\235\004fq, \135\172\241d!.n\187\007:\201Ub(\027K\214\229\237h\197}\006\207\169YA\224t\023z\198p\1975\213\240\181cM\031\214K\142\175\017jD5t\138\181\016\192\193k~\132\181\158\130\223\238\150k\192\170\211\196\144\017G\230U\031\163{\153,EJ=\199\155`W\223/\131\206\166\196\254O\153\156\006\235\130A\013\129/wT\2388\168\160\144\016\001 \203.\245u\163\206\216\206\187\209\215\008\159\007\028\208\021\223\225\028\168\128*\177Z%\169\210m\222L!\189^\207.\154j\170;\208\1327|\245\180V@\147/$\031\163\009\218\227\175~\1813\141\027\025\000C\130\131f\028\191\031\200\2120\189%[\193\1981\187\164\152\005C\172\208H\221\245\155F\217'\014\012\254\179Uz\183\007\230\026\212\187L\143\151\245H\193\013\133[@0\255\016!I\245K\201\236\228\211\214s\166\201%Go\168fx'\245\186p2\135H~\1635<\209\182\1844{9\155\000A\140\131\247\2328%\1690\224W\199\180\244\214\008<\201\128\130\248\014\247\216\220\025P\168?\129\184'b)\142\163\139\183\008y\169Z\212 \176O;(\215\201j\193\1771\157#iU\127i\164Y6\140G\209\156\248\250}\217)\150;\135\027{\252\023\024\230\252\137\180Pi\237|\245\245\212\219\019'\190\015\171:\219#\127#\208\204\238}\0069\005\011\253O\202\249|\229\016\169\182\014=\128\015\233Q\162[\009\148x\147\155t\136\222.\200\233;]3c\020j\141\156 \008%\237\173\185=\186\237\014\238'\136<\218\181\009\233\209\188[]\254\207uq\127\254\241W7%\214H\130\173+H\003\092Q\196\156\188\028\163\196\190\249\169P\017\170Ct\003\190\016\215t\129\024N&\196\002\140\206a(\242\177\181\019\174B\147\159i/`\006\187T\203:I\0016\026g\160\143\220\016\017 p$!eP\1961\240v#E{\1997IHhp\244\151\1908\222\210\212\189\000\174\250<}\245\173\171\161O\139\203!s)\244\219\003\239%\144\186\134\209\008e<\2285J\170e\230 \138\171\222\196;q\014|\159\203.\194:\169q\190{\218\004\242\151/b\214\235\001_\232\248\023_s\211\254\177\232\229<V\185\003|\247p\158\203\021\017j\146JrV>/z\022Y\178I6\186\166D\007\176H\000\237G\027\186 f\026\230 \006\157\092\034\130\026\250\164D\206\241\239\161+'\161\173\176\162k\152(U\223\250\175Z\020\196\014wS;\2283\188\020\001\182\182\130\234\203\187\254\200\179\166\138\201\253\134\173\251\194\193Y'\200\021\2512\162\209\180\2526uu]o\230c\187A\168\130.\186i\211\183\228hp\130q\227";
                                            local yR, yE, yw = 1, 0x1505, BW[0X63];
                                            local function IV()
                                                if yR > #yi then
                                                    Bu["error"]("Voltfuscator: C050", 0);
                                                end;
                                                yw = yw * 0Xbc8f % BW[0X44];
                                                local IB = (Bu["string"]["byte"](yi, yR) - yw % 256) % 0x100;
                                                if yR <= #yi - 4 then
                                                    yE = (yE * 0x21 + IB) % BW[68];
                                                end;
                                                yR = yR + 1;
                                                return IB; 
                                            end;
                                            local function Ib()
                                                local Ip, Ix = 0, 1;
                                                while yR <= #yi - 0x4 do
                                                    local IA = IV();
                                                    Ip = Ip + IA % 0x80 * Ix;
                                                    if IA < 0X80 then
                                                        return Ip;
                                                    end;
                                                    Ix = Ix * 128;
                                                    if Ix > 9.007199254741e+15 then
                                                        Bu["error"]("Voltfuscator: C050", 0);
                                                    end; 
                                                end;
                                                Bu["error"]("Voltfuscator: C050", 0); 
                                            end;
                                            for IU = 1, Ib() do
                                                local Im, Iv, Ih = Ib(), Ib(), Ib();
                                                local Iu = {
                                                    Iv,
                                                    Ih,
                                                    {}
                                                };
                                                yF[Im] = Iu;
                                                yZ[Im] = {
                                                    Iv,
                                                    Ih
                                                };
                                                for ID = 1, Ib() do
                                                    local IW = Ib();
                                                    local Ia = {};
                                                    for IT = 1, Ib() do
                                                        local IH = Ib();
                                                        Ia[IT] = IH % 0x2 == 0 and IH / 0X2 or -(IH + 1) / 0X2; 
                                                    end;
                                                    Iu[0X3][IW] = Ia; 
                                                end; 
                                            end;
                                            local IP = 0;
                                            for IG = 1, 4 do
                                                IP = IP * 256 + IV(); 
                                            end;
                                            if yR ~= #yi + 1 or yE ~= IP then
                                                Bu["error"]("Voltfuscator: C050", 0);
                                            end;
                                            return function(Id, Iy, II, Ir, IK)
                                                local Ik = Bu["type"];
                                                local IX = -1;
                                                local Iq, Io;
                                                local IN = {
                                                    [0x83] = true,
                                                    [253] = true,
                                                    [0x2] = true,
                                                    [130] = true,
                                                    [0x67] = true,
                                                    [0X2d] = true,
                                                    [0x49] = true,
                                                    [92] = true,
                                                    [0X73] = true,
                                                    [198] = true,
                                                    [0xe7] = true,
                                                    [0xfe] = true,
                                                    [0X94] = true,
                                                    [0x80] = true,
                                                    [255] = true,
                                                    [0xd4] = true,
                                                    [0Xcc] = true,
                                                    [0X9e] = true,
                                                    [0X26] = true,
                                                    [0Xa0] = true,
                                                    [0xad] = true,
                                                    [222] = true,
                                                    [19] = true,
                                                    [159] = true,
                                                    [0x6d] = true,
                                                    [0x35] = true,
                                                    [11] = true,
                                                    [0xdc] = true,
                                                    [0X3d] = true,
                                                    [0X48] = true,
                                                    [0x2c] = true,
                                                    [0xe1] = true
                                                };
                                                local function If(IM, IY, IS, IQ)
                                                    if not IN[IY] or IX == IM then
                                                        return Ir("Voltfuscator: C058");
                                                    end;
                                                    IX = IM;
                                                    local IJ, Il = IQ[1], IQ[2];
                                                    IQ[1], IQ[2], IQ[0X3] = nil, nil, nil;
                                                    if IY == 0X83 then
                                                        Iq = IS[0x5] + 0x28;
                                                        if not (IJ == Il) then
                                                            Iq = IS[5] + 432;
                                                        end;
                                                    elseif IY == 0Xfd then
                                                        Iq = IS[0X5] + 0x24;
                                                        if not (IJ == Il) then
                                                            Iq = IS[5] + 0x38;
                                                        end;
                                                    elseif IY == 0x2 then
                                                        if not (IJ == Il) then
                                                            Iq = IS[5] + 0X1e4;
                                                        else
                                                            Iq = IS[0x5] + 0X14;
                                                        end;
                                                    elseif IY == 0x82 then
                                                        if not not IJ then
                                                            Iq = IS[0X5] + -16;
                                                        else
                                                            Iq = IS[0X5] + 16;
                                                        end;
                                                    elseif IY == 0x67 then
                                                        Iq = IS[5] + 0X10;
                                                        if not not not IJ then
                                                            Iq = IS[5] + -0X22c;
                                                        end;
                                                    elseif IY == 0x2d then
                                                        Iq = IS[5] + 0Xc;
                                                        if not (IJ == Il) then
                                                            Iq = IS[0x5] + -80;
                                                        end;
                                                    elseif IY == 73 then
                                                        Iq = IS[5] + 0xc;
                                                        if not (IJ == Il) then
                                                            Iq = IS[5] + -0X5c;
                                                        end;
                                                    elseif IY == 92 then
                                                        if not (IJ <= Il) then
                                                            Iq = IS[5] + -0X158;
                                                        else
                                                            Iq = IS[0X5] + 0xc;
                                                        end;
                                                    elseif IY == 115 then
                                                        Iq = IS[5] + 0xc;
                                                        if not (IJ == Il) then
                                                            Iq = IS[0x5] + 128;
                                                        end;
                                                    elseif IY == 198 then
                                                        if not not not IJ then
                                                            Iq = IS[0X5] + -888;
                                                        else
                                                            Iq = IS[0X5] + 0x8;
                                                        end;
                                                    elseif IY == 0Xe7 then
                                                        Iq = IS[0x5] + 8;
                                                        if not not not IJ then
                                                            Iq = IS[0x5] + -0x264;
                                                        end;
                                                    elseif IY == 254 then
                                                        if not (IJ == Il) then
                                                            Iq = IS[5] + 40;
                                                        else
                                                            Iq = IS[0x5] + 0x8;
                                                        end;
                                                    elseif IY == 0x94 then
                                                        if not (IJ < Il) then
                                                            Iq = IS[0X5] + -256;
                                                        else
                                                            Iq = IS[5] + 8;
                                                        end;
                                                    elseif IY == 0x80 then
                                                        if not not not IJ then
                                                            Iq = IS[5] + -0x84;
                                                        else
                                                            Iq = IS[0x5] + 0X8;
                                                        end;
                                                    elseif IY == 0Xff then
                                                        Iq = IS[5] + 0x8;
                                                        if not not not IJ then
                                                            Iq = IS[0x5] + 960;
                                                        end;
                                                    elseif IY == 0Xd4 then
                                                        if not not not IJ then
                                                            Iq = IS[0x5] + -284;
                                                        else
                                                            Iq = IS[0x5] + 0x8;
                                                        end;
                                                    elseif IY == 204 then
                                                        if not not not IJ then
                                                            Iq = IS[0X5] + -0Xe4;
                                                        else
                                                            Iq = IS[5] + 0x8;
                                                        end;
                                                    elseif IY == 0x9e then
                                                        if not (IJ == Il) then
                                                            Iq = IS[0x5] + 516;
                                                        else
                                                            Iq = IS[0x5] + 0x8;
                                                        end;
                                                    elseif IY == 38 then
                                                        if not not not IJ then
                                                            Iq = IS[0X5] + -0Xc;
                                                        else
                                                            Iq = IS[0X5] + 0x8;
                                                        end;
                                                    elseif IY == 0xa0 then
                                                        if not (IJ == Il) then
                                                            Iq = IS[5] + 768;
                                                        else
                                                            Iq = IS[5] + 8;
                                                        end;
                                                    elseif IY == 0Xad then
                                                        Iq = IS[5] + 8;
                                                        if not (IJ == Il) then
                                                            Iq = IS[0x5] + 264;
                                                        end;
                                                    elseif IY == 0Xde then
                                                        if not not not IJ then
                                                            Iq = IS[0X5] + 0X214;
                                                        else
                                                            Iq = IS[5] + 8;
                                                        end;
                                                    elseif IY == 0X13 then
                                                        Iq = IS[5] + 8;
                                                        if not (IJ == Il) then
                                                            Iq = IS[0x5] + 736;
                                                        end;
                                                    elseif IY == 0X9f then
                                                        Iq = IS[0x5] + 0X8;
                                                        if not not not IJ then
                                                            Iq = IS[5] + 0x270;
                                                        end;
                                                    elseif IY == 0X6d then
                                                        Iq = IS[5] + 0X8;
                                                        if not (IJ < Il) then
                                                            Iq = IS[5] + 100;
                                                        end;
                                                    elseif IY == 53 then
                                                        Iq = IS[0X5] + 0x8;
                                                        if not (IJ < Il) then
                                                            Iq = IS[0X5] + -0X158;
                                                        end;
                                                    elseif IY == 11 then
                                                        Iq = IS[5] + 0x8;
                                                        if not (IJ == Il) then
                                                            Iq = IS[5] + 0X24;
                                                        end;
                                                    elseif IY == 220 then
                                                        if not not not IJ then
                                                            Iq = IS[5] + 324;
                                                        else
                                                            Iq = IS[0X5] + 0x8;
                                                        end;
                                                    elseif IY == 0X3d then
                                                        Iq = IS[5] + 8;
                                                        if not (IJ == Il) then
                                                            Iq = IS[0x5] + -536;
                                                        end;
                                                    elseif IY == 0X48 then
                                                        if not (IJ == Il) then
                                                            Iq = IS[0x5] + -0X2e8;
                                                        else
                                                            Iq = IS[0x5] + 0X8;
                                                        end;
                                                    elseif IY == 44 then
                                                        if not not not IJ then
                                                            Iq = IS[0x5] + 204;
                                                        else
                                                            Iq = IS[0x5] + 0x8;
                                                        end;
                                                    elseif IY == 0Xe1 then
                                                        Iq = IS[0x5] + 0X8;
                                                        if not not not IJ then
                                                            Iq = IS[5] + -0X30c;
                                                        end;
                                                    else
                                                        return Ir("Voltfuscator: C058");
                                                    end;
                                                    Io = IS[0x3];
                                                    IQ[3] = Iq;
                                                    return 0; 
                                                end;
                                                local function IL(Ig, Ij, In, Is)
                                                    if not II[1] or not IN[In] or IX ~= Ig or Io ~= Ij or Iq ~= Is then
                                                        return Ir("Voltfuscator: C031");
                                                    end;
                                                    Iq, Io = nil, nil;
                                                    return 0; 
                                                end;
                                                local function Ic(It, IO)
                                                    if IO == nil then
                                                        return nil;
                                                    end;
                                                    if Ik(IO) ~= "number" or IO % 1 ~= 0 or IO < 1 or IO > It[0X4] then
                                                        return Ir("Voltfuscator: C058");
                                                    end;
                                                    local Ie = IO * 131 % 0xfff1;
                                                    local IC = It[0x6][IO];
                                                    if IC == nil then
                                                        IC = IK(It[0x3], IO) + It[0Xf] + Ie;
                                                        It[0X6][IO] = IC;
                                                    end;
                                                    return IC - Ie; 
                                                end;
                                                local function IF(IZ, Ii, IR, IE, Iw)
                                                    local rV = Id[1];
                                                    if not II[1] or not rV or IZ ~= Id[0x2] then
                                                        return Ir("Voltfuscator: C058");
                                                    end;
                                                    if Iq and IZ ~= IX then
                                                        if rV[0x5] ~= Iq then
                                                            return Ir("Voltfuscator: C031");
                                                        end;
                                                        Iq, Io = nil, nil;
                                                    end;
                                                    local rB, rb, rp, rx, rA, rU, rm, rv, rh = Iy();
                                                    if rh ~= false or rB ~= rV[0x5] or rb ~= rV[1] - rV[15] then
                                                        return Ir("Voltfuscator: C059");
                                                    end;
                                                    local ru = yF[rb];
                                                    local rD = ru and ru[3][Ii];
                                                    if not rD or IE ~= nil or Iw ~= nil then
                                                        return Ir("Voltfuscator: C058");
                                                    end;
                                                    if rD[1] == -0X3 then
                                                        if Ik(IR) ~= "table" then
                                                            return Ir("Voltfuscator: C058");
                                                        end;
                                                        return If(IZ, rb, rV, IR);
                                                    elseif rD[1] == -1 then
                                                        if Ik(IR) ~= "number" then
                                                            return Ir("Voltfuscator: C058");
                                                        end;
                                                        Ii, IR = IR, nil;
                                                    else
                                                        if IR ~= nil then
                                                            return Ir("Voltfuscator: C058");
                                                        end;
                                                        Ii, IR, IE, Iw = rD[1], rD[0x2], rD[3], rD[4];
                                                    end;
                                                    if Ii == nil then
                                                        if not rV[0X7] then
                                                            local rW, ra, rT, rH = IK(rV[0X3]);
                                                            rV[7], rV[0x8], rV[0x9], rV[10] = rW, ra + rV[0Xf], rT + rV[15], rH + rV[15];
                                                        end;
                                                        return {
                                                            rV[7],
                                                            rV[0x8],
                                                            rV[0x9],
                                                            rV[10]
                                                        };
                                                    end;
                                                    if Ik(Ii) ~= "number" or Ii % 1 ~= 0 or Ii < 0 or Ii > rV[0X4] then
                                                        return Ir("Voltfuscator: C058");
                                                    end;
                                                    if Ii == 0 then
                                                        return {
                                                            rV[0X7]
                                                        };
                                                    end;
                                                    if rU ~= rV[0X7] then
                                                        return Ir("Voltfuscator: C059");
                                                    end;
                                                    local rP = Ii * 131 % 65521;
                                                    local rG = rV[0X6][Ii];
                                                    if rG == nil then
                                                        rG = IK(rV[0X3], Ii) + rV[0xf] + rP;
                                                        rV[6][Ii] = rG;
                                                    end;
                                                    rG = rG - rP;
                                                    if IR ~= nil then
                                                        return {
                                                            rG,
                                                            Ic(rV, IR),
                                                            Ic(rV, IE),
                                                            Ic(rV, Iw)
                                                        };
                                                    end;
                                                    return {
                                                        rG
                                                    }; 
                                                end;
                                                return IF, false, IL; 
                                            end, yZ; 
                                        end)();
                                        return (function()
                                            local rI, rr;
                                            local rK = {};
                                            local rk = {
                                                true
                                            };
                                            local rX, rq, ro = Bu["error"], Bu["next"], Bu["rawset"];
                                            local rN = false;
                                            local rf = Bu["setmetatable"]({}, {
                                                ["__mode"] = "k"
                                            });
                                            local function rz(rM)
                                                rf[rM] = true;
                                                return rM; 
                                            end;
                                            local function rY(rS, rQ)
                                                if not rN then
                                                    rN = true;
                                                    rk[1] = false;
                                                    for rJ in rq, rf do
                                                        for rl in rq, rJ do
                                                            ro(rJ, rl, nil); 
                                                        end; 
                                                    end;
                                                end;
                                                rX(rS, rQ or 0); 
                                            end;
                                            rk[2] = rY;
                                            local rZ, ri, rR, rE, rw = (function(...)
                                                return BW[0X65], 106, BW[0x66], BW[0x67], (function()
                                                    local rL = Bu["math"]["floor"];
                                                    return function(rg, rj, rn, rs, rc, rt, rO)
                                                        local re = (rL(rg / 0X2) - rj) % BW[0x68] - rn - rg % 0X2 * 0X100;
                                                        local rC = (re % 0x100000 - rs % 0x100000 - rc * 0x101) % 0x100000;
                                                        if rt == 0 then
                                                            return nil;
                                                        end;
                                                        rC = rC % rt;
                                                        local rF = (rL(re / 0X100000) - 1 - rs - rc * 65537 - rC * 131) % BW[68];
                                                        rF = (rF - BW[0x69]) % BW[0x44];
                                                        rF = rF % 0X20000 * 0x4000 + rL(rF / 0x20000);
                                                        return rF, rC + 1; 
                                                    end; 
                                                end)(); 
                                            end)();
                                            local KV = yc;
                                            local KB, Kb, Kp, Kx, KA, KU, Km = Bu["string"]["byte"], Bu["string"]["char"], Bu["table"]["concat"], Bu["math"]["floor"], Bu["type"], Bu["setmetatable"], Bu["tostring"];
                                            local Kv = {};
                                            for Kh = 0, 0Xff do
                                                Kv[Kh] = Kb(Kh); 
                                            end;
                                            local function Ku(KD, KW)
                                                while KW > 1 do
                                                    local Ka = 0;
                                                    for KT = 1, KW, 0X8 do
                                                        Ka = Ka + 1;
                                                        KD[Ka] = KD[KT] .. (KT + 1 <= KW and KD[KT + 1] or "") .. (KT + 0x2 <= KW and KD[KT + 2] or "") .. (KT + 0X3 <= KW and KD[KT + 0x3] or "") .. (KT + 0X4 <= KW and KD[KT + 0X4] or "") .. (KT + 5 <= KW and KD[KT + 5] or "") .. (KT + 0X6 <= KW and KD[KT + 6] or "") .. (KT + 7 <= KW and KD[KT + 7] or ""); 
                                                    end;
                                                    KW = Ka; 
                                                end;
                                                return KD[1] or ""; 
                                            end;
                                            local function KH(KP, KG, Kd)
                                                local Ky, KI, Kr, KK = KB, Kb, Kp, Kx;
                                                if KA(KP) ~= "string" or #KP < 0X9 or KA(KG) ~= "number" then
                                                    rY("Voltfuscator: C024", 0);
                                                end;
                                                KG = KG % BW[0x44];
                                                Kd = Kd or 0;
                                                local Kk = KK(Kd / 0X36);
                                                local KX = KK(Kd / 9) % 0X6;
                                                local Kq = KX == 0 and 1 or KX == 1 and 0X5 or KX == 2 and 7 or KX == 0X3 and 2 or KX == 0X4 and 4 or 0X8;
                                                local Ko = Kd % 0x3 == 0 and 0xbc8f or Kd % 0X3 == 1 and 0x41a7 or 69621;
                                                local KN = 1;
                                                KG = KG * Ko % BW[0X44];
                                                local Kf = (Ky(KP, KN) - KG % 256) % 256;
                                                local KM = (Kf % 0X9 - Kd % 0x9) * Kq % 0x9;
                                                if KM == 0 then
                                                    return nil;
                                                elseif KM == 1 then
                                                    return false;
                                                elseif KM == 0x2 then
                                                    return true;
                                                elseif KM == 0x4 then
                                                    return 1 / 0;
                                                elseif KM == 0x5 then
                                                    return -1 / 0;
                                                elseif KM == 6 then
                                                    return 0 / 0;
                                                elseif KM == 0x7 then
                                                    return -1 / (1 / 0);
                                                elseif KM == 0X3 then
                                                    local KY;
                                                    do
                                                        KN = KN + 1;
                                                        KG = KG * Ko % BW[68];
                                                        local KS = (Ky(KP, KN) - KG % 256) % 256;
                                                        KN = KN + 1;
                                                        KG = KG * Ko % BW[0X44];
                                                        local KQ = (Ky(KP, KN) - KG % 0x100) % 0x100;
                                                        KN = KN + 1;
                                                        KG = KG * Ko % BW[0X44];
                                                        local KJ = (Ky(KP, KN) - KG % 0x100) % 0X100;
                                                        KN = KN + 1;
                                                        KG = KG * Ko % BW[0X44];
                                                        local Kl = (Ky(KP, KN) - KG % 0X100) % 0X100;
                                                        if Kk % 2 == 1 then
                                                            KY = Kl + KJ * 0x100 + KQ * 65536 + KS * BW[0x49];
                                                        else
                                                            KY = KS + KQ * 256 + KJ * 0x10000 + Kl * BW[73];
                                                        end; 
                                                    end;
                                                    KY = KY % (#KP - 0x4);
                                                    local KL = {};
                                                    for Kg = 1, KY do
                                                        KN = KN + 1;
                                                        KG = KG * Ko % BW[0X44];
                                                        KL[Kg] = Kv[(Ky(KP, KN) - KG % 0X100) % 0X100]; 
                                                    end;
                                                    local Kj = Ku(KL, KY);
                                                    return Kj;
                                                end;
                                                local Kn, Ks;
                                                do
                                                    KN = KN + 1;
                                                    KG = KG * Ko % BW[0x44];
                                                    local Kc = (Ky(KP, KN) - KG % 0x100) % 256;
                                                    KN = KN + 1;
                                                    KG = KG * Ko % BW[0X44];
                                                    local Kt = (Ky(KP, KN) - KG % 0x100) % 0x100;
                                                    KN = KN + 1;
                                                    KG = KG * Ko % BW[0x44];
                                                    local KO = (Ky(KP, KN) - KG % 0X100) % 0x100;
                                                    KN = KN + 1;
                                                    KG = KG * Ko % BW[68];
                                                    local Ke = (Ky(KP, KN) - KG % 0X100) % 0x100;
                                                    if Kk % 2 == 1 then
                                                        Kn = Ke + KO * 0x100 + Kt * 0x10000 + Kc * BW[0x49];
                                                    else
                                                        Kn = Kc + Kt * 256 + KO * 65536 + Ke * BW[73];
                                                    end; 
                                                end;
                                                do
                                                    KN = KN + 1;
                                                    KG = KG * Ko % BW[0x44];
                                                    local KC = (Ky(KP, KN) - KG % 0x100) % 0X100;
                                                    KN = KN + 1;
                                                    KG = KG * Ko % BW[0X44];
                                                    local KF = (Ky(KP, KN) - KG % 0x100) % 256;
                                                    KN = KN + 1;
                                                    KG = KG * Ko % BW[0X44];
                                                    local KZ = (Ky(KP, KN) - KG % 256) % 256;
                                                    KN = KN + 1;
                                                    KG = KG * Ko % BW[0x44];
                                                    local Ki = (Ky(KP, KN) - KG % 0X100) % 256;
                                                    if Kk % 0x2 == 1 then
                                                        Ks = Ki + KZ * 256 + KF * 65536 + KC * BW[73];
                                                    else
                                                        Ks = KC + KF * 0X100 + KZ * 65536 + Ki * BW[73];
                                                    end; 
                                                end;
                                                if Kk >= 0x2 then
                                                    Kn, Ks = Ks, Kn;
                                                end;
                                                local KR = KK(Ks / 0x100000) % 0x800;
                                                local KE = Ks % 1048576 * BW[1] + Kn;
                                                local Kw;
                                                if KR == 2047 then
                                                    Kw = KE == 0 and 1 / 0 or 0 / 0;
                                                elseif KR == 0 then
                                                    Kw = KE * 4.9406564584125e-324;
                                                else
                                                    Kw = (1 + KE / BW[104]) * 0X2 ^ (KR - 0x3ff);
                                                end;
                                                if Ks >= BW[106] then
                                                    Kw = -Kw;
                                                end;
                                                return Kw; 
                                            end;
                                            local kV = ys(KV);
                                            if kV ~= rE then
                                                rY("Voltfuscator: C061", 0);
                                            end;
                                            local kB = {};
                                            for kb = 0, 0xff do
                                                kB[kb] = Kb(kb); 
                                            end;
                                            local function kp(kx, kA, kU, km, kv, kh, ku)
                                                if kA < 1 or kU < 0 or km < 0 or kA + Kx((kU + 3) / 4) * 0X5 - 1 > #kx then
                                                    rY("Voltfuscator: C036", 0);
                                                end;
                                                local kD = kv % 65521;
                                                local kW, ka, kT, kH = 5381, 0, 0, 1;
                                                local function kP()
                                                    if ka >= kU then
                                                        rY("Voltfuscator: C070", 0);
                                                    end;
                                                    if ka % 0x4 == 0 then
                                                        local kG = kA + Kx(ka / 4) * 5;
                                                        local kd, ky, kI, kr, kK = KB(kx, kG, kG + 4);
                                                        kT = ((((kd - 33) * 85 + ky - 0X21) * 85 + kI - 0x21) * 0X55 + kr - 33) * 0X55 + kK - 33;
                                                        kH = BW[0X49];
                                                    end;
                                                    local kk = Kx(kT / kH) % 0x100;
                                                    kH = kH / 0X100;
                                                    ka = ka + 1;
                                                    local kX = (kk - kv % 0x100) % 0x100;
                                                    kv = (kv * 0xbc8f + kk + kh + ka % 251) % BW[0x44];
                                                    kW = (kW * 33 + kX) % BW[0X44];
                                                    if ka == kU and kW ~= ku then
                                                        rY("Voltfuscator: C060", 0);
                                                    end;
                                                    return kX; 
                                                end;
                                                local kq = {};
                                                local ko, kN, kf, kM, kY = 0, 0, 0, 0, 0;
                                                local function kS()
                                                    if ko >= km then
                                                        rY("Voltfuscator: C038", 0);
                                                    end;
                                                    if kU == km then
                                                        ko = ko + 1;
                                                        return kP();
                                                    end;
                                                    local kQ;
                                                    if kM == 0 then
                                                        if kf == 0 then
                                                            kN = kP();
                                                            kf = 0X8;
                                                        end;
                                                        local kJ = kN % 0X2;
                                                        kN = Kx(kN / 0X2);
                                                        kf = kf - 1;
                                                        if kJ == 0 then
                                                            kQ = kP();
                                                        else
                                                            local kl = kP();
                                                            kY = kl + kP() * 256;
                                                            kM = kP() + 0X3;
                                                            if kY == 0 or kY > ko or ko + kM > km then
                                                                rY("Voltfuscator: C039", 0);
                                                            end;
                                                        end;
                                                    end;
                                                    if kM > 0 then
                                                        local kL = ko - kY + 1;
                                                        kQ = (kq[(kL - 1) % 0X10000 + 1] - (kD + kL * kh) % 256) % 256;
                                                        kM = kM - 1;
                                                    end;
                                                    ko = ko + 1;
                                                    kq[(ko - 1) % 65536 + 1] = (kQ + (kD + ko * kh) % 0X100) % 0X100;
                                                    return kQ; 
                                                end;
                                                local function kg()
                                                    local kj, kn = 0, 1;
                                                    while true do
                                                        if kn > 9.007199254741e+15 then
                                                            rY("Voltfuscator: C037", 0);
                                                        end;
                                                        local ks = kS();
                                                        kj = kj + ks % 128 * kn;
                                                        if ks < 128 then
                                                            return kj;
                                                        end;
                                                        kn = kn * 0X80; 
                                                    end; 
                                                end;
                                                local function kc(kt, kO)
                                                    local ke = {};
                                                    for kC = 1, kt do
                                                        local kF = kg();
                                                        ke[kC] = kO and (kF % 0x2 == 0 and kF / 2 or -(kF + 1) / 2) or kF; 
                                                    end;
                                                    return ke; 
                                                end;
                                                local function kZ()
                                                    local ki = kg();
                                                    if ki > km - ko then
                                                        rY("Voltfuscator: C041", 0);
                                                    end;
                                                    local kR = {};
                                                    for kE = 1, ki do
                                                        kR[kE] = kB[kS()]; 
                                                    end;
                                                    return Kp(kR); 
                                                end;
                                                local function kw()
                                                    if ko ~= km or ka ~= kU or kM ~= 0 then
                                                        return false;
                                                    end;
                                                    if kW ~= ku then
                                                        rY("Voltfuscator: C060", 0);
                                                    end;
                                                    kq = nil;
                                                    return kW; 
                                                end;
                                                return kg, kZ, kw, kc; 
                                            end;
                                            local XV, XB = {}, {};
                                            rz(XV);
                                            rz(XB);
                                            local function Xb(Xp)
                                                if Xp[1] < 1 or Xp[0x2] < 1 or Xp[0x3] < 1 or Xp[0x6] < 1 or Xp[6] >= BW[0X44] or not Xp[9] or Xp[0x9] % 1 ~= 0 or Xp[0x9] < 1 or Xp[0x9] > 1 then
                                                    rY("Voltfuscator: C047", 0);
                                                end;
                                                local Xx = XB[Xp[1]];
                                                if Xx then
                                                    local XA = XV[Xx];
                                                    for XU = 1, 0x9 do
                                                        if XA[XU] ~= Xp[XU] then
                                                            rY("Voltfuscator: C009", 0);
                                                        end; 
                                                    end;
                                                    return Xx;
                                                end;
                                                Xx = KU({}, {
                                                    ["__metatable"] = false,
                                                    ["__index"] = function()
                                                        rY("Voltfuscator: C068", 0); 
                                                    end,
                                                    ["__newindex"] = function()
                                                        rY("Voltfuscator: C069", 0); 
                                                    end
                                                });
                                                XV[Xx] = Xp;
                                                XB[Xp[1]] = Xx;
                                                return Xx; 
                                            end;
                                            local Xm, Xv, Xh, Xu = kp(yt, 1, 25, 0x19, rZ, ri, rR);
                                            local XD = Xu(0x9);
                                            local XW = Xm();
                                            if XW ~= 1 then
                                                rY("Voltfuscator: C049", 0);
                                            end;
                                            if not Xh() then
                                                rY("Voltfuscator: C028", 0);
                                            end;
                                            local Xa = Xb(XD);
                                            local XT, XH, XP = {}, {}, {};
                                            local XG, Xd = 0, 0;
                                            local Xy, XI = {}, 0;
                                            rz(XT);
                                            rz(XH);
                                            rz(XP);
                                            rz(Xy);
                                            local function Xr(XK, Xk, XX)
                                                local Xq = XK[0X12];
                                                local Xo, XN, Xf, Xz, XM, XY, XS, XQ, XJ, Xl, XL, Xg, Xj, Xn, Xs, Xc, Xt, XO, Xe, XC, XF = Xq[1], Xq[0x2], Xq[0x3], Xq[4], Xq[0x5], Xq[6], Xq[0x7], Xq[0x8], Xq[0X9], Xq[10], Xq[0xb], Xq[0xc], Xq[13], Xq[0xe], Xq[0xf], Xq[0X10], Xq[17], Xq[18], Xq[0x13], Xq[20], Xq[0x15];
                                                local XZ = ry;
                                                local Xi = Km({});
                                                local XR, XE = ye, yC;
                                                for Xw = 1, #Xi do
                                                    local qV = KB(Xi, Xw);
                                                    XR = (XR * 131 + qV) % BW[0X44];
                                                    XE = (XE * 0x1003f + qV + Xw) % BW[68]; 
                                                end;
                                                local qB, qb = XK[0x2], XK[0X8];
                                                local qp = {
                                                    [67] = 76,
                                                    [174] = 43,
                                                    [0X96] = 0xdf,
                                                    [186] = 0x68,
                                                    [0x6a] = 0xff,
                                                    [34] = 6,
                                                    [0x8b] = 0X5d,
                                                    [0Xbe] = 38,
                                                    [0X66] = 0Xd6,
                                                    [183] = 0Xa0,
                                                    [0xd1] = 0X49,
                                                    [0xd3] = 0Xad,
                                                    [68] = 0X1c,
                                                    [80] = 158,
                                                    [94] = 221,
                                                    [0x64] = 0X8c,
                                                    [187] = 0Xfd,
                                                    [85] = 90,
                                                    [0x15] = 0x80,
                                                    [0Xf6] = 0xc0,
                                                    [238] = 0xde,
                                                    [0X56] = 0xa,
                                                    [0X27] = 0x13,
                                                    [165] = 166,
                                                    [0X34] = 0xc7,
                                                    [96] = 0X4,
                                                    [0x14] = 0x9f,
                                                    [0x24] = 0X7,
                                                    [224] = 115,
                                                    [136] = 0X94,
                                                    [0x8e] = 0Xe8,
                                                    [0X53] = 0X2,
                                                    [0X38] = 0x6d,
                                                    [156] = 0x18,
                                                    [74] = 0x63,
                                                    [0X25] = 0x35,
                                                    [0Xd] = 129,
                                                    [66] = 11,
                                                    [207] = 0x69,
                                                    [0x61] = 126,
                                                    [0X3c] = 0Xdc,
                                                    [0xaa] = 0x7c,
                                                    [0x74] = 200,
                                                    [0X6b] = 0X86,
                                                    [0x97] = 5,
                                                    [0X90] = 0X99,
                                                    [0x7d] = 0x59,
                                                    [23] = 0X83,
                                                    [0Xac] = 0xd8,
                                                    [81] = 92,
                                                    [79] = 0xf8,
                                                    [98] = 0x82,
                                                    [0x30] = 61,
                                                    [0x3f] = 31,
                                                    [251] = 0x75,
                                                    [9] = 0X98,
                                                    [147] = 0xd4,
                                                    [0X36] = 0x10,
                                                    [0Xe9] = 0X48,
                                                    [0X2e] = 1,
                                                    [0X92] = 0x2d,
                                                    [0X72] = 0Xd0,
                                                    [0X23] = 163,
                                                    [0xaf] = 254,
                                                    [210] = 14,
                                                    [33] = 149,
                                                    [0X31] = 44,
                                                    [0X57] = 0x4e,
                                                    [227] = 0Xe7,
                                                    [193] = 0X2a,
                                                    [145] = 0xa8,
                                                    [65] = 0x19,
                                                    [0X9a] = 0Xfc,
                                                    [0x87] = 0xf5,
                                                    [161] = 0xc6,
                                                    [240] = 0xb5,
                                                    [0X1a] = 225,
                                                    [0Xe2] = 0x67,
                                                    [0x2f] = 0xbc,
                                                    [0] = 204,
                                                    [0X7b] = 84,
                                                    [111] = 88,
                                                    [0x4b] = 0x4c,
                                                    [250] = 43,
                                                    [108] = 0xdf,
                                                    [0Xa2] = 0X68,
                                                    [0X9b] = 0xff,
                                                    [219] = 6,
                                                    [0X8a] = 0x5d,
                                                    [0xca] = 0x26,
                                                    [119] = 214,
                                                    [0x1e] = 160,
                                                    [71] = 0X49,
                                                    [0Xe4] = 0xad,
                                                    [0x16] = 0x1c,
                                                    [0Xb4] = 158,
                                                    [0xd9] = 221,
                                                    [0X1d] = 140,
                                                    [40] = 253,
                                                    [177] = 0x5a,
                                                    [0x6e] = 128,
                                                    [189] = 0Xc0,
                                                    [0Xeb] = 0xde,
                                                    [197] = 0Xa,
                                                    [178] = 0x13,
                                                    [215] = 166,
                                                    [0X33] = 0Xc7,
                                                    [143] = 4,
                                                    [32] = 0X9f,
                                                    [0x76] = 0X7,
                                                    [0Xb9] = 0X73,
                                                    [0x89] = 0X94,
                                                    [0X7a] = 0xe8,
                                                    [247] = 0X2,
                                                    [179] = 109,
                                                    [0x8d] = 0X18,
                                                    [0Xf4] = 99,
                                                    [133] = 53,
                                                    [195] = 0X81,
                                                    [64] = 0xb,
                                                    [0X5b] = 0X69,
                                                    [0xe5] = 0X7e,
                                                    [176] = 220,
                                                    [184] = 0X7c,
                                                    [237] = 0xc8,
                                                    [0x70] = 0x86,
                                                    [0xc2] = 0x5,
                                                    [0X39] = 153,
                                                    [0X12] = 0X59,
                                                    [0X84] = 131,
                                                    [0Xef] = 0Xd8,
                                                    [95] = 92,
                                                    [0X32] = 0xf8,
                                                    [0X52] = 130,
                                                    [41] = 0x3d,
                                                    [0x65] = 31,
                                                    [17] = 0X75,
                                                    [70] = 152,
                                                    [0xa4] = 212,
                                                    [0X78] = 0X10,
                                                    [241] = 72,
                                                    [191] = 1,
                                                    [0Xcb] = 0X2d,
                                                    [0xf3] = 208,
                                                    [121] = 163,
                                                    [236] = 254,
                                                    [0Xab] = 14,
                                                    [0x37] = 0x95,
                                                    [0x3b] = 44,
                                                    [0xea] = 0X4e,
                                                    [0x8] = 231,
                                                    [0x3a] = 42,
                                                    [62] = 168,
                                                    [3] = 25,
                                                    [182] = 0Xfc,
                                                    [0x45] = 245,
                                                    [0xa9] = 0xc6,
                                                    [0Xda] = 0Xb5,
                                                    [213] = 225,
                                                    [0x7f] = 103,
                                                    [0Xc9] = 188,
                                                    [0xf] = 0xcc,
                                                    [206] = 0X54,
                                                    [0xcd] = 0x58,
                                                    [0Xf9] = 76,
                                                    [0xc] = 0x2b,
                                                    [0x9d] = 0xdf,
                                                    [0X1b] = 104,
                                                    [0Xc4] = 0Xff,
                                                    [0x71] = 6,
                                                    [0xf2] = 93,
                                                    [0Xa7] = 38,
                                                    [0xe6] = 0xd6,
                                                    [77] = 0Xa0
                                                };
                                                local qx = (Xk[0x8] - XK[0x14]) % BW[68] % 65521 * (Xk[0X6] and Xk[6] % 0Xfff1 or qb);
                                                local qA = rw;
                                                local qU = nil;
                                                local qm, qv, qh = {}, rz({}), {};
                                                local qu = {};
                                                rz(qu);
                                                local qD, qW, qa = XK[0Xf][1], XK[0Xf][2], XK[15][3];
                                                local function qT(qH)
                                                    if not qU then
                                                        return;
                                                    end;
                                                    local qP, qG, qd, qy, qI, qr, qK, qk, qX = XX();
                                                    if qX ~= true or qP ~= qU[1] or qG ~= qU[0x2a](1, rK) + rI - rr or qk ~= qH then
                                                        rY("Voltfuscator: C031", 0);
                                                    end; 
                                                end;
                                                local function qq(qo, qN)
                                                    local qf = qU;
                                                    local qz = qf[0X2a](qf[3] + qN, rK) + rI - rr;
                                                    local qM = (qz - qf[5] - qo * Xf - qf[1] * XN - (qf[0X2a](1, rK) + rI - rr) * XF) % BW[0x44];
                                                    local qY = 0X2 ^ (XO % 29 + 1);
                                                    return qM % qY * 2 ^ (0x1f - (XO % 0x1d + 1)) + Kx(qM / qY); 
                                                end;
                                                local function qS(qQ)
                                                    if not rk[1] then
                                                        rY("Voltfuscator: C004", 0);
                                                    end;
                                                    qU = qv[qm[1]];
                                                    qT(qQ);
                                                    local qJ = qB[qQ];
                                                    if not qJ then
                                                        rY("Voltfuscator: C029", 0);
                                                    end;
                                                    local ql;
                                                    local qL = qu[qQ];
                                                    if not qU then
                                                        if qQ ~= 1 then
                                                            rY("Voltfuscator: C015", 0);
                                                        end;
                                                        ql = (Xk[0X8] - XK[0x14]) % BW[0x44];
                                                    else
                                                        if qQ == qU[XJ] then
                                                            ql = qU[Xl];
                                                        elseif qQ == qU[XL] then
                                                            ql = qU[Xg];
                                                        else
                                                            local qg = 1;
                                                            if qU[10][3] == 0x2 and qQ ~= qU[0xa][4] then
                                                                qg = 2;
                                                            end;
                                                            if qg > qU[0xa][3] then
                                                                rY("Voltfuscator: C031", 0);
                                                            end;
                                                            ql = qq(qQ, qg);
                                                        end;
                                                    end;
                                                    if qL and (qL[0x4] ~= ql or qL[0Xa] ~= qJ) then
                                                        rY("Voltfuscator: C017", 0);
                                                    end;
                                                    if not qL then
                                                        local qj = (ql + qQ * XN) % BW[68] * Xo % BW[0X44];
                                                        local qn = qj % 0x200000 * BW[106] + qj * Xo % BW[68];
                                                        qL = {
                                                            qQ,
                                                            nil,
                                                            qJ[2] * 0X4,
                                                            ql,
                                                            (ql * 0x83 + qQ * 257 + qb * 0X10001) % BW[0x44],
                                                            qn,
                                                            nil,
                                                            nil,
                                                            nil,
                                                            qJ
                                                        };
                                                        local qs = {};
                                                        qj = (ql + qQ * XN) % BW[0x44];
                                                        for qc = 1, #qJ[1] do
                                                            qs[qc] = qj;
                                                            qj = (qj * Xo + (qc == 1 and qb or KB(qJ[1], qc - 1)) * 0X101 + qc) % BW[0x44]; 
                                                        end;
                                                        qL[Xs] = {};
                                                        qL[Xj] = qs;
                                                        qL[Xn] = qL[0X5] * 0x100000 + (ql + qQ * 0X11 + qb * 257) % BW[0X44] % 0x100000;
                                                        qL[0X2a] = function(qt, qO)
                                                            if not rk[1] then
                                                                rY("Voltfuscator: C004", 0);
                                                            end;
                                                            if qO ~= rK then
                                                                rY("Voltfuscator: C058", 0);
                                                            end;
                                                            rK = {};
                                                            local qe = qL[5] + qt * Xf + (qt % 4 == 1 and XR or XE);
                                                            local qC = qL[Xs][qt];
                                                            if qC ~= nil then
                                                                rI, rr = qC, qe;
                                                                return 0;
                                                            end;
                                                            local qF = qL[0Xa];
                                                            local qZ, qi;
                                                            if qt <= qF[0X2] * 0x4 then
                                                                local qR = (qt - 1) % 0X4;
                                                                local qE = Kx((qt - 1) / 0X4);
                                                                qZ = qE * (1 + qW * 0X3) + (qR == 0 and 0 or 1 + ((qR == 1 and XM or qR == 0x2 and XY or XS) + (Kx((qL[1] - 1) / 4) + qE) * Xe) % 0x3 * qW);
                                                                qi = qR == 0 and 1 or qW;
                                                            else
                                                                qZ = qF[0X2] * (1 + qW * 0x3) + (qt - qF[0X2] * 0X4 - 1) * 0X4;
                                                                qi = 0X4;
                                                            end;
                                                            local qw = qL[Xj][qZ + 1];
                                                            local oV, oB = 0, 1;
                                                            for ob = 1, qi do
                                                                qw = (qw * Xo + (qZ + ob == 1 and qb or KB(qF[1], qZ + ob - 1)) * 0x101 + qZ + ob) % BW[68];
                                                                oV = oV + (KB(qF[1], qZ + ob) - qw % 0X100) % 0X100 * oB;
                                                                oB = oB * 0x100; 
                                                            end;
                                                            if qt > qF[2] * 0X4 then
                                                                oV = oV % BW[68];
                                                            elseif (qt - 1) % 4 == 0 then
                                                                do
                                                                    local ox, oA = Kx(oV / 16), oV % 0x10;
                                                                    oA = (oA - ox * ox - Xt) % 0X10;
                                                                    ox = (ox - oA * oA - XO) % 0X10;
                                                                    oV = ox * 16 + oA; 
                                                                end;
                                                                oV = (oV - Xt - (qL[1] + qt - 1) * XO) * Xc % 0X100;
                                                                oV = qp[oV] or oV;
                                                            elseif (qt - 1) % 0X4 ~= 0 then
                                                                local oU = oV % #qD + 1;
                                                                oV = qD[oU];
                                                                if oU > qa then
                                                                    oV = oU * Xz + oV % 2 * 0x100;
                                                                end;
                                                            end;
                                                            qL[Xs][qt] = oV + qe;
                                                            rI, rr = oV + qe, qe;
                                                            return 0; 
                                                        end;
                                                        XI = XI % 1024 + 1;
                                                        local om = Xy[XI];
                                                        if om and om[1][om[0X2]] == om[0X3] then
                                                            om[1][om[0X2]] = nil;
                                                        end;
                                                        Xy[XI] = {
                                                            qu,
                                                            qQ,
                                                            qL
                                                        };
                                                        qu[qQ] = qL;
                                                    end;
                                                    if qU and (qQ ~= qU[XJ] and qQ ~= qU[XL]) then
                                                        if not qU[XJ] then
                                                            qU[XJ], qU[Xl] = qQ, ql;
                                                        else
                                                            qU[XL], qU[Xg] = qQ, ql;
                                                        end;
                                                    end;
                                                    qU = qL;
                                                    if not qh[qQ] then
                                                        qh[qQ] = {};
                                                    end;
                                                    local ov = qh[qQ];
                                                    qv[ov] = qL;
                                                    qm[1] = ov;
                                                    rf[qL] = true;
                                                    rf[qL[Xj]] = true;
                                                    rf[qL[Xs]] = true;
                                                    local oh = qL;
                                                    local ou = oh[0X2a](1, rK) + rI - rr;
                                                    local function oD(oW)
                                                        if not rk[1] or qm[1] ~= ov then
                                                            rY("Voltfuscator: C058", 0);
                                                        end;
                                                        local oa = XZ[ou];
                                                        if not oa then
                                                            rY("Voltfuscator: C059", 0);
                                                        end;
                                                        if oW == nil then
                                                            local oT = oa[1];
                                                            return ov, oh[0X2a](0x2, rK) + rI - rr + oT, oh[0x2a](3, rK) + rI - rr + oT, oh[0X2a](4, rK) + rI - rr + oT;
                                                        end;
                                                        if KA(oW) ~= "number" or oW % 1 ~= 0 or oW < 0 or oW > oh[3] or oW % 0X4 == 1 then
                                                            rY("Voltfuscator: C058", 0);
                                                        end;
                                                        if oW == 0 then
                                                            return ov;
                                                        end;
                                                        local oH = oa[2];
                                                        return oh[42](oW, rK) + rI - rr + oH; 
                                                    end;
                                                    qL[0X29] = oD;
                                                    return ou, nil, nil, nil, nil, ov, qL[3]; 
                                                end;
                                                local function oP(oG, od)
                                                    if not rk[1] then
                                                        rY("Voltfuscator: C004", 0);
                                                    end;
                                                    qU = qv[qm[1]];
                                                    if not qU or KA(oG) ~= "number" or oG < Xz + 1 or (oG - 1) % Xz ~= 0 then
                                                        return rY("Voltfuscator: C018", 0);
                                                    end;
                                                    local oy, oI, oK, oX, oq, oo, oN, of, oz = XX();
                                                    local oM = XZ[oI];
                                                    if not oM then
                                                        return rY("Voltfuscator: C018", 0);
                                                    end;
                                                    local oY = oM[1];
                                                    oK, oX, oq = oK - oY, oX - oY, oq - oY;
                                                    if oz ~= false or oy ~= qU[1] or oo ~= qh[qU[1]] or oN == nil then
                                                        return rY("Voltfuscator: C018", 0);
                                                    end;
                                                    local oS = qU[0x2c];
                                                    if not oS then
                                                        oS = {};
                                                        for oQ = 1, 0X4 do
                                                            local oJ = qU[42](oQ, rK) + rI - rr;
                                                            oS[oQ] = qU[Xs][oQ]; 
                                                        end;
                                                        qU[0X2c] = oS;
                                                        rz(oS);
                                                    end;
                                                    if oI ~= oS[1] - (qU[5] + 1 * Xf + XR) or oK ~= oS[2] - (qU[5] + 2 * Xf + XE) or oX ~= oS[3] - (qU[0X5] + 3 * Xf + XE) or oq ~= oS[4] - (qU[0x5] + 4 * Xf + XE) then
                                                        return rY("Voltfuscator: C018", 0);
                                                    end;
                                                    local ol = oG - 1;
                                                    local oL = ol / Xz;
                                                    local og = qD[oL];
                                                    local oj = qU[XQ] and qU[XQ][oG];
                                                    if oj and (oj[1] == oo and (oj[0x4] == od and oj[0x5] == oN)) then
                                                        if oj[0x6] ~= og then
                                                            return rY("Voltfuscator: C018", 0);
                                                        end;
                                                        return oj[0x2], oj[0x3];
                                                    end;
                                                    local on = qU[0x2b];
                                                    if not on then
                                                        local os = {};
                                                        for oc = 1, qU[3] do
                                                            if (oc - 1) % 0X4 ~= 0 then
                                                                os[qU[42](oc, rK) + rI - rr + qU[5]] = true;
                                                            end; 
                                                        end;
                                                        on = {
                                                            os
                                                        };
                                                        qU[0X2b] = on;
                                                        rz(on);
                                                        rz(os);
                                                    end;
                                                    local ot = on[1];
                                                    if not ot[ol + oN + qU[0x5]] and not ot[ol + 256 + oN + qU[0x5]] then
                                                        return rY("Voltfuscator: C018", 0);
                                                    end;
                                                    if oL <= qa or oL > #qD then
                                                        return rY("Voltfuscator: C018", 0);
                                                    end;
                                                    local oO, oe = qA(og, qU[6], oN, qU[Xn], qb, #XK[1], od);
                                                    if not oO then
                                                        return rY("Voltfuscator: C018", 0);
                                                    end;
                                                    if not qU[XQ] then
                                                        qU[XQ] = {};
                                                    end;
                                                    qU[XQ][oG] = {
                                                        oo,
                                                        oO,
                                                        oe,
                                                        od,
                                                        oN,
                                                        og
                                                    };
                                                    return oO, oe; 
                                                end;
                                                local oC, oF, oZ, oi, oR, oE;
                                                local ow = rz({});
                                                if not XK[0x10] then
                                                    XK[16] = rz({});
                                                end;
                                                local function NV(NB)
                                                    local Nb, Np = oP(NB, false);
                                                    if not Nb then
                                                        return false;
                                                    end;
                                                    local Nx = XK[0x10][Np];
                                                    if not Nx or Nx[2] ~= Nb then
                                                        Nx = {
                                                            {},
                                                            Nb
                                                        };
                                                        XK[16][Np] = Nx;
                                                    end;
                                                    ow[Nx[1]] = {
                                                        Np,
                                                        Nb
                                                    };
                                                    oC, oF, oZ, oi = NB, Nx[1], Np, qm[1];
                                                    oR, oE = qm[2], qm[3];
                                                    return Nx[1], Np; 
                                                end;
                                                local function NA(NU, Nm, Nv)
                                                    if not rk[1] then
                                                        rY("Voltfuscator: C004", 0);
                                                    end;
                                                    if Nm ~= oF or NU ~= oZ or qm[1] ~= oi or qm[2] ~= oR or qm[3] ~= oE or oC == nil then
                                                        rY("Voltfuscator: C013", 0);
                                                    end;
                                                    local Nh = oC;
                                                    oC, oF, oZ, oi = nil, nil, nil, nil;
                                                    oR, oE = nil, nil;
                                                    local Nu = ow[Nm];
                                                    if not Nu or Nu[1] ~= NU then
                                                        rY("Voltfuscator: C023", 0);
                                                    end;
                                                    local ND, NW = oP(Nh, false);
                                                    if ND ~= Nu[2] or NW ~= NU then
                                                        rY("Voltfuscator: C006", 0);
                                                    end;
                                                    if Nv then
                                                        return;
                                                    end;
                                                    local Na = KH(XK[1][NU], Nu[2], XC);
                                                    return Na; 
                                                end;
                                                local NT = rz(yj(NA, qb, NV, XK[0Xc], XX, rk, qx, qm));
                                                local NH = {};
                                                local Ng, Nj, Nn, Ns = ys(qS, XX, qm, rk, NH, qx, nil, function(NP, NG, Nd, Ny)
                                                    local NI, Nr;
                                                    local function NK(Nk, NX)
                                                        local Nq = NI;
                                                        if not Nq or Nk ~= Nr then
                                                            rX("Voltfuscator: C058", 0);
                                                        end;
                                                        return Nq(NX); 
                                                    end;
                                                    local No, NN, Nf = rd(NP, NG, Nd, Ny, NK);
                                                    local function NM(NY, NS, NQ, NJ, Nl)
                                                        Nr = NP[1][0x3];
                                                        NI = qv[Nr][0x29];
                                                        local NL = No(NY, NS, NQ, NJ, Nl);
                                                        NI, Nr = nil, nil;
                                                        return NL; 
                                                    end;
                                                    return NM, NN, Nf; 
                                                end);
                                                NH = Nn;
                                                return NT, nil, NH, XK[0x4], XK[0X5], XK[0X6], XK[0X11], 0, Ng, XK[0X9], Nj; 
                                            end;
                                            local function Nc(Nt, NO)
                                                if not rk[1] then
                                                    rY("Voltfuscator: C004", 0);
                                                end;
                                                if KA(NO) ~= "function" then
                                                    rY("Voltfuscator: C062", 0);
                                                end;
                                                local Ne = XV[Nt];
                                                if not Ne then
                                                    rY("Voltfuscator: C048", 0);
                                                end;
                                                local NC = Ne[1];
                                                local NF = XT[NC];
                                                if not NF then
                                                    local NZ, Ni, NR, NE = kp(KV, Ne[1], Ne[2], Ne[3], Ne[0x6], Ne[0x7], Ne[0X4]);
                                                    NF = {};
                                                    for Nw = 1, 0x4 do
                                                        local fV = NZ();
                                                        if fV == 1 then
                                                            local fB = {};
                                                            local fb = NZ();
                                                            for fp = 1, fb do
                                                                fB[fp] = Ni(); 
                                                            end;
                                                            NF[1] = fB;
                                                        elseif fV == 0x2 then
                                                            NF[0X9] = NZ();
                                                            local fx = NZ();
                                                            local fA = NZ();
                                                            local fU = NE(fA, true);
                                                            local fm = fA;
                                                            fA = NZ();
                                                            local fv = NE(fA);
                                                            for fh = 1, fA do
                                                                fU[fm + fh] = fv[fh]; 
                                                            end;
                                                            NF[15] = {
                                                                fU,
                                                                fx,
                                                                fm
                                                            };
                                                            fA = NZ();
                                                            local fu = {};
                                                            for fD = 1, fA do
                                                                local fW = NZ();
                                                                local fa = Ni();
                                                                local fT = NE(0x3);
                                                                local fH = {
                                                                    fa,
                                                                    fT[1],
                                                                    fT[2],
                                                                    fT[3]
                                                                };
                                                                if fW < 1 or fW > NF[9] or (fW - 1) % 4 ~= 0 or fu[fW] then
                                                                    rY("Voltfuscator: C030", 0);
                                                                end;
                                                                fu[fW] = fH; 
                                                            end;
                                                            NF[0X2] = fu;
                                                        elseif fV == 0x3 then
                                                            if NZ() ~= 0 then
                                                                rY("Voltfuscator: C040", 0);
                                                            end;
                                                            NF[3] = {};
                                                        elseif fV == 0x5 then
                                                            local fP = NE(0x4);
                                                            NF[0X4], NF[0x5], NF[0X6], NF[0x8] = fP[1], fP[0X2], fP[0x3] == 1, fP[4];
                                                            NF[0x11] = NZ();
                                                            NF[18] = NE(0X15);
                                                        else
                                                            rY("Voltfuscator: C040", 0);
                                                        end; 
                                                    end;
                                                    local fG = NR();
                                                    if KA(fG) ~= "number" then
                                                        rY("Voltfuscator: C042", 0);
                                                    end;
                                                    NF[0X14] = fG;
                                                    for fd, fy in Bu["pairs"](NF) do
                                                        if KA(fy) == "table" then
                                                            rz(fy);
                                                        end; 
                                                    end;
                                                    rz(NF);
                                                    local fI = Ne[0X3] * 2 + NF[9] * 0X10 + 1024;
                                                    if fI <= 524288 then
                                                        while XG + fI > 0X80000 do
                                                            local fr, fK;
                                                            for fk, fX in Bu["pairs"](XP) do
                                                                if not fK or fX < fK then
                                                                    fr, fK = fk, fX;
                                                                end; 
                                                            end;
                                                            if not fr then
                                                                break;
                                                            end;
                                                            XG = XG - XH[fr];
                                                            XT[fr], XH[fr], XP[fr] = nil, nil, nil; 
                                                        end;
                                                        XT[NC], XH[NC] = NF, fI;
                                                        XG = XG + fI;
                                                    end;
                                                end;
                                                if XT[NC] then
                                                    Xd = Xd + 1;
                                                    XP[NC] = Xd;
                                                end;
                                                if not NF[0xc] then
                                                    NF[0Xc] = {
                                                        {},
                                                        {},
                                                        0
                                                    };
                                                end;
                                                rz(NF[12][1]);
                                                rz(NF[0xc][0X2]);
                                                return Xr(NF, Ne, NO); 
                                            end;
                                            return Xa, ys(Nc, rk, nil, nil, nil, nil, yO), nil; 
                                        end)(); 
                                    end; 
                                end
                            })[yS](...); 
                        end)(function()
                            return aO; 
                        end, aO, aO); 
                    end)()(bP, bm, function(fq, fo, fN, ff, fz, fM, fY, fS)
                        if Bu["type"](fq) == "string" then
                            local fQ = Bu["string"]["byte"];
                            local fJ = 0X1505;
                            for fl = 1, #fq do
                                fJ = (fJ * 0x21 + fQ(fq, fl)) % BW[0X44]; 
                            end;
                            return fJ;
                        end;
                        if fN == nil then
                            local fL, fg = fq, fo;
                            local fj, fn, fs, fc, ft = {}, {}, {}, 0, 0;
                            local fO = 0;
                            local function fe(fC)
                                return fC[10] * 0X10 + 0X400; 
                            end;
                            local function fF(fZ)
                                local fi = fj[fZ];
                                if fi then
                                    for fR = 1, #fi do
                                        fO = fO - fe(fi[fR]); 
                                    end;
                                end;
                                fj[fZ], fs[fZ] = nil, nil; 
                            end;
                            return function(fE, fw, zV, zB)
                                if not fg[1] then
                                    Bu["error"]("Voltfuscator: C004", 0);
                                end;
                                if fY ~= nil and zB ~= fY then
                                    return fg[0X2]("Voltfuscator: C062", 0);
                                end;
                                local zb = fj[fE];
                                local zp;
                                if zb and #zb > 0 then
                                    zp = zb[#zb];
                                    zb[#zb] = nil;
                                    fO = fO - fe(zp);
                                end;
                                if not zp then
                                    local zx = {};
                                    zp = {
                                        fL(fE, function()
                                            if not zx[1] then
                                                return fg[0x2]("Voltfuscator: C062", 0);
                                            end;
                                            return zx[1](); 
                                        end)
                                    };
                                    zp[0xc] = zx;
                                    zp[13] = 0;
                                    zp[0Xe] = function(zA)
                                        if zA ~= zp[0xd] or zp[15] then
                                            return;
                                        end;
                                        zp[0xf] = true;
                                        zp[12][1] = nil;
                                        zp[0Xb]();
                                        if zp[0Xa] > 4096 then
                                            return;
                                        end;
                                        local zU = fj[fE];
                                        if not zU then
                                            fc = fc % 64 + 1;
                                            local zm = fn[fc];
                                            if zm and fs[zm[1]] == zm[0x2] then
                                                fF(zm[1]);
                                            end;
                                            zU = {};
                                            ft = ft + 1;
                                            fj[fE], fs[fE] = zU, ft;
                                            fn[fc] = {
                                                fE,
                                                ft
                                            };
                                        end;
                                        if #zU < 0X2 then
                                            zU[#zU + 1] = zp;
                                            fO = fO + fe(zp);
                                        end;
                                        if fO > 0x80000 then
                                            for zv in Bu["pairs"](fj) do
                                                fF(zv);
                                                if fO <= 0X80000 then
                                                    break;
                                                end; 
                                            end;
                                        end; 
                                    end;
                                end;
                                zp[0xc][1] = fw;
                                zp[13] = zp[0Xd] + 1;
                                zp[0xf] = false;
                                local zh = zp[0xd];
                                if zV then
                                    return zp[1], zp[0X2], zp[0x3], zp[0X4], zp[5], zp[0x6], zp[0X7], zp[0X8], zp[9], zp[10], zp[0xe], zp[12], zh;
                                end;
                                local function zu()
                                    return zp[14](zh); 
                                end;
                                return zp[1], zp[0X2], zp[3], zp[0x4], zp[5], zp[0x6], zp[7], zp[0X8], zp[0X9], zp[10], zu, zp[12]; 
                            end;
                        end;
                        local zD = {};
                        local zW, za = nil, 0;
                        local zT, zH = nil, {};
                        local zP = {
                            [131] = true,
                            [0Xfd] = true,
                            [2] = true,
                            [0x82] = true,
                            [0X67] = true,
                            [45] = true,
                            [73] = true,
                            [0X5c] = true,
                            [115] = true,
                            [198] = true,
                            [0Xe7] = true,
                            [254] = true,
                            [0X94] = true,
                            [128] = true,
                            [0Xff] = true,
                            [0Xd4] = true,
                            [0Xcc] = true,
                            [158] = true,
                            [0x26] = true,
                            [160] = true,
                            [173] = true,
                            [0Xde] = true,
                            [0X13] = true,
                            [0x9f] = true,
                            [0x6d] = true,
                            [0X35] = true,
                            [11] = true,
                            [0xdc] = true,
                            [0X3d] = true,
                            [0x48] = true,
                            [44] = true,
                            [0xe1] = true
                        };
                        local zG, zd = {}, 0;
                        local function zy(zI)
                            zW = nil;
                            zD[1] = nil;
                            zT = nil;
                            zH = {};
                            zG = {};
                            return ff[0x2](zI, 0); 
                        end;
                        local zr, zK, zk = fS(zD, fo, ff, zy);
                        local function zX(zq, zo, zN, zf, zz)
                            local zM = zW;
                            if not ff[1] or not zM or zq ~= za or zf ~= nil or zz ~= nil or zN ~= nil and Bu["type"](zN) ~= "number" and Bu["type"](zN) ~= "table" then
                                return zy("Voltfuscator: C058");
                            end;
                            local zY, zS, zQ, zJ, zl, zL, zg, zj, zn = fo();
                            if zn ~= false or zY ~= zM[0X5] or zS ~= zM[1] - zM[15] then
                                return zy("Voltfuscator: C059");
                            end;
                            if Bu["type"](zN) == "table" then
                                return zr(zq, zo, zN, zf, zz);
                            end;
                            local zs = zM[0x10];
                            local zc = zs and zs[zo];
                            local zt = zc and zc[zN or false];
                            if zt then
                                if Bu["type"](zt[1]) == "number" and zL ~= zM[7] then
                                    return zy("Voltfuscator: C059");
                                end;
                                return zt;
                            end;
                            zt = zr(zq, zo, zN, zf, zz);
                            if not zs then
                                zs = {};
                                zM[16] = zs;
                            end;
                            if not zc then
                                zc = {};
                                zs[zo] = zc;
                            end;
                            zc[zN or false] = zt;
                            return zt; 
                        end;
                        local function zO(ze, zC)
                            if not ff[1] then
                                Bu["error"]("Voltfuscator: C004", 0);
                            end;
                            local zF = fN[1];
                            local zZ = zW;
                            if zZ then
                                if zZ[0X12] then
                                    zk(za, zZ[3], zZ[1] - zZ[0xf], ze);
                                end;
                                local zi, zR, zE, zw, MV, MB, Mb, Mp, Mx = fo();
                                if Mx ~= true or zi ~= zZ[5] or zR ~= zZ[1] - zZ[15] or Mp ~= ze then
                                    return zy("Voltfuscator: C031");
                                end;
                                if zZ[0X7] and (MB ~= zZ[0x7] or zE ~= zZ[8] - zZ[0xf] or zw ~= zZ[9] - zZ[0Xf] or MV ~= zZ[0xa] - zZ[0xf]) then
                                    return zy("Voltfuscator: C059");
                                end;
                            elseif ze ~= 1 then
                                return zy("Voltfuscator: C015");
                            end;
                            local MA = zZ and zZ[0Xc];
                            if not MA or not MA[0xe] or MA[0x5] ~= ze then
                                MA = zZ and zZ[13];
                                if not MA or not MA[14] or MA[0x5] ~= ze then
                                    MA = not zF and ze == 1 and zT and zT[0xe] and zT;
                                end;
                            end;
                            if not MA then
                                local MU, Mm, Mv, Mh, Mu, MD, MW = fq(ze);
                                MA = zH[MD];
                                if not MA then
                                    local Ma = ((fM or 0) + za * 65537 + ze * 0X101 + MW * 0X11) % BW[68] + 1;
                                    MA = {
                                        MU + Ma,
                                        Mu,
                                        MD,
                                        MW,
                                        ze,
                                        {}
                                    };
                                    MA[0X12] = zP[MU] or false;
                                    MA[0xf] = Ma;
                                    MA[0Xe] = true;
                                    zd = zd % 512 + 1;
                                    local MT = zG[zd];
                                    if MT then
                                        local MH = zH[MT];
                                        if MH then
                                            MH[12] = nil;
                                            MH[0xd] = nil;
                                            MH[14] = false;
                                        end;
                                        zH[MT] = nil;
                                    end;
                                    zG[zd] = MD;
                                    zH[MD] = MA;
                                end;
                                if zZ then
                                    if not zZ[12] or zZ[0xc][0x5] == ze then
                                        zZ[12] = MA;
                                    else
                                        zZ[13] = MA;
                                    end;
                                else
                                    zT = MA;
                                end;
                            end;
                            fN[1] = MA[0X3];
                            zW = MA;
                            za = za + 1;
                            zD[1], zD[2] = MA, za;
                            fN[0X2] = za;
                            fN[0x3] = ((fN[0x3] or fM or 0) * 0X83 + ze + za) % BW[68];
                            if zC then
                                return MA[1] - MA[0Xf], MA[0X8], MA[0x9], MA[0xa], zX, za, MA[7], MA[0Xf];
                            end;
                            local MP = za;
                            return MA[1] - MA[0xf], nil, nil, nil, function(MG)
                                return zX(MP, MG); 
                            end; 
                        end;
                        local function Md()
                            if not ff[1] then
                                return zy("Voltfuscator: C004");
                            end;
                            fN[1], fN[2] = nil, nil;
                            zW = nil;
                            za = za + 1;
                            zD[1], zD[2] = nil, za; 
                        end;
                        local My = {};
                        return zO, Md, My; 
                    end, [=[nX[g4b\bbnr<5s"CcHkd)=s5k#j_LXO&VW0RV=3&d*k6KC!$rk>P0IL^UZSNSU)>#BI/hiB:^k+o\d/W0)!22*'h'e"_gP8[hjfVDct3`V:Ef77"P@jO<,=OCQj)),FSRHX2OpC\Xj]Gh-5<tq9;VpF)$*0b4e'G9RS6d?+R&WW\r,PLsq0R4I6/YkH(Q)+;@Ce(TCjkCFN!]FfZ9g:!8KA0SCnA*(Ql&R+;tJ59[X1V]AHbako_@\\i)*c5R5g$u+*$40&`&LO7,C:'n^66m0A++qLB-:_4Mj+DiF`O&nPYJ<lB"M/FRR95h?3[p7M<p]aS2&.g&jZ!a9,+rf07kJ=K90*e@%O;DsdRRDolH>tD1*)5rFJdb&D@4l)tYX@@QmK.EbS?i7+>E7g7:6b$]X]V-s%(#uTNSr0(-2._G4?&7fg^Y,IE/rE,=r-UVet%j".+UEBGS2Xn#M/]A9sTI?0T!$J"3h.OBS&YTn'Ig%(9]NI)tlWWdLmHBU6!^Q[i$YS@Ynh&"l!uhiatdeQ:VR+R6e8d9+,]-Nfk=4T,$Sn>"F]B5m/T:ZoaTm8!M/OI_]7(k^/3.ha$G,2_Ki4Jmte%L(&TIWq@lZ&;Of0-OMcHg>Ckfd].A-OO)'fhd"_)o!_Me'RhB6`X_>?Ot9JRh85ti,#kms`5uXGQ.XZe-72e)M*OctEBSXel)nQf2O))1rTghnH'ahE?JnJX]IliiVW8l%2#`KeW:quioZ21jFqqfXFft@q@*!bS!K!oK1%^adp_GsP8#E%,.@_oU:nVUC>hap\Y8`\+l%aX\Kaj7q_2&KY3[M6O(j8J?@,no[+oYbQ7$Q4P7De@#SPQT"E&+u(?ag><Q[N\[VR*PuYHgh49"V]@*Hujpp;8DT8lR`GLP?T]ltD79H4jc^5,'iqe*"VNNk>\Sr-fQKUia%>'+M/k]5E''O(aWFbHXtm2&^Q0iG=`Jq1Ol*$*f9)\^s1$L`,!62J3qF?)X":^Cl1]FX`pI%Xtl$%o@A>]aPT7*-i2@8$Y$^r_pWqLV0qE;5iJD8Sg,/PBR-*P9DX9C28WsKTU5CY#g_"_6t=]dF0k(IQ.K_\A]f[ZfH-,6%"&hPH]'t9KGIBNE#OuR?;'N`Qld0pbD:@FG!6U;?CgJUn^C,n]OZ86=.r*-m!0?OXK*OIMpl9J`3ff/coV/aoP@pp`Pn*39/o4iBHW=NSCgY=q#l,`+4Zbg+=sd3N(HDe1D^J++kl3(S21?Vnob>rf7Y)Audh=L34LNPS+Q2N(k[>"Sbe?hAdkLrW2bOVi<hgOUn.$p#Ir$$T@=SgafF!6OJ%i^X@*2mT4`K=fWnk!sk[2bUs&AT+->&T[HHeGda4Vk<X9FpKB<cp9Y&HOK7=!be]C>jXXjiNNgqbXkO0;$'pFc+*d#o(_J?"dHJ;O"2-?eRPYH!k'j=&D5Y^E[ei'43FdVGe,5(mbrbf]/FY;6>50&m<mqg*VX`*/'n!1Vm@CM67@k2TK*#-h]O.1@k@IsQB@sX$fQI"<-\1oa?p],TSp_,PYP-Wq1_hScM..I3jR,0l&Y\-Ir)rrD8g<HMXf56q\lq5l4o+b^/WL)RR@6+$KRL^kphr6+FkbR?`O+:#FV=EBYN+W)B8N%dnii_NCuqEO`-dl>6MFM=\Zq3PAY#&!H(IEWJE#fU:DC:9pd-WI]B?TY+9_iVaO-&O?a'@)fZEk:/=.k7DZG^,W5g?&Gs$0^bh&SI&X$"qOc><j>Zd5@U>f"I/S%YYcp<;TO+L^2hC>6;bd]Em7+Q]:Oj@ha#]h#K$JI7N*pCA/E'!F*gn53QQ_a:a@DLiV]NQV_Q0rJ8=psjRK?#^78@de"CQ-o5(TO[t-h@d39tMs6apQ]$]a5i:q/<l6iiP!XjtqQ>[@NLD8&`K(RJP,/P9BN<<OF)H)!G_r2!<R'#2pXbFgMg&,Yh/7=+i4`@r7p87Q`2@r&k020XXoB^Z<TK=u*H_!57W&[d4$&<3?ESUnkT8N$E\"PTU^@<`#L":A,Or(k]?TK0*l="=Z76e1+\VbGa*jY]Z`Xe@ko8s&O2D#n8j7]pU<BLN"1O,+P2pIW.ehdNg$$lePkjQDVCP,C[RkJ"[1-]Tg=m#[dlU!kTif%6`3`+%/s#ZRlMV`NIsgF!^VpA@PT^?9.*l.-e<ed@p"nM\O:<?+c@[K9j>^^bJ#pEpAa'TfKb.Y:S'/j8j$fZI0G\97<K5-oG2:71e9<\p^du?tC31r8tkc)[/lD#5o1#$E:F;T6\,]PR/Kn8E\e@Mql"&VXf<B#];?EL4.k@f*GuKI\C%n7K%8rgNY8*o&?XK_>`Dae1=11W=`Eo:Qhli&$n,<ktmf)P88%J!F`+:2MQU083K21YNI?:s-jA6jsA/llcK#.2eAU%oSjQ%0Spma"nAh.#["-3^gm8)PMmZF-q/>UI1%JQ[rW8FM8B&ITZ&ES"gTF5ci$3"6][OdJk_O7J6%9B.rKK=qi$pN^\7(4[@DUPgU\Ss@)-He4*O;R`0%DP$<[(b;"+F)%];sK]sFP"$_=XGL^P(WYuU3:JkDf2Op=J)@Tg&SNgaiT[5AZ_WGnB$WX8u2@]R\%[VachpI/Mc5]a@/1ps_okt?RrGMMd]%;t=ti+/7V[#!K_:>DsaBj3Wo7^O8C1aR6:Dj<S65rYf@Qd3;hb\C4t*th;0I(("P?$SK$^^nM+#<mLob)so!1rUC=NI/kaQb!$?Xf$[ui2sWL$)?hAp+9_DfUa#u.K1LXRH3'@dO2R6&C@b1Rpt8>n,d00ZP(A8[6-,tF^*W_/&spG"(DC,kr6jnnpc]=^6GoN]0g9do[FQdN8>m>@DP)44W(Bh[hRR(]pUlsCO,E)`RS=-RtrTI\<\TY$,BjH"8@9f9trPLYNFH1GTiU6<_"Kdc;36J5a0BhP[[AYP%Q0Sia\8+(Airpq>BGHK+=1p&XN'/e/Tu!%hg?&6K2jM1Le$P3J=$$q&)fsYI>/f)^,u88-_g0hWiu3+oi\r61,uhK..FEGE:D>K1jU(SHY7RE;)XqUEH-\A+P5!/Z;44\.Dq^?^K5`@N-7?N\2=*(7L$SbiU0/Grp(n873?+ZqZ?d4*#[#*#J0&"R"b=Oa67tVso^&JbuHiA%+=mj*\SdQN=RR6<EN_($9AA=+slBXRYn1)bA-uY9UkC(.to8Z4+C_ENt)0J7lj'rpKMKdT@,(lbu'b#]Lu5<:+`I`D2"$P&fC-#_G0M+G,3:'?8>?'/uN`WpI<?kN&MUf1T^rs,<<f"C`?"/3a=QHIq]fpmCnW#YTPMbY&eH=NFdaGMC14HANZFkPgZsp)XeF[jG5e(Xge=^NkQTJo*)?7pqYuNr;!;cI"o>U9bOa"G!J`JDK;ZKCPUH@I?9dd6f*eV;Gui'o)@\@N_:&RJ+F<HG0)JQ^Y_bQ2Op0>X@gGl!-NW5D91N'Q%re\ag^TWdZiEs!8iDAlbKI)aqu"Lp%Q`F1k9YaF2oo_aV]8W<N;[k8q)%R#mUY$`A3@!45=i+Y;HL9Ec>L6lhe$ZgpJ"_9BY/TkoFr7X0Uk$ok0(5X*g$d&Ra)o!CJeoeU[-.n>kc7!"7Q.FpDoES<`]$I-=EUmZ=o*OB)dLXQdj9t^J*l%t@jB+_Hr+T>+0%d"6I_>IDOH&o<;OYe%-Q"dit>gM?O;RC-knE';^DOh[qZ]lgI[e7oZNe4]W!+jfY%L?A9rnZ:q6gpoC*$ko;"JnEp`#nS?DH/3?H=O1kjL2m(g%[+;36k+V?B7&>RjjRE+ea2JW>l!mO*!>g\^`E*\%G-p!6?ZQA@F'G;T29SCP"A<T&Th\2b9\$S<+><Q&an'M@E+@#Vq+^m_DC2I3HtkA8KroSJ0_N>@!6]l*1:?@3LPJH8C#&&uXR"COF559IIm/_f_4:s"s+2eD4APl2DP(FQon`@7XdrT'HP&A-PUa6\"t\<G8o4Qj::Uq\,tRlp'/29uOaVVdL6hh;r,7bkstYJ`H8c;[.<OUbYD8S2t8nnr=pp;7pHrGU[g4)]DV3pm"lCk*.(/Vr&hr;<De49tA>8XiDuS*1+FcOCg5WhH:HqAjP4qiHcbImspe?>RL:tqn>':LrOeWdkQM9I5GHIHM4011fVc*9-C3cC1\dF\l?4X-?Sen2mKO9J_6J<XfCsUhF7Yki>LthgVIjR8o@AZI1&9Y\pbQ"W[+Mc$!?P<`mCoT5.+[`pH^D0n]!e'e?mDM(QALrd.tfQo"n$]3O>B<I^V`MV!q&o4c3Eh:$d-U8sUXp@D%1J](qgmDJ3dA2ZCU-e*P3cms^cFN"L_#q.OojpD`[lHLtf5\[Er.fL^,/qJS[omUW;ecgrQlRV2CX)K83K\".B,><^kf5JMtdhO2I[a(3U_VH`itmk")M_j:\NjromY;gGPo)Yp&BOuA*n7-9\c'W,-mP[(XI'r\R'PB$h8!V\KR0@aAt7uoBXI9G`oKQBO$6=s`GMYX.VJtSj8AC1mb:24R)W*`h2+W(3:fG!i;h\U>u=8_o0l'@"NN;(hqd]\MTeF``S3$)b+DoYSZ-%$5^]#lZ4CTXTM'S#c.3p`_%#4/jRN(<[/c3<WH"9D0&NN?[&aDj98rPMZc:P*ZRI3K$/MJ(]8<i2@/>\WUeJGj@(Me58E>&(;MRDGJ.+S5^4K)pZ<I>`4hZKmhfqL.$5:'f$n=CRWI5?so(I6iC0@E#YRR'G2()FNS/0uTg(%idY.%#Y(cX)]uQ]j@TnSdrN?)\a]@>5d&plLLJi!i,f,c_f/0#PR/UO\Wk@MV]hM^['Y\Qjr.c_QJ\Ti.Q#P&I.((gdqN*3?B29#j*7pY_\d7DM!u;6;\;gQrnt;G?-mEYBF9Kbh`[qT!WEBIK:SBT%(.YBH`"@RJfh5&p6bdK_4ZDH'CouK91)+l5\])%TQW3%k%rZb,BMUMZtY'J4h.8KjQP%UmI!O&DIZE9]8IH^3R4FEZG^]%],,uSpq.]ZEDqTpr[4cpW9M:eqDsZa&5kt,c5XeFq:1i/_&;0;+imI"8/DG.Ks8lX#TJ84JiPKOVJK`?so]RNq_mn4Se*n316)id#DL^R^ke0e.pG"``8^H10C7Q_sOq?;O>[+$2G/!j]]T.V+nWid&3AUOIu$sde<#CA!NY1b0QJ.fH,U#Q^T;t#j_P@C]S,H-J31(ia:bsfiin=`D&(BqgEV&4e8ItKcUX&@T='jII'9*+Zn#poO68a[_a)M36f,,H!Ja;Sk^6:*)dTO2ZFN4h>dq_&Q7(K:B1@p]=], "SE^Xg0_rBZCa8`s#cK5$U1rEu<!>+IV#UJq", by);
                    break;
                elseif bt == 0x30e1 then
                    bX = BM("Tf,3t3bUdftf4LD^#@U>#>4nfL3j@3dE0DVpfb#0gBgrV@DB3NVNU.Ub3d$,V<3LUP3`gN30E$^3tUd#B4`#NfbDh\034T$b4`E^5.g2E<ftEbV24^gTEp$>$L#P#");
                    bt = BY["bxor"](BY["bxor"](0Xa767, 9437), 0X59d7);
                elseif bt == 0Xee72 then
                    bG = function(MI)
                        for Mr, MK in Bu["ipairs"](MI) do
                            if Bu["type"](MK) == "table" then
                                local Mk = BY["band"]((MI["_index"] or Mr) - 1, 0xff);
                                local MX, Mq = 41 + Mk, 0xe9 + Mk;
                                for Mo = 1, #MK do
                                    if (Mo - 1) % 0X2 == 0 then
                                        MK[Mo] = BY["bxor"](MK[Mo], BY["band"](MX, 0xff));
                                        MX = MX + 28;
                                    else
                                        MK[Mo] = BY["bxor"](MK[Mo], BY["band"](Mq, 255));
                                        Mq = Mq + 113;
                                    end; 
                                end;
                            end; 
                        end; 
                    end;
                    bt = BY["bxor"](BY["bxor"](12513, 0X1645), 0x1645);
                elseif bt == 0x8aa1 then
                    bx = function(MN)
                        for Mf, Mz in Bu["ipairs"](MN) do
                            if Bu["type"](Mz) == "table" then
                                local MM = BY["band"]((MN["_index"] or Mf) - 1, 0xff);
                                local MY = Mz[1];
                                for MS = 0x2, #Mz do
                                    local MQ = BY["band"](MY * 0X2b + 40 + MM, 0Xff);
                                    Mz[MS] = BY["bxor"](Mz[MS], MQ);
                                    MY = Mz[MS]; 
                                end;
                            end; 
                        end; 
                    end;
                    bt = BY["bxor"](BY["bxor"](54288, BW[2]), BW[0x2]);
                end; 
            end;

return {entry=bd,lookup=bQ,BW=BW,key=by,environment=bp,constant=bP}
