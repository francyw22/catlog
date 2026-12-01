-- This file is protected by Orvyn | discord.gg/AeQc2BmWHG
return (function(j, ...)
    local A = {
    }
    ;
    local Y, T = pcall(function()
        local global_name_map = {}
        local B = {
        }
        ;
        local C, F, x, b, m, V, r, J, c, g, h, l, s, e, y
        ;
        do
            B[1] = (3882 + (j or 0)) % 65521
            ;
            C = __catlog_literals[1]
            ;
            F = C.char
            ;
            x = C.byte
            ;
            b = (getfenv and getfenv(1)) or _ENV or _G
            ;
        end
        ;
        do
            do
                local j, Z, R, Q = b.pcall, b.next, b.rawset, b.error
                local function S(L)
                    for E in Z, L do
                        R(L, E, nil)
                    end
                end
                m = {
                    false,
                    {
                    },
                    {
                    },
                }
                V = function(Z)
                    local R = m[3]
                    ;
                    if R ~= nil then
                        R[#R + 1] = Z
                    end
                    ;
                    return Z
                end
                r = function(Z)
                    local R = m[2]
                    ;
                    if R ~= nil then
                        R[#R + 1] = Z
                    end
                end
                J = function()
                    if m[1] then
                        return 
                    end
                    m[1] = true
                    local Z, R = m[2], m[3]
                    m[2], m[3] = nil, nil
                    for L = 1, #Z do
                        j(Z[L])
                    end
                    for Z = 1, #R do
                        j(S, R[Z])
                    end
                end
                c = function()
                    Q("decoder guard", 0)
                end
            end
            ;
        end
        ;
        do
            B[1] = (B[1] * 22 + 87) % 65521
            ;
        end
        ;
        do
            B[1] = (B[1] * 18 + 440) % 65521
            ;
        end
        ;
        do
            h = (function(j, J, Z, R)
                local Q = 4294967296
                local S, L, E, P, i, a, X, n, M
                local q = {
                }
                ;
                for u = 0, 31 do
                    q[u] = 2 ^ u
                end
                local u = {
                }
                for I = 0, 15 do
                    local D = I * 16
                    for t = 0, 15 do
                        local U, O, k, v = 0, 1, I, t
                        for I = 1, 4 do
                            if k % 2 ~= v % 2 then
                                U = U + O
                            end
                            k = (k - k % 2) / 2
                            ;
                            v = (v - v % 2) / 2
                            ;
                            O = O * 2
                        end
                        u[D + t] = U
                    end
                end
                local I = function(D, t)
                    local U, O = 0, 1
                    while D > 0 or t > 0 do
                        local k = j(D / 16)
                        ;
                        local v = j(t / 16)
                        U = U + u[(D - k * 16) * 16 + (t - v * 16)] * O
                        D, t, O = k, v, O * 16
                    end
                    return U
                end
                local D = function(t, U)
                    local O = j(t / 16)
                    ;
                    local k = j(U / 16)
                    return u[(t - O * 16) * 16 + (U - k * 16)] + u[O * 16 + k] * 16
                end
                local t = function(U, O)
                    local k = q[32 - O]
                    ;
                    local v = j(U / k)
                    return v + (U - v * k) * q[O]
                end
                local function U(O, k)
                    return J(O, k) + J(O, k + 1) * 256 + J(O, k + 2) * 65536 + J(O, k + 3) * 16777216
                end
                local function O(k)
                    local v = j(k / 256)
                    ;
                    local o = j(v / 256)
                    ;
                    local N = j(o / 256)
                    return Z(k - v * 256, v - o * 256, o - N * 256, N)
                end
                local function k(v, o, N, w)
                    local d, p, z, f = 0, 0, 0, 0
                    for G = 0, N do
                        local H = (G < N) and (w and P(v, o + G) or J(v, o + G)) or 128
                        local v = j(G / 4)
                        ;
                        local o = q[(G % 4) * 8]
                        if v == 0 then
                            d = d + H * o
                        elseif v == 1 then
                            p = p + H * o
                        elseif v == 2 then
                            z = z + H * o
                        else
                            f = f + H * o
                        end
                    end
                    return d, p, z, f
                end
                local q = {
                    2311185722,
                    3349327106,
                    1124987953,
                    536963572,
                    1600670196,
                    918265087,
                    546575406,
                    3384101246,
                    4070259176,
                    2394850093,
                    2331846071,
                    3933397646,
                }
                local v = {
                    3108409872,
                    94836237,
                    2800112677,
                    2969032603,
                    2760893811,
                    3668698243,
                    2727498007,
                    3585214093,
                    2810805998,
                    439374904,
                    1889352024,
                    394732678,
                }
                local o = {
                    5,
                    9,
                    24,
                    0,
                    2,
                    6,
                    12,
                    9,
                    11,
                    1,
                    25,
                    17,
                }
                local N, w, d, p = 4276846658, 802986092, 799801651, 1336236764
                local z = B[1]
                ;
                do
                    local f = (191623376 + z) % 2147483647
                    ;
                    local function z()
                        local G = (f * 44917 + 13017) % 2147483647
                        ;
                        f = I(G, j(G / 2048) * 653) % 2147483647
                        ;
                        return f
                    end
                    ;
                    for f = 1, 12 do
                        q[f] = (q[f] - z()) % Q
                    end
                    ;
                    for f = 1, 12 do
                        v[f] = (v[f] - z()) % Q
                    end
                    ;
                    for f = 1, 12 do
                        o[f] = (o[f] - (z() % 31)) % 31
                    end
                    ;
                    N = (N - z()) % Q
                    ;
                    w = (w - z()) % Q
                    ;
                    d = (d - z()) % Q
                    ;
                    p = (p - z()) % Q
                end
                local z = {
                }
                z[5853] = function(f, G, H)
                    local W = #f
                    ;
                    local _ = #G
                    local K, jj, jA, jY = U(f, 1), U(f, 5), U(f, 9), U(f, 13)
                    local jT, jB, jC, jF = K, jj, jA, jY
                    if W >= 32 then
                        jT, jB, jC, jF = U(f, 17), U(f, 21), U(f, 25), U(f, 29)
                    end
                    local f, jx, jb = U(G, 1), U(G, 5), U(G, 9)
                    local jm, jV, jr, jJ = I(K, N), I(jj, w), I(jA, d), I(jY, p)
                    local jc, jg, jh, jl = I(jT, f), I(jB, jx), I(jC, jb), I(jF, (W * 65537 + _ * 257 + H) % Q)
                    if _ >= 24 then
                        jm = I(jm, U(G, 13))
                        ;
                        jV = I(jV, U(G, 17))
                        ;
                        jr = I(jr, U(G, 21))
                    end
                    jm, jV, jr, jJ, jc, jg, jh, jl = z[4280](jm, jV, jr, jJ, jc, jg, jh, jl, 12)
                    jc = I(jc, K)
                    ;
                    jg = I(jg, jj)
                    ;
                    jh = I(jh, jA)
                    ;
                    jl = I(jl, jY)
                    return jm, jV, jr, jJ, jc, jg, jh, jl, K, jj, jA, jY, jT, jB, jC, jF
                end
                z[4280] = function(f, G, H, W, _, K, jj, jA, jY, jT)
                    local jB, jC = I, t
                    for jF = jT or 1, jY do
                        local jY = 13719
                        while jY ~= 3757 do
                            local jT = jB(jY, 9124)
                            if jT <= 5683 then
                                if jT <= 3821 then
                                    f, G, H, W = G, H, W, f
                                    ;
                                    _, K, jj, jA = jj, jA, _, K
                                    ;
                                    jY = jB(jY, 860) - 8040
                                else
                                    local jx = v[jF] % 65536
                                    ;
                                    f = jB(f, q[jF])
                                    ;
                                    _ = ((_ + jx) + (v[jF] - jx)) % Q
                                    ;
                                    f = ((f + jx) + (_ - jx)) % Q
                                    ;
                                    _ = jB(jC(_, o[1]), f)
                                    ;
                                    G = ((G + jx) + (K - jx)) % Q
                                    ;
                                    K = jB(jC(K, o[2]), G)
                                    ;
                                    H = ((H + jx) + (jj - jx)) % Q
                                    ;
                                    jj = jB(jC(jj, o[3]), H)
                                    ;
                                    W = ((W + jx) + (jA - jx)) % Q
                                    ;
                                    jA = jB(jC(jA, o[4]), W)
                                    ;
                                    jY = jB(jY, 1680) - 8877
                                end
                            else
                                if jT > 5864 then
                                    local jT = q[jF] % 65536
                                    ;
                                    f = ((f + jT) + (K - jT)) % Q
                                    ;
                                    K = jB(jC(K, o[5]), f)
                                    ;
                                    G = ((G + jT) + (jj - jT)) % Q
                                    ;
                                    jj = jB(jC(jj, o[6]), G)
                                    ;
                                    H = ((H + jT) + (jA - jT)) % Q
                                    ;
                                    jA = jB(jC(jA, o[7]), H)
                                    ;
                                    W = ((W + jT) + (_ - jT)) % Q
                                    ;
                                    _ = jB(jC(_, o[8]), W)
                                    ;
                                    jY = jB(jY, 5095) + 12687
                                else
                                    f = jB(f, jC((G + H) % Q, o[9]))
                                    ;
                                    H = jB(H, jC((W + f) % Q, o[10]))
                                    ;
                                    _ = jB(_, jC((K + jj) % Q, o[11]))
                                    ;
                                    jj = jB(jj, jC((jA + _) % Q, o[12]))
                                    ;
                                    jY = jB(jY, 560) - 2611
                                end
                            end
                        end
                    end
                    return f, G, H, W, _, K, jj, jA
                end
                z[7765] = function(f, G, H, W, _, K, jj, jA, jY, jT, jB, jC, jF, jx, jb, jm, jV)
                    _ = I(_, jF)
                    ;
                    K = I(K, jx)
                    ;
                    jj = I(jj, jb)
                    ;
                    jA = I(jA, jm)
                    f, G, H, W, _, K, jj, jA = z[4280](f, G, H, W, _, K, jj, jA, 12)
                    local jr = O(I(f, jY)) .. O(I(G, jT)) .. O(I(H, jB)) .. O(I(W, jC))
                    if jV == 32 then
                        f, G, H, W, _, K, jj, jA = z[4280](f, G, H, W, _, K, jj, jA, 8)
                        return jr .. O(I(f, jF)) .. O(I(G, jx)) .. O(I(H, jb)) .. O(I(W, jm))
                    end
                    return jr
                end
                z[8824] = function(f, G, H, W, _, K, jj, jA, jY)
                    local jT = #jY
                    if M and jT >= 16 then
                        local jB = L(jY)
                        ;
                        local jC = 0
                        while jC + 16 <= jT do
                            f = I(f, a(jB, jC))
                            ;
                            G = I(G, a(jB, jC + 4))
                            ;
                            H = I(H, a(jB, jC + 8))
                            ;
                            W = I(W, a(jB, jC + 12))
                            f, G, H, W, _, K, jj, jA = z[4280](f, G, H, W, _, K, jj, jA, 8)
                            jC = jC + 16
                        end
                        local jF, jx, jb, jm = k(jB, jC, jT - jC, true)
                        n(jB, 0, 0, jT)
                        f = I(f, jF)
                        ;
                        G = I(G, jx)
                        ;
                        H = I(H, jb)
                        ;
                        W = I(W, jm)
                        ;
                        jA = I(jA, (jT + 1) % Q)
                        return z[4280](f, G, H, W, _, K, jj, jA, 8)
                    end
                    local jB = 1
                    while jB + 15 <= jT do
                        f = I(f, U(jY, jB))
                        ;
                        G = I(G, U(jY, jB + 4))
                        ;
                        H = I(H, U(jY, jB + 8))
                        ;
                        W = I(W, U(jY, jB + 12))
                        f, G, H, W, _, K, jj, jA = z[4280](f, G, H, W, _, K, jj, jA, 8)
                        jB = jB + 16
                    end
                    local jC, jF, jx, jb = k(jY, jB, jT - jB + 1, false)
                    f = I(f, jC)
                    ;
                    G = I(G, jF)
                    ;
                    H = I(H, jx)
                    ;
                    W = I(W, jb)
                    ;
                    jA = I(jA, (jT + 1) % Q)
                    return z[4280](f, G, H, W, _, K, jj, jA, 8)
                end
                z[674] = function(f, G, H, W, _, K, jj, jA, jY, jT)
                    if f and G then
                        if f(2147483648, 0) >= 0 and G(1, 31) >= 0 then
                            I = f
                            ;
                            D = f
                            ;
                            t = G
                        else
                            I = function(jB, jC)
                                return f(jB, jC) % Q
                            end
                            ;
                            D = function(jB, jC)
                                return f(jB, jC) % 256
                            end
                            ;
                            t = function(f, jB)
                                return G(f, jB) % Q
                            end
                        end
                        u = nil
                    end
                    if H and W and _ and K and jj and jA and jY and jT then
                        S, L, E, P, i, a, X, n = H, W, _, K, jj, jA, jY, jT
                        ;
                        M = true
                    end
                end
                z[4718] = function(u, f)
                    local G, H, W, _, K, jj, jA, jY = N, w, d, p, q[1], v[1], q[2], v[2]
                    G, H, W, _, K, jj, jA, jY = z[8824](G, H, W, _, K, jj, jA, jY, u)
                    jA = I(jA, 3)
                    G, H, W, _, K, jj, jA, jY = z[8824](G, H, W, _, K, jj, jA, jY, f)
                    G, H, W, _, K, jj, jA, jY = z[4280](G, H, W, _, K, jj, jA, jY, 12)
                    local u = O(G) .. O(H) .. O(W) .. O(_)
                    G, H, W, _, K, jj, jA, jY = z[4280](G, H, W, _, K, jj, jA, jY, 8)
                    return u .. O(G) .. O(H) .. O(W) .. O(_)
                end
                z[885] = function(u, f, G, H, W)
                    if (#u ~= 16 and #u ~= 32) or (#f ~= 12 and #f ~= 24) then
                        return nil
                    end
                    if #H ~= 16 and #H ~= 32 then
                        return nil
                    end
                    local _ = #H
                    local K, jj, jA, jY, jT, jB, jC, jF, jx, jb, jm, jV, jr, jJ, jc, jg = z[5853](u, f, _)
                    K, jj, jA, jY, jT, jB, jC, jF = z[8824](K, jj, jA, jY, jT, jB, jC, jF, W or __catlog_literals[2])
                    local u
                    K, jj, jA, jY, jT, jB, jC, jF, u = z[3403](K, jj, jA, jY, jT, jB, jC, jF, G, true)
                    local f = z[7765](K, jj, jA, jY, jT, jB, jC, jF, jx, jb, jm, jV, jr, jJ, jc, jg, _)
                    local G = 0
                    for W = 1, _ do
                        G = G + D(J(H, W), J(f, W))
                    end
                    if G ~= 0 then
                        return nil
                    end
                    ;
                    return u
                end
                z[1895] = function(u, f, G, H, W)
                    local _, K = I, t
                    local t = _(u % Q, N)
                    ;
                    local u = _(f % Q, H % Q)
                    ;
                    local f = _(G % Q, W % Q)
                    ;
                    local G = p
                    for H = 1, 4 do
                        t = (_(t, q[H]) + u) % Q
                        ;
                        u = _(K(u, o[1]), t)
                        f = (_(f, v[H]) + G) % Q
                        ;
                        G = _(K(G, o[2]), f)
                        t = (t + G) % Q
                        ;
                        f = _(f, u)
                        ;
                        t, u, f, G = u, f, G, t
                    end
                    return _(t, f)
                end
                z[5379] = function(u, t, o, f)
                    if #u ~= 12 or #o ~= 32 then
                        return nil
                    end
                    local G = R({
                        O(N),
                        O(w),
                        O(d),
                        O(p),
                        O(q[1]),
                        O(v[1]),
                        O(q[2]),
                        O(v[2]),
                    })
                    local q = #G
                    local function v(N)
                        local w = {
                        }
                        for d = 1, #N do
                            w[d] = Z(D(J(N, d), J(G, ((d - 1) % q) + 1)))
                        end
                        return R(w)
                    end
                    return z[885](v(Z(58, 215, 123, 153, 105, 49, 126, 245, 214, 52, 66, 41, 222, 47, 181, 143, 21, 129, 192, 218, 220, 64, 21, 84, 245, 79, 180, 72, 63, 46, 15, 187)), u, t, o, v(Z(124, 130, 129, 116, 83, 12, 122, 252, 102, 109, 223, 45, 221, 220, 252, 168, 242, 61, 27, 165, 155, 168, 199, 18, 117, 164, 238, 107, 123, 102, 133, 150)) .. (f or __catlog_literals[3]))
                end
                z[4838] = function(q)
                    return z[4718](__catlog_literals[4], q)
                end
                z[3403] = function(q, u, t, v, o, N, w, d, p, f)
                    local f = #p
                    if M and f >= 32 then
                        local M = L(p)
                        ;
                        local L = S(f)
                        ;
                        local S = 0
                        while S + 16 <= f do
                            local G, H, W, _ = a(M, S), a(M, S + 4), a(M, S + 8), a(M, S + 12)
                            local a, K, jj, jA = I(G, q), I(H, u), I(W, t), I(_, v)
                            X(L, S, a)
                            ;
                            X(L, S + 4, K)
                            ;
                            X(L, S + 8, jj)
                            ;
                            X(L, S + 12, jA)
                            q, u, t, v = G, H, W, _
                            ;
                            q, u, t, v, o, N, w, d = z[4280](q, u, t, v, o, N, w, d, 8)
                            S = S + 16
                        end
                        local a = f - S
                        if a > 0 then
                            local X = O(q) .. O(u) .. O(t) .. O(v)
                            for G = 0, a - 1 do
                                i(L, S + G, D(P(M, S + G), J(X, G + 1)))
                            end
                            local P, i, X, G = k(M, S, a, true)
                            ;
                            q = I(q, P)
                            ;
                            u = I(u, i)
                            ;
                            t = I(t, X)
                            ;
                            v = I(v, G)
                        else
                            q = I(q, 128)
                        end
                        d = I(d, (f + 2) % Q)
                        ;
                        local S = E(L)
                        ;
                        n(M, 0, 0, f)
                        ;
                        n(L, 0, 0, f)
                        return q, u, t, v, o, N, w, d, S
                    end
                    local S = {
                    }
                    ;
                    local L = 0
                    ;
                    local E = 1
                    while E + 15 <= f do
                        local P, i, a, X = U(p, E), U(p, E + 4), U(p, E + 8), U(p, E + 12)
                        local n, M, U, G = I(P, q), I(i, u), I(a, t), I(X, v)
                        local H = j(n / 256)
                        ;
                        local W = j(H / 256)
                        ;
                        local _ = j(W / 256)
                        local K = j(M / 256)
                        ;
                        local jj = j(K / 256)
                        ;
                        local jA = j(jj / 256)
                        local jY = j(U / 256)
                        ;
                        local jT = j(jY / 256)
                        ;
                        local jB = j(jT / 256)
                        local jC = j(G / 256)
                        ;
                        local jF = j(jC / 256)
                        ;
                        local jx = j(jF / 256)
                        L = L + 1
                        ;
                        S[L] = Z(n - H * 256, H - W * 256, W - _ * 256, _, M - K * 256, K - jj * 256, jj - jA * 256, jA, U - jY * 256, jY - jT * 256, jT - jB * 256, jB, G - jC * 256, jC - jF * 256, jF - jx * 256, jx)
                        q, u, t, v = P, i, a, X
                        ;
                        q, u, t, v, o, N, w, d = z[4280](q, u, t, v, o, N, w, d, 8)
                        E = E + 16
                    end
                    local j = f - E + 1
                    if j > 0 then
                        local P = O(q) .. O(u) .. O(t) .. O(v)
                        ;
                        local i = {
                        }
                        for a = 0, j - 1 do
                            i[a + 1] = Z(D(J(p, E + a), J(P, a + 1)))
                        end
                        L = L + 1
                        ;
                        S[L] = R(i)
                        local J, Z, L, P = k(p, E, j, false)
                        ;
                        q = I(q, J)
                        ;
                        u = I(u, Z)
                        ;
                        t = I(t, L)
                        ;
                        v = I(v, P)
                    else
                        q = I(q, 128)
                    end
                    d = I(d, (f + 2) % Q)
                    return q, u, t, v, o, N, w, d, R(S)
                end
                return {
                    function()
                        return nil
                    end,
                    function()
                        return nil
                    end,
                    function()
                        return nil
                    end,
                    function()
                        return nil
                    end,
                    function()
                        return nil
                    end,
                    function()
                        return nil
                    end,
                    function()
                        return nil
                    end,
                    function()
                        return nil
                    end,
                    function()
                        return nil
                    end,
                    [81] = z[1679],
                    [20] = z[885],
                    [49] = z[3743],
                    [62] = z[5444],
                    [28] = z[4718],
                    [106] = z[4838],
                    [78] = z[1895],
                    [105] = z[674],
                    [110] = z[5379],
                    [54] = z[5853],
                    [92] = z[8824],
                    [101] = z[3403],
                    [74] = z[7765],
                }
            end)((function(j)
                return j - j % 1
            end), x, F, (function(j)
                local J, Z = {
                }, 0
                ;
                for R = 1, #j do
                    Z = Z + 1
                    ;
                    J[Z] = j[R]
                    ;
                    while Z > 1 and #J[Z - 1] <= 2 * #J[Z] do
                        J[Z - 1] = J[Z - 1] .. J[Z]
                        ;
                        J[Z] = nil
                        ;
                        Z = Z - 1
                    end
                end
                ;
                local j = __catlog_literals[5]
                ;
                for R = 1, Z do
                    j = j .. J[R]
                end
                ;
                return j
            end), b)
            ;
            B[1] = (B[1] * 72 + 459) % 65521
            ;
        end
        ;
        do
            r(function()
                h = nil
            end)
            ;
            B[1] = (B[1] * 23 + 369) % 65521
            ;
        end
        ;
        do
            do
                local j = __catlog_literals[6]
                ;
                local J = {
                }
                ;
                local Z = (1260263884 + B[1] * 36761) % 2147483647
                ;
                local R, Q, S, L, E, P, i = 91, 88, 13, 14, 44, 12, 32
                ;
                for a = 1, #j do
                    Z = ((Z * 24205) + a * 45309 + 50524) % 2147483647
                    ;
                    local X = ((x(j, a) - i - (Z % R)) % 95) + i
                    ;
                    J[X] = a - 1
                end
                ;
                local j = (__catlog_literals[7]).sub
                ;
                local function Z(a)
                    local X = {
                    }
                    ;
                    local n = 0
                    ;
                    local M = -1
                    ;
                    local q = 0
                    ;
                    local u = 0
                    ;
                    for I = 1, #a do
                        local D = J[x(a, I)]
                        ;
                        if D == nil then
                            c()
                        end
                        ;
                        if M < 0 then
                            M = D
                        else
                            M = M + D * R
                            ;
                            q = q + M * (2 ^ u)
                            ;
                            if (M % 8192) > Q then
                                u = u + S
                            else
                                u = u + L
                            end
                            ;
                            while u >= 8 do
                                if n >= 67108864 then
                                    c()
                                end
                                ;
                                X[n + 1] = F(q % 256)
                                ;
                                n = n + 1
                                ;
                                q = (q - q % 256) / 256
                                ;
                                u = u - 8
                            end
                            ;
                            M = -1
                        end
                    end
                    ;
                    if M >= 0 then
                        local J = q + M * (2 ^ u)
                        ;
                        if J >= 256 or n >= 67108864 then
                            c()
                        end
                        ;
                        X[n + 1] = F(J)
                        ;
                        n = n + 1
                    end
                    ;
                    local J, R = {
                    }, 0
                    ;
                    for Q = 1, n do
                        R = R + 1
                        ;
                        J[R] = X[Q]
                        ;
                        while R > 1 and #J[R - 1] <= 2 * #J[R] do
                            J[R - 1] = J[R - 1] .. J[R]
                            ;
                            J[R] = nil
                            ;
                            R = R - 1
                        end
                    end
                    ;
                    local Q = __catlog_literals[8]
                    for S = 1, R do
                        Q = Q .. J[S]
                    end
                    ;
                    if #Q < E then
                        c()
                    end
                    ;
                    return Q
                end
                ;
                local function J(R)
                    return F(R % 256, ((R - R % 256) / 256) % 256, ((R - R % 65536) / 65536) % 256, ((R - R % 16777216) / 16777216) % 256)
                end
                ;
                l = function(R, Q)
                    if m[1] or Q == nil then
                        c()
                    end
                    ;
                    R = Z(R)
                    ;
                    local S = h[110](j(R, 1, P), j(R, P + 1, #R - i), j(R, #R - i + 1, #R), J(Q))
                    ;
                    if S == nil then
                        c()
                    end
                    ;
                    return S
                end
                ;
                s = function(R, Q)
                    if m[1] or Q == nil then
                        c()
                    end
                    ;
                    R = Z(R)
                    ;
                    local S = h[110](j(R, i + 1, E), j(R, E + 1, #R), j(R, 1, i), J((Q + B[1]) % 2147483647))
                    ;
                    if S == nil then
                        c()
                    end
                    ;
                    return S
                end
                ;
                e = function(R, Q, S)
                    if m[1] or Q == nil then
                        c()
                    end
                    ;
                    R = Z(R)
                    ;
                    local Z = h[110](j(R, #R - P + 1, #R), j(R, 1, #R - E), j(R, #R - E + 1, #R - P), J((Q + (S or 0)) % 2147483647))
                    ;
                    if Z == nil then
                        c()
                    end
                    ;
                    return Z
                end
            end
            ;
            B[1] = (B[1] * 55 + 77) % 65521
            ;
            g = 0
            ;
        end
        ;
        do
            local j = 27339
            ;
            local J = {
            }
            ;
            local Z = {
                {
                    228,
                    249,
                    77,
                    96,
                    95,
                },
                {
                    102,
                    163,
                    30,
                    184,
                    41,
                    197,
                    21,
                },
                {
                    27,
                    16,
                    78,
                    116,
                    185,
                    83,
                    53,
                },
                {
                    20,
                    148,
                    131,
                    207,
                },
                {
                    70,
                    177,
                    109,
                    41,
                    40,
                },
                {
                    186,
                    35,
                    133,
                    14,
                    161,
                },
                {
                    1,
                    68,
                    210,
                    33,
                    237,
                    190,
                    238,
                    194,
                },
                {
                    226,
                },
                {
                },
            }
            for R = 1, #Z do
                local Q = Z[R]
                ;
                local Z = __catlog_literals[9]
                ;
                for S = 1, #Q do
                    j = (j * 121 + 159) % 65521
                    ;
                    Z = Z .. F((Q[S] - j) % 256)
                end
                ;
                J[R] = Z
            end
            local j = b[J[4]]
            ;
            local F = b[J[5]]
            local F = b[J[1]]
            if j(F) ~= J[6] then
                c()
            end
            local Z = F[J[2]]
            local R = F[J[3]]
            if j(Z) == J[7] then
                if j(R) ~= J[7] then
                    c()
                end
                if Z() ~= nil then
                    c()
                end
                local F = false
                local Q = function()
                    F = true
                end
                R(Q, J[8])
                local S = function()
                    return 1
                end
                ;
                S()
                local S = Z()
                R()
                if F and S ~= Q then
                    c()
                end
            elseif j(R) == J[7] then
                c()
            end
        end
        local j = {
        }
        ;
        V(j)
        ;
        local F = {
        }
        ;
        do
            local J = B[1]
            ;
            local Z = C.sub
            ;
            local function R(Q, S)
                local L = e(Q, S, J)
                ;
                J = (J * 279 + x(L, 1) * 143 + #L) % 65521
                ;
                local J, Q = 1, #L
                ;
                while J <= Q do
                    local Q, S = x(L, J), x(L, J + 1)
                    ;
                    F[Q] = Z(L, J + 2, J + 1 + S)
                    ;
                    J = J + 2 + S
                end
            end
            ;
            R(__catlog_literals[10], 522730560)
            ;
            do
                local J, Z = b[F[16]], b[F[37]] or b[F[57]]
                ;
                if h[105] then
                    h[105](Z and Z[F[29]], Z and Z[F[36]], J and J[F[30]], J and J[F[87]], J and J[F[72]], J and J[F[17]], J and J[F[25]], J and J[F[52]], J and J[F[70]], J and J[F[53]])
                end
            end
            ;
            R(__catlog_literals[11], 792498918)
            ;
            R(__catlog_literals[12], 892335120)
            ;
            F[33] = F[21]
            ;
            F[41] = F[55]
            ;
            F[86] = F[30]
        end
        ;
        local J, Z, R, Q = F[33], F[45], F[41], F[62]
        local S, L, E, P = F[44], F[42], F[63], F[67]
        local i = {
            F[5],
            F[89],
            F[54],
            F[68],
            F[3],
            F[84],
            F[24],
            F[71],
            F[55],
            F[48],
            F[28],
            F[81],
            F[40],
            F[61],
            F[51],
            F[21],
            F[59],
        }
        local a, X, n, M = F[4], F[23], F[50], F[32]
        local q = b[F[11]]
        ;
        local u = b[F[88]]
        ;
        local I = {
        }
        ;
        I[F[34]] = b[F[34]]
        ;
        local D = b[F[28]]
        ;
        if j[F[28]] == nil then
            j[F[28]] = b[F[28]]
        end
        ;
        local t = b[F[21]]
        ;
        if j[F[21]] == nil then
            j[F[21]] = b[F[21]]
        end
        ;
        local U = b[F[55]]
        ;
        if j[F[55]] == nil then
            j[F[55]] = b[F[55]]
        end
        ;
        local O = D[F[65]]
        ;
        local k = t[F[35]]
        ;
        local v = t[F[2]]
        ;
        local o = D[F[58]]
        ;
        local N = D[F[64]]
        ;
        local w = U[F[1]]
        ;
        local d = U[F[47]] or b[F[47]]
        ;
        if j[F[47]] == nil then
            j[F[47]] = b[F[47]]
        end
        ;
        local p = b[F[37]] or b[F[57]]
        ;
        if j[F[37]] == nil then
            j[F[37]] = b[F[37]]
        end
        ;
        if j[F[57]] == nil then
            j[F[57]] = b[F[57]]
        end
        ;
        local z = p and p[F[29]]
        ;
        local f = p and p[F[85]]
        ;
        local G = b[F[66]]
        ;
        if j[F[66]] == nil then
            j[F[66]] = b[F[66]]
        end
        ;
        local H = b[F[6]]
        ;
        if j[F[6]] == nil then
            j[F[6]] = b[F[6]]
        end
        ;
        local W = b[F[77]]
        ;
        if j[F[77]] == nil then
            j[F[77]] = b[F[77]]
        end
        ;
        local _ = b[F[72]]
        ;
        if j[F[72]] == nil then
            j[F[72]] = b[F[72]]
        end
        ;
        local K = c
        ;
        local jj = c
        ;
        local function jA()
            if m[1] then
                c()
            end
        end
        local jY = s
        local function jY(jT, jB)
            local jC = jT[jB]
            ;
            return function(...)
                return jC(jT, ...)
            end
        end
        local jT = {
        }
        ;
        local jB = e
        ;
        local function jC(jF, jx, jb)
            local jm = C.sub
            ;
            local C = jB(jF, jx, (B[1] + (jb or 0)) % 2147483647)
            ;
            local jB, jF = 1, #C
            ;
            while jB <= jF do
                local jF = x(C, jB) + x(C, jB + 1) * 256
                ;
                local jx = x(C, jB + 2) + x(C, jB + 3) * 256
                ;
                jT[jF] = jm(C, jB + 4, jB + 3 + jx)
                ;
                jB = jB + 4 + jx
            end
        end
        jC(__catlog_literals[13], 1807656629, g)
        local function C(x)
            local jB = x()
            if jB ~= true then
                return false
            end
            return true
        end
        local x = true; g = 1344589777
        local jB = function(jF)
            return jF
        end
        local jF = (function()
            local jx = b[F[16]]
            ;
            local jb = jx and jx[F[30]]
            ;
            return {
                jb,
                jx and jx[F[87]],
                jx and jx[F[17]],
                jx and jx[F[80]],
                jx and jx[F[52]],
                jx and jx[F[14]],
                jx and jx[F[56]],
                jx and jx[F[19]],
                jx and jx[F[25]],
                jx and jx[F[70]],
                jx and jx[F[53]],
                jx and jx[F[31]],
                jx and jx[F[83]],
                jx and jx[F[78]],
                p and p[F[36]],
                p and p[F[26]],
                U and U[F[30]],
                U and U[F[7]],
                jb and jb(65536) or nil,
                65536,
                nil,
                h[78],
                p and p[F[10]],
                jx and jx[F[72]],
            }
        end)()
        ;
        local jx = b[F[75]]
        ;
        local jb, jm, jV, jr = F[69], F[46], F[73], F[79]
        ;
        local jb = b[F[58]]
        ;
        if j[F[58]] == nil then
            j[F[58]] = b[F[58]]
        end
        ;
        local jr = b[F[18]]
        ;
        if j[F[18]] == nil then
            j[F[18]] = b[F[18]]
        end
        ;
        local jJ = b[F[8]]
        ;
        if j[F[8]] == nil then
            j[F[8]] = b[F[8]]
        end
        ;
        local jc = b[F[12]]
        ;
        if j[F[12]] == nil then
            j[F[12]] = b[F[12]]
        end
        ;
        local jg = b[F[43]]
        ;
        if j[F[43]] == nil then
            j[F[43]] = b[F[43]]
        end
        ;
        local jh = b[S]
        ;
        local jl = nil
        ;
        local jl, js = nil, nil
        ;
        if j[F[75]] == nil then
            j[F[75]] = b[F[75]]
        end
        ;
        local jl = t
        ;
        local js = t[F[15]]
        ;
        local je = t[F[38]]
        ;
        local jy = b[F[49]]
        ;
        jC(__catlog_literals[14], 1862402707, g)
        g = 2013335100
        local jZ = {
        }
        ;
        do
            local jR = (function()
                local jQ, jS = jr(function()
                    return q(1)
                end)
                ;
                local jQ, jL = jr(function()
                    return q(2)
                end)
                ;
                if jb(jS) == R and jb(jL) == R then
                    if jS ~= jL then
                        if jS == _G then
                            return jL
                        end
                        ;
                        if jL == _G then
                            return jS
                        end
                        ;
                        return jL
                    end
                    ;
                    return jS
                end
                ;
                if jb(jS) == R then
                    return jS
                end
                ;
                if jb(jL) == R then
                    return jL
                end
                ;
                if jb(_ENV) == R then
                    return _ENV
                end
                ;
                return _G
            end)()
            ;
            local function jQ(jS, jL)
                local jE = e(jS, jL, (B[1] + (g or 0)) % 2147483647)
                ;
                local jS, jL = 1, #jE
                ;
                while jS <= jL do
                    local jL = v(jE, jS) + v(jE, jS + 1) * 256 + v(jE, jS + 2) * 65536 + v(jE, jS + 3) * 16777216
                    ;
                    local jP = v(jE, jS + 4) + v(jE, jS + 5) * 256
                    ;
                    local ji = js(jE, jS + 6, jS + 5 + jP)
                    ;
                    jS = jS + 6 + jP
                    ;
                    local jS = (jL + B[1]) % 2147483647
                    ;
                    jZ[#jZ + 1] = jS
                    ;
                    global_name_map[jS] = ji
                    if j[jS] == nil then
                        j[jS] = jR[ji]
                    end
                end
            end
            ;
            jQ(__catlog_literals[15], 323109564)
        end
        local jR = U[__catlog_literals[16]] or function(jQ)
            return jQ
        end
        ;
        local jQ = U
        ;
        local jQ = D
        ;
        local jQ = {
        }
        ;
        local jS = jc({
        }, {
            __mode = __catlog_literals[17],
        })
        local jL = {
        }
        local jE = jb(jx) == R and jx[n] or nil
        local function n()
            return (jE and jE()) or jL
        end
        local function jL()
            return jS[n()]
        end
        local function jE(jP, ji, ja, ...)
            if m[1] then
                jS[jP] = nil
                if ji ~= nil then
                    jA()
                end
                return 
            end
            jS[jP] = ji
            if not ja then
                G((...), 0)
            end
            return ...
        end
        local function jP(ji, ja, ...)
            local jX = n()
            local n = jS[jX]
            if m[1] then
                if n ~= nil then
                    jA()
                end
                return 
            end
            local m = {
                ji,
                false,
                0,
                0,
                false,
            }
            jS[jX] = m
            return jE(jX, n, jr(ja, m, ji, ...))
        end
        local m = 4294967296
        ;
        local function n(jS)
            local n = 0
            for jE = 1, #jS do
                n = ((n * 131) % m + v(jS, jE)) % m
            end
            return n
        end
        if jb(b) == R then
            jc(I, {
                [i[2]] = b,
                [i[13]] = 0,
            })
        elseif jb(_G) == R then
            jc(I, {
                [i[2]] = _G,
                [i[13]] = 0,
            })
        end
        local n = 0
        if q ~= nil then
            n = n + 2246822519
        end
        if u ~= nil and jb(u) == Q then
            n = n + 3266489917
        end
        local jS = 265829653
        ;
        for jE = 1, 10 do
            if (jE <= 5) then
                if not (jE > 3) then
                    if (jE <= 2) then
                        if (jE <= 1) then
                            jS = (jS * 22 + jE * 151 + 1793608193) % 2147483647
                        else
                            jS = (jS * 5 + jE * 683 + 1459339686) % 2147483647
                        end
                    else
                        jS = (jS * 21 + jE * 8 + 1531412149) % 2147483647
                    end
                else
                    if not (jE > 4) then
                        jS = (jS * 22 + jE * 919 + 1062492933) % 2147483647
                    else
                        jS = (jS * 5 + jE * 181 + 301188938) % 2147483647
                    end
                end
            else
                if (jE <= 8) then
                    if (jE <= 7) then
                        if (jE <= 6) then
                            jS = (jS * 15 + jE * 197 + 1657978161) % 2147483647
                        else
                            jS = (jS * 21 + jE * 99 + 44579185) % 2147483647
                        end
                    else
                        jS = (jS * 19 + jE * 343 + 916506558) % 2147483647
                    end
                else
                    if not (jE > 9) then
                        jS = (jS * 7 + jE * 779 + 2071912021) % 2147483647
                    else
                        jS = (jS * 6 + jE * 499 + 58920447) % 2147483647
                    end
                end
            end
        end
        ;
        local jE = (1824092066 - B[1] * 22265) % 2147483647
        ;
        local B = jE
        ;
        if jS ~= B then
            c()
        end
        local function jS(ji)
            local ja = (not ji) and (jF[84] ~= nil) and jF[84]() or false
            local ji = (1022743 + O(8.352) * 4093 + (ja and 0 or 2654476264) + n) % 2147483647
            return ji
        end
        k = jl[F[35]]
        ;
        v = jl[F[2]]
        ;
        t = jl
        ;
        local n = t and t[jm]
        local function jm()
            if jF[84] ~= nil and jF[84]() then
                return true
            end
            if jb(jh) == R and jb(jh[E]) == Q then
                local jl = jh[E]
                local function ji(ja)
                    if jb(ja) ~= Q then
                        return false
                    end
                    local jX, jn = jr(jl, ja, i[14])
                    if jX and jb(jn) == R and jb(jn[i[12]]) == Z and jn[i[12]] >= 0 then
                        return true
                    end
                    if jb(n) == Q then
                        local jl, jX = jr(n, ja)
                        if jl and jb(jX) == J then
                            return true
                        end
                    end
                    return false
                end
                local jl = {
                    O,
                    v,
                    k,
                    w,
                    js,
                    je,
                    W,
                    _,
                    G,
                    H,
                    jy,
                    jg,
                    z,
                    f,
                }
                for ja = 1, #jl do
                    local jX = jl[ja]
                    ;
                    if jX ~= nil and ji(jX) then
                        return true
                    end
                end
            end
            if jb(jh) == R and jb(jh[E]) ~= Q then
                local jl = jh[jV]
                if jb(jl) == Q then
                    local jV = {
                        O,
                        k,
                        v,
                        w,
                        js,
                        je,
                        jb,
                        W,
                        _,
                        G,
                        H,
                        jy,
                        jg,
                        jl,
                        z,
                        f,
                        jF[15],
                        jF[1],
                        jF[2],
                        jF[7],
                        jF[8],
                        jF[9],
                        jF[11],
                        jF[14],
                        jF[24],
                    }
                    for ji = 1, #jV do
                        local ja = jV[ji]
                        if jb(ja) == Q then
                            local jV, ji, jX = jr(jl, ja, i[8])
                            if jV and jb(jX) == Z and jX >= 0 then
                                return true
                            end
                        end
                    end
                end
            end
            if jb(jh) ~= R then
                return true
            end
            if jb(jh[L]) ~= Q then
                if jb(jh[P]) == Q then
                    return true
                end
                ;
                return false
            end
            if jb(n) == Q and jb(jh) == R and jb(jh[E]) == Q then
                local jV, jl = jr(jh[E], n, i[17])
                if jV and jb(jl) == R and (jl[i[1]] ~= i[3] or jl[i[10]] ~= 0 or jl[i[12]] ~= -1) then
                    return true
                end
            end
            if jb(jh[E]) == Q then
                local n, jV = jr(jh[E], jh[L], i[17])
                if n and jb(jV) == R and (jV[i[1]] ~= i[3] or jV[i[10]] ~= 0 or jV[i[12]] ~= -1) then
                    return true
                end
            end
            local E, n = jr(jh[L])
            if not E then
                return true
            end
            if n ~= nil then
                return true
            end
            if jb(jh[P]) == Q then
                local E = false
                local n = function()
                    E = true
                end
                local jV = jr(jh[P], n, i[6])
                if jV then
                    local jV = function()
                        return 1
                    end
                    ;
                    jV()
                    local jV, jl = jr(jh[L])
                    jr(jh[P])
                    if not jV then
                        return true
                    end
                    if E and jl ~= n then
                        return true
                    end
                end
            end
            local E, P = jr(jh[L])
            if not E then
                return true
            end
            if P ~= nil then
                return true
            end
            return false
        end
        local function E(P) end
        local P = p
        ;
        local n = P and P[F[29]]
        ;
        local jV = P and P[F[85]]
        ;
        local jh, jl, jS
        ;
        if n then
            local ji = n
            ;
            if ji(2147483648, 0) >= 0 then
                jh, jl, jS = ji, ji, ji
            else
                jh = function(n, ja)
                    return ji(n, ja) % m
                end
                ;
                jl = jh
                ;
                jS = ji
            end
        else
            local n = {
            }
            ;
            for ji = 0, 15 do
                n[ji] = {
                }
                ;
                for ja = 0, 15 do
                    local jX = 0
                    ;
                    local jn, jM = ji, ja
                    ;
                    for jq = 0, 3 do
                        local ju = jn % 2
                        ;
                        local jI = jM % 2
                        ;
                        if ju ~= jI then
                            jX = jX + 2 ^ jq
                        end
                        ;
                        jn = O(jn / 2)
                        ;
                        jM = O(jM / 2)
                    end
                    ;
                    n[ji][ja] = jX
                end
            end
            ;
            local function ji(ja, jX)
                local jn = ja % 16
                ;
                local jM = jX % 16
                ;
                return n[jn][jM] + n[(ja - jn) / 16][(jX - jM) / 16] * 16
            end
            ;
            jh = function(n, ja)
                return ji(n % 256, ja % 256)
            end
            ;
            local function n(ja, jX)
                ja = ja % m
                ;
                jX = jX % m
                ;
                if ja < 256 and jX < 256 then
                    return ji(ja, jX)
                end
                ;
                local jn, jM = 0, 1
                ;
                for jq = 1, 4 do
                    local jq, ju = ja % 256, jX % 256
                    ;
                    jn = jn + ji(jq, ju) * jM
                    ;
                    ja = (ja - jq) / 256
                    ;
                    jX = (jX - ju) / 256
                    ;
                    if ja == 0 and jX == 0 then
                        break
                    end
                    ;
                    jM = jM * 256
                end
                ;
                return jn
            end
            ;
            jl = n
            ;
            jS = function(n, ja)
                local jX = n % 256
                ;
                local jn = ja % 256
                ;
                return ji(jX, jn) + ji((n - jX) / 256, (ja - jn) / 256) * 256
            end
            ;
        end
        local n, ji
        ;
        if jV then
            local ja = jV
            ;
            if ja(2147483648, 2147483648) >= 0 then
                n = ja
            else
                n = function(jV, jX)
                    return ja(jV, jX) % m
                end
            end
        else
            local jV = {
            }
            ;
            for ja = 0, 15 do
                jV[ja] = {
                }
                ;
                for jX = 0, 15 do
                    local jn = 0
                    ;
                    local jM = 1
                    ;
                    local jq, ju = ja, jX
                    ;
                    for jI = 1, 4 do
                        if jq % 2 == 1 and ju % 2 == 1 then
                            jn = jn + jM
                        end
                        ;
                        jq = O(jq / 2)
                        ;
                        ju = O(ju / 2)
                        ;
                        jM = jM * 2
                    end
                    ;
                    jV[ja][jX] = jn
                end
            end
            ;
            local function ja(jX, jn)
                local jM = jX % 16
                ;
                local jq = jn % 16
                ;
                return jV[jM][jq] + jV[(jX - jM) / 16][(jn - jq) / 16] * 16
            end
            ;
            n = function(jV, jX)
                jV = jV % m
                ;
                jX = jX % m
                ;
                if jV < 256 and jX < 256 then
                    return ja(jV, jX)
                end
                ;
                local jn, jM = 0, 1
                ;
                for jq = 1, 4 do
                    local jq, ju = jV % 256, jX % 256
                    ;
                    jn = jn + ja(jq, ju) * jM
                    ;
                    jV = (jV - jq) / 256
                    ;
                    jX = (jX - ju) / 256
                    ;
                    if jV == 0 and jX == 0 then
                        break
                    end
                    ;
                    jM = jM * 256
                end
                ;
                return jn
            end
            ;
        end
        local jV = {
        }
        ;
        for ja = 0, 32 do
            jV[ja] = 2 ^ ja
        end
        ;
        local ja = P and jF[15]
        ;
        local P
        if ja then
            if ja(1, 31) >= 0 then
                P = ja
            else
                P = function(jX, jn)
                    return ja(jX, jn) % 4294967296
                end
            end
        else
            P = function(jX, jn)
                if jn >= 16 then
                    jn = jn - 16
                    ;
                    jX = ((jX % 65536) * 65536) + O(jX / 65536)
                end
                ;
                if jn == 0 then
                    return jX
                end
                ;
                local jM = jX % 65536
                ;
                local jq = O(jX / 65536)
                ;
                local ju = jV[jn]
                ;
                local jI = (jM * ju) % 65536
                ;
                local jD = (jq * ju + O((jM * ju) / 65536)) % 65536
                ;
                local jM = O(jX / jV[32 - jn])
                ;
                local jX = jI + jM
                ;
                return (jX % 65536) + ((jD + O(jX / 65536)) % 65536) * 65536
            end
        end
        ;
        local function jX()
            c()
        end
        local jn = 208
        ;
        local function jM(jq)
            if #jq == 0 or jb(jq[1]) ~= Z then
                return w(jq)
            end
            local ju = {
            }
            for jI = 1, #jq, jn do
                local jD = jI + jn - 1
                if jD > #jq then
                    jD = #jq
                end
                ju[#ju + 1] = k(d(jq, jI, jD))
            end
            return w(ju)
        end
        local jn = {
        }
        ;
        local jq = h
        ;
        local ju, jI, jD, jt, jU = nil, {
        }, V({
        }), nil, {
        }
        ;
        local jO = __catlog_literals[18]
        ;
        local jk
        ;
        local jv = 2412030399
        ;
        local jo = 60392
        ;
        local function jN(jw)
            return k(jw % 256, O(jw / 256) % 256, O(jw / 65536) % 256, O(jw / 16777216) % 256)
        end
        jn[90] = function(jw, jd)
            if jb(jw) ~= Z or jb(jd) ~= Z or jw ~= jw or jd ~= jd then
                jj()
            end
            ;
            if jw >= 0 and jw < 2097152 and jd >= 0 and jd < 4294967296 and jw % 1 == 0 and jd % 1 == 0 then
                return (jw * jd) % m
            end
            ;
            jw = O(jw % m)
            ;
            jd = O(jd % m)
            ;
            local jp = jw % 65536
            ;
            local jz = O(jw / 65536)
            ;
            local jw = jd % 65536
            ;
            local jf = O(jd / 65536)
            ;
            local jd = jp * jw
            ;
            local jG = jp * jf + jz * jw + O(jd / 65536)
            ;
            return (jd % 65536 + (jG % 65536) * 65536) % m
        end
        ;
        jn[60] = function(jw, jd, jp)
            local jz = jl(jw, jd)
            ;
            jz = jn[90](jl(jz, O(jz / 65536)), 2246822507)
            ;
            jz = (jz + jp * 2654435761) % m
            ;
            jz = jn[90](jl(jz, O(jz / 8192)), 3266489909)
            ;
            return (jl(jz, O(jz / 65536)) + jw) % m
        end
        ;
        jn[4] = function(jw, jd)
            local jp, jz = jn[90], O
            ;
            local jf = jw % 2147483647
            ;
            if jf == 0 then
                jf = 1
            end
            ;
            local jG = (jp(jw, 2246822519) + 3266489917) % 2147483647
            ;
            if jG == 0 then
                jG = 1
            end
            ;
            local jw = 2654435761 % 2147483647
            ;
            local jH, jW = jl, P
            ;
            local j_, jK = jF[19], jF[9]
            ;
            if j_ and jK and jF[7] and jF[11] and jd <= jF[20] then
                for Aj = 1, jd do
                    jf = (jf * 16807) % 2147483647
                    ;
                    jG = (jG * 48271) % 2147483647
                    ;
                    local AA = (jz(jf / 65536) + jz(jG / 256)) % 256
                    ;
                    local AY = jw % 4294967296
                    ;
                    AY = jH(AY, AY * 32 % 4294967296)
                    ;
                    AY = jH(AY, jz(AY / 2048) % 4294967296)
                    ;
                    AY = jH(AY, jp(jf + jG, 2654435761))
                    ;
                    AY = jH(AY, (jp(Aj, 2246822519) + AA * 1013) % 4294967296)
                    ;
                    AY = jW(AY, (Aj + AA) % 31 + 1)
                    ;
                    jw = AY % 4294967296
                    ;
                    jK(j_, Aj - 1, (AA + (jw % 256)) % 256)
                end
                ;
                local jK = jF[7](j_, 0, jd)
                ;
                jF[11](j_, 0, 0, jd)
                ;
                return jK
            end
            ;
            local j_ = {
            }
            ;
            for jK = 1, jd do
                jf = (jf * 16807) % 2147483647
                ;
                jG = (jG * 48271) % 2147483647
                ;
                local Aj = (jz(jf / 65536) + jz(jG / 256)) % 256
                ;
                local AA = jw % 4294967296
                ;
                AA = jH(AA, AA * 32 % 4294967296)
                ;
                AA = jH(AA, jz(AA / 2048) % 4294967296)
                ;
                AA = jH(AA, jp(jf + jG, 2654435761))
                ;
                AA = jH(AA, (jp(jK, 2246822519) + Aj * 1013) % 4294967296)
                ;
                AA = jW(AA, (jK + Aj) % 31 + 1)
                ;
                jw = AA % 4294967296
                ;
                j_[jK] = (Aj + (jw % 256)) % 256
            end
            ;
            if jd <= 240 then
                return k(d(j_, 1, jd))
            end
            ;
            return jM(j_)
        end
        ;
        jn[151] = function(jw, jd)
            local jp = #jw
            ;
            local jz, jf, jG, jH, jW = jF[19], jF[5], jF[10], jF[9], z
            ;
            if jz and jF[2] and jf and jG and jH and jF[7] and jF[11] and jW and jp <= jF[20] then
                local j_, jK, Aj = jF[2](jw), jF[2](jd), jp - jp % 4
                ;
                for AA = 0, Aj - 1, 4 do
                    jG(jz, AA, jW(jf(j_, AA), jf(jK, AA)))
                end
                ;
                for jf = Aj + 1, jp do
                    jH(jz, jf - 1, jh(v(jw, jf), v(jd, jf)))
                end
                ;
                local jf = jF[7](jz, 0, jp)
                ;
                jF[11](jz, 0, 0, jp)
                ;
                return jf
            end
            ;
            local jz = {
            }
            ;
            local jf, jG = jh, v
            ;
            for jH = 1, jp do
                jz[jH] = jf(jG(jw, jH), jG(jd, jH))
            end
            ;
            if jp <= 240 then
                return k(d(jz, 1, jp))
            end
            ;
            return jM(jz)
        end
        ;
        jn[144] = function(jw, jd)
            if #jw ~= #jd or #jw < 1 then
                K(12)
            end
            ;
            return jn[151](jw, jd)
        end
        ;
        jn[50] = function(jw, jd, jp)
            jp = jp or 0
            ;
            if jt ~= jw then
                jt = jw
                ;
                jU = {
                }
                ;
                for jt = 1, 32 do
                    jU[jt] = v(jw, jt)
                end
            end
            ;
            local jt, jw, jz, jf = jU, jn[90], jl, O
            ;
            local jG = 0
            ;
            local jH = (jd + jw(jp, 131)) % 2147483647
            ;
            local jd = jw(jH, 2654435761) % 2147483647
            ;
            for jp = 1, 32 do
                local jW = jt[jp]
                ;
                jG = (jG * 33 + jW + jd) % 2147483647
                ;
                jG = jz(jG, jw(jG + jp * 7919 + jt[((jp + jH - 2) % 32) + 1] * 131, 2246822519) % 2147483647)
                ;
                jG = (jG + jf(jG / 65536) * 3 + jW * 257) % 2147483647
            end
            ;
            for jp = 32, 1, -1 do
                local jf = jt[jp]
                ;
                jG = (jG * 33 + jf + jd + jp * 40503) % 2147483647
                ;
                jG = jz(jG, jw(jG + jp * 131 + jf * 17, 3266489917) % 2147483647)
            end
            ;
            for jt = 1, 16 do
                jG = jz((jG * 33 + jt * 2654435761 + jd) % 2147483647, jw(jG + jt, 2246822519) % 2147483647)
            end
            ;
            return ((jG + 1) * 33 + jz(B, jE) * 2654435761) % 2147483647 + 1
        end
        ;
        jn[3] = function(jt, jw)
            if ju ~= jt then
                ju = jt
                ;
                jI = {
                }
                ;
                jD = V({
                })
                ;
                for ju = 1, 32 do
                    jI[ju] = v(jt, ju)
                end
            end
            ;
            local ju = jD[jw]
            ;
            if ju ~= nil then
                return ju
            end
            ;
            local ju = jI
            ;
            local jI = jS
            ;
            local jS = (jw * 40503 + 97) % 65536
            ;
            local jt = 0
            ;
            for jd = 1, 32 do
                local jp = ju[((jd + jw - 2) % 32) + 1]
                ;
                jt = jt + jw
                ;
                jS = jI((jS + jp + jt) % 65536, ((jS + jd) * 40503) % 65536)
                ;
                jS = (jS * 257 + jp + jt) % 65536
            end
            ;
            jD[jw] = jS
            ;
            return jS
        end
        ;
        jn[55] = function(jS, ju, jI, jD)
            jD = jD or 0
            ;
            local jt, jw, jd, jp, jz = jn[90], jl, jh, O, v
            ;
            local jh = #jS
            ;
            local jf = jn[4]((jn[50](ju, jI, jD) + jt(jh, 2246822519) % 2147483647 + (jh % 251) * 40503) % 2147483647 + 1, jh)
            ;
            local jG = jU
            ;
            local jU = {
            }
            ;
            local jH = (jG[((jI - 1) % 32) + 1] or jz(ju, ((jI - 1) % 32) + 1)) + jt(jI, 40503) % 2147483647 + (jD % 251) + jw(B, jE)
            ;
            local jD = jI % 256
            ;
            for jw = 1, jh do
                local jW = (jH + (jG[((jw - 1) % 32) + 1] or jz(ju, ((jw - 1) % 32) + 1)) + jw * 7919 + jt(jI + jw, 2246822519) % 251 + jt(jI * jw + 1, 3266489917) % 251) % 8
                ;
                local ju = jz(jS, jw)
                ;
                local jS = jz(jf, jw)
                ;
                if jW < 4 then
                    if jW < 2 then
                        if jW < 1 then
                            jU[jw] = jd(ju, jS)
                        else
                            local jt = (jw * 7 + jI) % 256
                            ;
                            local jz = ju - jt
                            ;
                            if jz < 0 then
                                jz = jz + 256
                            end
                            ;
                            jU[jw] = jd(jz, jS)
                        end
                    else
                        if jW < 3 then
                            local jt = (jw + jI) % 7 + 1
                            ;
                            local jz = jV[jt]
                            ;
                            local jf = (ju % jz) * jV[8 - jt] + jp(ju / jz)
                            ;
                            local jt = jf - jS
                            ;
                            if jt < 0 then
                                jt = jt + 256
                            end
                            ;
                            jU[jw] = (jt * 171) % 256
                        else
                            local jt = jd(ju, jS)
                            ;
                            jU[jw] = ((jt % 16) * 16) + jp(jt / 16)
                        end
                    end
                else
                    if jW < 6 then
                        if jW < 5 then
                            local jt = (jw * 31 + jI * 17) % 256
                            ;
                            local jz = jd(ju, jd(jS, jD))
                            ;
                            local jD = jz - jt
                            ;
                            if jD < 0 then
                                jD = jD + 256
                            end
                            ;
                            jU[jw] = jD % 256
                        else
                            local jD = (jw * 13 + jI) % 256
                            ;
                            local jt = (ju - jS - jD) % 256
                            ;
                            jU[jw] = (jt * 205) % 256
                        end
                    else
                        if jW < 7 then
                            local jD = (jw + jI) % 7 + 1
                            ;
                            local jt = jV[jD]
                            ;
                            local jz = jd(ju, jS)
                            ;
                            jU[jw] = (jz % jt) * jV[8 - jD] + jp(jz / jt)
                        else
                            local jD = (jw * 7 + jI * 3) % 256
                            ;
                            local jI = ju - jD
                            ;
                            if jI < 0 then
                                jI = jI + 256
                            end
                            ;
                            jU[jw] = jd((jI * 183) % 256, jS)
                        end
                    end
                end
            end
            ;
            if jh <= 240 then
                return k(d(jU, 1, jh))
            end
            ;
            return jM(jU)
        end
        ;
        jn[131] = function(jh, jS, ju)
            return jN(jh) .. jN(jS) .. jN(ju)
        end
        ;
        jn[143] = function(jh, jS, ju, jI, jD, jt, jU)
            local jw = (v(jt, (jU - 1) % 32 + 1) * 60665 + jU) % 2147483647
            ;
            jw = (jw * 235 + jh) % 2147483647
            ;
            jw = (jw * 235 + jS) % 2147483647
            ;
            jw = (jw * 235 + ju) % 2147483647
            ;
            jw = (jw * 235 + jI) % 2147483647
            ;
            return (jw * 235 + jD) % 2147483647
        end
        ;
        jn[20] = function(jh, jS, ju)
            if o == nil or (jh == 0 and 1 / jh < 0) then
                return jh
            end
            ;
            if o(jh) == M then
                return N(jh) or jh
            end
            ;
            return jh
        end
        ;
        jn[51] = function(jh, jS)
            return jh + jS
        end
        ;
        jn[75] = function(jh, jS)
            return jh - jS
        end
        ;
        jn[48] = function(jh)
            if jb(jh) ~= Z then
                return jh
            end
            ;
            return jl(jn[90](jh, jv), jo) % m
        end
        ;
        do
            local jh = b[F[16]]
            ;
            jF[68] = D and D[F[13]]
            ;
            jF[42] = jJ
            ;
            local jS = {
                {
                    D,
                    F[65],
                    O,
                },
                {
                    t,
                    F[35],
                    k,
                },
                {
                    t,
                    F[2],
                    v,
                },
                {
                    t,
                    F[15],
                    js,
                },
                {
                    t,
                    F[38],
                    je,
                },
                {
                    U,
                    F[1],
                    w,
                },
                {
                    b,
                    F[12],
                    jc,
                },
                {
                    b,
                    F[8],
                    jJ,
                },
                {
                    b,
                    F[58],
                    jb,
                },
                {
                    b,
                    F[77],
                    W,
                },
                {
                    b,
                    F[72],
                    _,
                },
                {
                    b,
                    F[18],
                    jr,
                },
                {
                    b,
                    F[66],
                    G,
                },
                {
                    b,
                    F[6],
                    H,
                },
                {
                    b,
                    F[49],
                    jy,
                },
                {
                    b,
                    F[43],
                    jg,
                },
                {
                    b,
                    F[11],
                    q,
                },
                {
                    b,
                    F[88],
                    u,
                },
                {
                    p,
                    F[29],
                    z,
                },
                {
                    p,
                    F[85],
                    f,
                },
                {
                    p,
                    F[36],
                    ja,
                },
                {
                    jx,
                    F[86],
                    jx and jx[F[86]],
                },
                {
                    jx,
                    F[27],
                    jx and jx[F[27]],
                },
                {
                    jx,
                    F[82],
                    jx and jx[F[82]],
                },
                {
                    jx,
                    F[69],
                    jx and jx[F[69]],
                },
                {
                    jh,
                    F[30],
                    jF[1],
                },
                {
                    jh,
                    F[87],
                    jF[2],
                },
                {
                    jh,
                    F[17],
                    jF[3],
                },
                {
                    jh,
                    F[80],
                    jF[4],
                },
                {
                    jh,
                    F[52],
                    jF[5],
                },
                {
                    jh,
                    F[14],
                    jF[6],
                },
                {
                    jh,
                    F[56],
                    jF[7],
                },
                {
                    jh,
                    F[19],
                    jF[8],
                },
                {
                    jh,
                    F[25],
                    jF[9],
                },
                {
                    jh,
                    F[70],
                    jF[10],
                },
                {
                    jh,
                    F[53],
                    jF[11],
                },
                {
                    jh,
                    F[31],
                    jF[12],
                },
                {
                    jh,
                    F[83],
                    jF[13],
                },
                {
                    jh,
                    F[78],
                    jF[14],
                },
                {
                    jh,
                    F[72],
                    jF[24],
                },
            }
            ;
            local q = {
            }
            ;
            local D = {
            }
            ;
            local t = 0
            ;
            for U = 1, #jS do
                local p = jS[U]
                ;
                if jb(p[1]) == R and jb(p[2]) == J and jb(p[3]) == Q then
                    t = t + 1
                    ;
                    q[t] = {
                        p[1],
                        p[3],
                        #p[2],
                    }
                    ;
                    D[t] = p[2]
                end
            end
            local U = jM(D)
            ;
            local p = jn[4]((B + 9187) % 2147483647 + 1, #U)
            ;
            local B = jn[151](U, p)
            ;
            U = nil
            ;
            jS = nil
            ;
            D = nil
            ;
            jF[84] = function()
                local D = jn[151](B, p)
                ;
                local B = 1
                ;
                for U = 1, t do
                    local t = q[U]
                    ;
                    local q = t[3]
                    ;
                    local U = js(D, B, B + q - 1)
                    ;
                    B = B + q
                    ;
                    if t[1][U] ~= nil and t[1][U] ~= t[2] then
                        return true
                    end
                end
                return false
            end
        end
        ;
        do
            local B = (jE + 7919) % 2147483647
            for q = 1, 89 do
                if F[q] ~= nil then
                    local D = {
                    }
                    for t = 1, 6 + (q % 5) do
                        B = (B * 48271 + 12345) % 2147483647
                        D[t] = k(97 + (B % 26))
                    end
                    F[q] = w(D)
                end
            end
        end
        local B = jc({
        }, {
            [i[2]] = function(F, q)
                local D = jn[48](q)
                ;
                if jb(q) == Z then
                    F[q] = D
                end
                ;
                return D
            end,
            [i[13]] = 0,
        })
        ;
        for F = 1, #jZ do
            local q = jZ[F]
            ;
            local F = jn[48](q)
            ;
            if F ~= q then
                j[F] = j[q]
                ;
                j[q] = nil
                global_name_map[F] = global_name_map[q]
            end
        end
        ;
        jZ = nil
        ;
        jC(__catlog_literals[19], 1077231921, g)
        g = 94431100
        local function C(F, x, q)
            E()
            ;
            local D = #F
            ;
            local t = 1
            ;
            local function U()
                if t > D then
                    jj()
                end
                ;
                local p = v(F, t)
                ;
                t = t + 1
                ;
                return p
            end
            ;
            local function p()
                if t + 1 > D then
                    jj()
                end
                ;
                local f = v(F, t) + v(F, t + 1) * 256
                ;
                t = t + 2
                ;
                return f
            end
            ;
            local function f()
                if t + 3 > D then
                    jj()
                end
                ;
                local jx = v(F, t) + v(F, t + 1) * 256 + v(F, t + 2) * 65536 + v(F, t + 3) * 16777216
                ;
                t = t + 4
                ;
                return jx
            end
            ;
            local function jx(jg)
                if jg < 0 or jg > 67108864 or t + jg - 1 > D then
                    jj()
                end
                ;
                local jh = js(F, t, t + jg - 1)
                ;
                t = t + jg
                ;
                return jh
            end
            ;
            local F, jg, jh, je, jZ, jS, jE, ja, ju, jI = 0, 0, {
            }, 0, {
            }, {
            }, nil, 0, {
            }, x
            ;
            local jD, jt, jU, jv
            ;
            local jo, jw, jd, jp = {
            }, {
            }, {
            }, {
            }
            ;
            V(jh)
            ;
            r(function()
                x = nil
                ;
                jI = nil
                ;
                jt = nil
                ;
                jU = nil
                ;
                jv = nil
            end)
            ;
            local jd, jz = 1, 0
            ;
            local jf = {
                [10] = 1,
                [5] = 2,
                [3] = 3,
                [6] = 4,
                [7] = 5,
                [1] = 6,
                [2] = 7,
                [8] = 8,
                [4] = 9,
                [9] = 10,
                [87] = 11,
                [14] = 12,
            }
            ;
            local jG, jH, jW, j_, jK = V({
            }), V({
            }), V({
            }), V({
            }), 0
            ;
            local function Aj(AA, AY)
                if jg <= 65535 then
                    return v(AA, AY) + v(AA, AY + 1) * 256
                end
                return v(AA, AY) + v(AA, AY + 1) * 256 + v(AA, AY + 2) * 65536 + v(AA, AY + 3) * 16777216
            end
            ;
            local function AA(AY, AT, AB, AC, AF)
                AF = AF or 0
                ;
                if AF >= 32 then
                    return jj()
                end
                ;
                if jb(AT) ~= Z or AT < 1 or AT > jg or AT ~= O(AT) then
                    K(12)
                end
                ;
                local Ax = ((AT * 1691033 + 118505) % jg) + 1
                ;
                local Ab = ((Ax * jd + jz) % jg) + 1
                ;
                local Ax = jh[Ab]
                ;
                if jD ~= nil and Ax ~= jD[Ab] then
                    K(344)
                end
                ;
                AB = AB or 0
                ;
                local Am = jW[AT]
                ;
                if Am ~= nil then
                    if AB == 0 then
                        if Am == 1 then
                            AB = jn[60](jF[74](AC and AC[4] or 0), ((AC and AC[1] or 0) * 7143 + (AC and AC[3] or 0) * 643 + 53) % m, 8) % 2147483646 + 1
                        elseif Am == 2 then
                            AB = ((AC and AC[1] or 0) * 7143 + (y % 4093) + 121) % 65521
                            ;
                            if AB == 0 then
                                AB = 1
                            end
                        else
                            AB = ((y % 4093) * 459 + 1565) % 65521
                            ;
                            if AB == 0 then
                                AB = 1
                            end
                        end
                    end
                    ;
                    if jH[AT] == AB then
                        local AV = jG[AT]
                        ;
                        if AV ~= nil then
                            return AV
                        end
                    end
                end
                ;
                if jZ ~= nil then
                    local AV = O((AT - 1) / 7) + 1
                    ;
                    if jE(AV) ~= jZ[AV] then
                        K(344)
                    end
                end
                ;
                local AV = x
                ;
                if jt ~= nil then
                    local Ar = #Ax
                    ;
                    local AJ = (Ar < 32) and Ar or 32
                    ;
                    Ax = jn[151](js(Ax, 1, AJ), jn[4]((jv + Ab * 40503 + Ar * 131) % 2147483647 + 1, AJ)) .. js(Ax, AJ + 1, Ar)
                    ;
                    AV = jn[151](jU, jt)
                end
                ;
                Am = (v(Ax, 1) - v(AV, (Ab % 32) + 1)) % 256
                ;
                Ax = js(Ax, 2)
                ;
                if AB == 0 then
                    if Am == 1 then
                        AB = jn[60](jF[74](AC and AC[4] or 0), ((AC and AC[1] or 0) * 7143 + (AC and AC[3] or 0) * 643 + 53) % m, 8) % 2147483646 + 1
                    elseif Am == 2 then
                        AB = ((AC and AC[1] or 0) * 7143 + (y % 4093) + 121) % 65521
                        ;
                        if AB == 0 then
                            AB = 1
                        end
                    else
                        AB = ((y % 4093) * 459 + 1565) % 65521
                        ;
                        if AB == 0 then
                            AB = 1
                        end
                    end
                end
                ;
                local Ab = jn[55](Ax, AV, AT, AB)
                ;
                local Ax = jf[v(Ab, 1)]
                ;
                if not Ax then
                    jj()
                end
                ;
                local jf = (jg <= 65535) and 2 or 4
                ;
                local Ar
                ;
                local AJ = (Ax * 161 + 179) % 269
                ;
                if AJ > 122 then
                    if AJ <= 177 then
                        if AJ <= 175 then
                            if AJ <= 124 then
                                if AJ == 124 then
                                    if #Ab ~= 2 then
                                        K(12)
                                    end
                                    ;
                                    Ar = v(Ab, 2) == 1
                                else
                                    K(12)
                                end
                            else
                                if AJ == 175 then
                                    local Ax = v(Ab, 2)
                                    ;
                                    if Ax < 2 or #Ab ~= 2 + Ax * 2 * jf then
                                        K(12)
                                    end
                                    ;
                                    local Ac = {
                                    }
                                    ;
                                    local Ag = 3
                                    ;
                                    for Ah = 1, Ax do
                                        local Ax, Al = Aj(Ab, Ag), Aj(Ab, Ag + jf)
                                        ;
                                        Ag = Ag + 2 * jf
                                        ;
                                        Ac[Ah] = jn[144](AA(AY, Ax, 0, AC, AF + 1), AA(AY, Al, 0, AC, AF + 1))
                                    end
                                    ;
                                    Ar = jM(Ac)
                                else
                                    K(12)
                                end
                            end
                        else
                            if AJ == 177 then
                                local Ax = v(Ab, 2) + v(Ab, 3) * 256 + v(Ab, 4) * 65536 + v(Ab, 5) * 16777216
                                ;
                                local Ac = jB(js(Ab, 6, #Ab))
                                ;
                                if #Ac ~= Ax then
                                    K(12)
                                end
                                ;
                                Ar = Ac
                            else
                                K(12)
                            end
                        end
                    else
                        if AJ <= 230 then
                            if AJ > 228 then
                                if AJ == 230 then
                                    if #Ab ~= 1 + 2 * jf then
                                        K(12)
                                    end
                                    ;
                                    local Ax, Ac = Aj(Ab, 2), Aj(Ab, 2 + jf)
                                    ;
                                    if Ax < 1 or Ac < 1 or Ax > jg or Ac > jg or Ax == AT or Ac == AT or Ax == Ac then
                                        K(12)
                                    end
                                    ;
                                    local Ag = AA(AY, Ax, 0, AC, AF + 1)
                                    ;
                                    local Ax = AA(AY, Ac, 0, AC, AF + 1)
                                    ;
                                    if jb(Ag) ~= Z or jb(Ax) ~= Z then
                                        K(12)
                                    end
                                    ;
                                    Ar = Ag + Ax
                                else
                                    K(12)
                                end
                            else
                                if AJ == 228 then
                                    local Ax = v(Ab, 2)
                                    ;
                                    if Ax < 1 or #Ab ~= 2 + Ax then
                                        K(12)
                                    end
                                    ;
                                    Ar = jn[20](v(Ab, 3) * 256 + Ax, AT, AV)
                                else
                                    K(12)
                                end
                            end
                        else
                            if AJ == 232 then
                                local Ax = v(Ab, 2)
                                ;
                                local Ac = 3
                                ;
                                if Ax == 255 then
                                    Ax = v(Ab, 3) + v(Ab, 4) * 256 + v(Ab, 5) * 65536 + v(Ab, 6) * 16777216
                                    ;
                                    Ac = 7
                                end
                                ;
                                if Ax + Ac - 1 ~= #Ab then
                                    K(12)
                                end
                                ;
                                Ar = js(Ab, Ac, Ac + Ax - 1)
                            else
                                K(12)
                            end
                        end
                    end
                else
                    if AJ <= 67 then
                        if AJ <= 16 then
                            if AJ <= 14 then
                                if AJ == 14 then
                                    if #Ab ~= 2 + 2 * jf then
                                        K(12)
                                    end
                                    ;
                                    local Ax, Ac, Ag = Aj(Ab, 2), Aj(Ab, 2 + jf), v(Ab, 2 + 2 * jf)
                                    ;
                                    if Ax < 1 or Ac < 1 or Ax > jg or Ac > jg or Ax == AT or Ac == AT or (Ag ~= 0 and Ag ~= 1) then
                                        K(12)
                                    end
                                    ;
                                    local Ah = AA(AY, Ax, 0, AC, AF + 1)
                                    ;
                                    local Ax = AA(AY, Ac, 0, AC, AF + 1)
                                    ;
                                    Ar = ((Ah == Ax) == (Ag == 1))
                                else
                                    K(12)
                                end
                            else
                                if AJ == 16 then
                                    if #Ab ~= 1 + jf then
                                        K(12)
                                    end
                                    ;
                                    local Ax = Aj(Ab, 2)
                                    ;
                                    if Ax < 1 or Ax > jg or Ax >= AT then
                                        K(12)
                                    end
                                    ;
                                    Ar = AA(AY, Ax, 0, AC, AF + 1)
                                else
                                    K(12)
                                end
                            end
                        else
                            if AJ == 67 then
                                if #Ab ~= 3 + jf then
                                    K(12)
                                end
                                ;
                                local Ax = Aj(Ab, 2)
                                ;
                                if Ax < 1 or Ax > jg then
                                    K(12)
                                end
                                ;
                                Ar = jn[144](js(Ab, 2 + jf, #Ab), js(Ab, 2 + jf, #Ab))
                            else
                                K(12)
                            end
                        end
                    else
                        if AJ > 71 then
                            if AJ == 122 then
                                if #Ab ~= 1 + jf then
                                    K(12)
                                end
                                ;
                                local jf = Aj(Ab, 2)
                                ;
                                if jf < 1 or jf > jg or jf == AT then
                                    K(12)
                                end
                                ;
                                local Aj = AA(AY, jf, 0, AC, AF + 1)
                                ;
                                if jb(Aj) ~= J then
                                    K(12)
                                end
                                ;
                                local jf = W(Aj)
                                ;
                                if jb(jf) ~= Z then
                                    K(12)
                                end
                                ;
                                if jf == 0 and v(Aj, 1) == 45 then
                                    jf = -1 * 0
                                end
                                ;
                                Ar = jf
                            else
                                K(12)
                            end
                        else
                            if AJ > 69 then
                                if AJ == 71 then
                                    if v(Ab, 2) == 255 and #Ab == 6 then
                                        Ar = jn[20](v(Ab, 3) + v(Ab, 4) * 256 + v(Ab, 5) * 65536 + v(Ab, 6) * 16777216 - 2147483648, AT, AV)
                                    else
                                        local jf = v(Ab, 2) + v(Ab, 3) * 256
                                        ;
                                        if jf + 3 ~= #Ab then
                                            K(12)
                                        end
                                        ;
                                        local Aj = js(Ab, 4, 3 + jf)
                                        ;
                                        local jf = W(Aj)
                                        ;
                                        if jf == 0 and v(Aj, 1) == 45 then
                                            Ar = -1 * 0
                                        else
                                            Ar = jn[20](jf, AT, AV)
                                        end
                                    end
                                else
                                    K(12)
                                end
                            else
                                if AJ == 69 then
                                    if #Ab < 4 then
                                        K(12)
                                    end
                                    ;
                                    local jf = v(Ab, 2) + v(Ab, 3) * 256
                                    ;
                                    if jf < 1 or #Ab ~= 3 + 2 * jf then
                                        K(12)
                                    end
                                    ;
                                    local Aj = js(Ab, 4, 3 + jf)
                                    ;
                                    local AY = js(Ab, 4 + jf, 3 + 2 * jf)
                                    ;
                                    if Aj == AY then
                                        K(12)
                                    end
                                    ;
                                    Ar = jn[144](Aj, AY)
                                else
                                    K(12)
                                end
                            end
                        end
                    end
                end
                ;
                jW[AT] = Am
                ;
                jH[AT] = AB
                ;
                if Ar ~= nil then
                    if jb(Ar) ~= J then
                        jG[AT] = Ar
                    elseif #Ar <= 64 then
                        jK = (jK % 32) + 1
                        ;
                        local jf = j_[jK]
                        ;
                        if jf ~= nil and jf ~= AT then
                            jG[jf] = nil
                        end
                        ;
                        j_[jK] = AT
                        ;
                        jG[AT] = Ar
                    end
                end
                ;
                return Ar
            end
            ;
            local function jf(Aj, AY)
                jA()
                local AT = jL()
                if not AT or not AT[2] then
                    return c()
                end
                local AB = AT[5]
                local AC = AB[10]
                if not (AC % 2 == 1 and AY == AB[9] or AC % 4 >= 2 and AY == AB[5] or AC % 8 >= 4 and AY == AB[1]) then
                    return c()
                end
                return AA(Aj, AY, 0, AT)
            end
            jF[49] = function(Aj)
                jA()
                local AY = jL()
                if not AY or not AY[2] or AY[5][10] < 8 then
                    return c()
                end
                return AA(nil, Aj, 0, AY)
            end
            local Aj = jc({
            }, {
                [i[2]] = jf,
                [i[13]] = 0,
                [i[4]] = c,
            })
            ;
            do
                F = p()
                ;
                if F ~= q then
                    jj()
                end
                for q = 1, F do
                    jo[q] = p()
                    ;
                    jp[q] = p()
                    local jf = U()
                    ;
                    local AY = jx(5)
                    ;
                    local AT = U()
                    if jf > 3 or (AT ~= 0 and (jf ~= 0 or AY ~= __catlog_literals[20])) then
                        jj()
                    end
                    jw[q] = {
                        0,
                        jf,
                        AY,
                        AT ~= 0 and jx(AT) or false,
                    }
                end
                for q = 1, 11 do
                    jp[F + q] = p()
                end
            end
            do
                jg = f()
                ;
                if jg > 67108864 then
                    K(6)
                end
                ;
                for q = 1, jg do
                    local p = U()
                    ;
                    if p == 255 then
                        p = f()
                    end
                    ;
                    if p < 1 or p > 67108864 then
                        K(8)
                    end
                    ;
                    jh[q] = jx(p)
                end
                ;
                if jg > 1 then
                    jd = (jn[50](x, 927874) % 1999999) + 2
                    ;
                    jz = (jn[50](x, 930733) % 1000000) + 1
                    ;
                    local function q(U, p)
                        while p ~= 0 do
                            U, p = p, U % p
                        end
                        ;
                        return U
                    end
                    ;
                    for U = 1, 64 do
                        if q(jd, jg) == 1 then
                            break
                        end
                        ;
                        jd = jd + 1
                    end
                    ;
                    if q(jd, jg) ~= 1 then
                        jd = 1
                    end
                end
            end
            do
                ja = f()
                ;
                if ja < 1 or ja > O((D - t + 1) / 69) then
                    jj()
                end
                ;
                for q = 1, ja do
                    local U = f()
                    ;
                    if U < 65 or U > D - t + 1 then
                        jj()
                    end
                    ;
                    ju[q] = {
                        jx(U),
                        U,
                    }
                end
            end
            do
                je = f()
                ;
                if je ~= O((jg + 7 - 1) / 7) then
                    K(6)
                end
                ;
                for q = 1, je do
                    jZ[q] = jx(16)
                end
                ;
                local function q(U)
                    return k(U % 256, O(U / 256) % 256, O(U / 65536) % 256, O(U / 16777216) % 256)
                end
                ;
                jE = function(U)
                    local p = jS[U]
                    ;
                    if p ~= nil then
                        return p
                    end
                    ;
                    local p = {
                        __catlog_literals[21],
                        q(U),
                    }
                    ;
                    local f = (U - 1) * 7 + 1
                    ;
                    local jx = f + 7 - 1
                    ;
                    if jx > jg then
                        jx = jg
                    end
                    ;
                    for ja = f, jx do
                        local f = ((ja * 1691033 + 118505) % jg) + 1
                        ;
                        local jx = ((f * jd + jz) % jg) + 1
                        ;
                        local f = jh[jx]
                        ;
                        p[#p + 1] = q(#f)
                        ;
                        p[#p + 1] = f
                    end
                    ;
                    local q = js(h[28](x, w(p)), 1, 16)
                    ;
                    jS[U] = q
                    ;
                    return q
                end
            end
            do
                jI = x
                ;
                if jg >= 1 then
                    local q = AA(nil, 1222, (26143 + y) % 65521)
                    ;
                    local U = 0
                    ;
                    local p = jb(q)
                    ;
                    if p == J then
                        for f = 1, #q do
                            U = (U * 131 + v(q, f)) % 2147483647
                        end
                    elseif p == Z then
                        U = O(q * 2654435761) % 2147483647
                        ;
                        if U < 0 then
                            U = U + 2147483647
                        end
                    else
                        U = (q == true) and 16777619 or 12345
                    end
                    ;
                    local q = {
                    }
                    ;
                    for p = 1, #x do
                        q[p] = (v(x, p) + O(U / (2 ^ ((p % 4) * 8)))) % 256
                    end
                    ;
                    jI = jM(q)
                end
            end
            do
                local q = {
                }
                ;
                local U = {
                }
                ;
                for p = 1, F do
                    local f = (jo[p] - jn[3](jI, p)) % 65536
                    ;
                    if f < 1 or f > F or q[f] then
                        jj()
                    end
                    ;
                    q[f] = true
                    ;
                    jw[p][1] = f
                    ;
                    jR(jw[p])
                    ;
                    U[p] = (jp[p] - jn[3](jI, p + F)) % 65536
                end
                ;
                for q = 1, 11 do
                    U[F + q] = (jp[F + q] - jn[3](jI, F + q + F)) % 65536
                end
                ;
                jF[112] = jR(U)
                ;
                if t ~= D + 1 then
                    jj()
                end
            end
            local function F(q, D)
                return AA(nil, q, D * 4099)
            end
            ;
            local function q(D)
                for t = 1, je do
                    if jE(t) ~= jZ[t] then
                        K(344)
                    end
                end
                ;
                jZ = nil
                ;
                jS = nil
                ;
                jE = nil
                ;
                jD = V({
                })
                ;
                local t = jn[50](D, 1, 0)
                ;
                jv = t
                ;
                for U = 1, jg do
                    local p = jh[U]
                    ;
                    local f = #p
                    ;
                    local jx = (f < 32) and f or 32
                    ;
                    local je = jn[151](js(p, 1, jx), jn[4]((t + U * 40503 + f * 131) % 2147483647 + 1, jx)) .. js(p, jx + 1, f)
                    ;
                    jh[U] = je
                    ;
                    jD[U] = je
                    ;
                end
                jG = V({
                })
                ;
                jH = V({
                })
                ;
                jW = V({
                })
                ;
                j_ = V({
                })
                ;
                jK = 0
                ;
                jt = D
                ;
                jU = jn[151](x, D)
                ;
                x = nil
                ;
            end
            ;
            local function x(D, t, U, p)
                jA()
                if jb(D) ~= Z or D % 1 ~= 0 or D < 1 or D > jg then
                    return jj()
                end
                return AA(nil, D, 0, {
                    t,
                    false,
                    U,
                    p,
                })
            end
            return Aj, ju, jg, jw, F, jI, q, x
        end
        ;
        local function F(x, q, D)
            local t = #x
            ;
            local U = {
            }
            ;
            local p = 1
            for f = 1, q do
                local q = (f * 2654435761) % (t > 0 and t or 1)
                ;
                local jx = (t > 0) and v(x, q + 1) or f
                ;
                local x = D and v(D, (f * 45) % 32 + 1) or 0
                local q = jx + f * 11 + x * 41
                p = (p * 25 + q) % 4093
                ;
                U[f] = p + 1
            end
            ;
            return U
        end
        ;
        local x = ((function(q, D, t, U, p, f)
            local jx = 4294967296
            local jg = {
            }
            for jh = 0, 15 do
                jg[jh] = {
                }
                for je = 0, 15 do
                    local jZ, jS, jE, ja = 0, 1, jh, je
                    for jM = 1, 4 do
                        if jE % 2 ~= ja % 2 then
                            jZ = jZ + jS
                        end
                        jE = q(jE / 2)
                        ;
                        ja = q(ja / 2)
                        ;
                        jS = jS * 2
                    end
                    jg[jh][je] = jZ
                end
            end
            local jh = {
            }
            if not p then
                for je = 0, 255 do
                    local jZ = je * 256
                    for jS = 0, 255 do
                        jh[jZ + jS] = jg[je % 16][jS % 16] + jg[q(je / 16)][q(jS / 16)] * 16
                    end
                end
            end
            local function jg(je, jZ)
                if p then
                    return p(je, jZ)
                end
                return jh[je * 256 + jZ]
            end
            local function je(jZ, jS)
                if p then
                    return p(jZ, jS) % jx
                end
                if jZ >= jx then
                    jZ = jZ % jx
                end
                if jS >= jx then
                    jS = jS % jx
                end
                local jE = q(jZ / 256)
                ;
                local ja = q(jS / 256)
                local jM = jZ - jE * 256
                ;
                local jZ = jS - ja * 256
                if jE == 0 and ja == 0 then
                    return jh[jM * 256 + jZ]
                end
                if jE < 256 and ja < 256 then
                    return jh[jM * 256 + jZ] + jh[jE * 256 + ja] * 256
                end
                local jS = q(jE / 256)
                ;
                local ju = q(ja / 256)
                local jI = q(jS / 256)
                ;
                local jD = q(ju / 256)
                return jh[jM * 256 + jZ] + jh[(jE - jS * 256) * 256 + (ja - ju * 256)] * 256 + jh[(jS - jI * 256) * 256 + (ju - jD * 256)] * 65536 + jh[jI * 256 + jD] * 16777216
            end
            local jh
            local jZ, jS
            if p and f then
                jZ, jS = f(p, 4294967295, 1, 0, 0, 2)
            end
            if jZ and jS == 4294967292 then
                jh = function(f, jZ, jS, jE, ja)
                    return p(f, jZ, jS, jE, ja)
                end
            else
                jh = function(p, f, jZ, jS, jE)
                    return je(je(je(p, f), je(jZ, jS)), jE)
                end
            end
            local function p(f, jZ)
                local jS = 0
                for jE = 1, 8 do
                    if jZ % 2 == 1 then
                        jS = jg(jS, f)
                    end
                    local jE = q(f / 128)
                    f = (f * 2) % 256
                    if jE == 1 then
                        f = jg(f, 27)
                    end
                    jZ = q(jZ / 2)
                end
                return jS
            end
            local f = {
            }
            do
                local jZ, jS = {
                }, {
                }
                local jE = 1
                for ja = 0, 254 do
                    jZ[ja] = jE
                    ;
                    jS[jE] = ja
                    ;
                    jE = p(jE, 3)
                end
                for p = 0, 255 do
                    local jE
                    if p == 0 then
                        jE = 0
                    else
                        jE = jZ[(255 - jS[p]) % 255]
                    end
                    local jZ = jE
                    local jS = jZ
                    for jE = 1, 4 do
                        jZ = ((jZ * 2) % 256) + q(jZ / 128)
                        jS = jg(jS, jZ)
                    end
                    f[p] = jg(jS, 99)
                end
            end
            local function p(jZ, jS)
                return ((jZ % (2 ^ jS)) * (2 ^ (32 - jS)) + q(jZ / (2 ^ jS))) % jx
            end
            local jZ, jS, jE, ja = {
            }, {
            }, {
            }, {
            }
            for jM = 0, 255 do
                local ju = f[jM]
                local jI = ((ju * 2) % 256)
                if ju >= 128 then
                    jI = jg(jI, 27)
                end
                local jD = jg(jI, ju)
                local jt = jI * 16777216 + ju * 65536 + ju * 256 + jD
                jZ[jM] = jt
                jS[jM] = p(jt, 8)
                jE[jM] = p(jt, 16)
                ja[jM] = p(jt, 24)
            end
            local function p(jM)
                return f[q(jM / 16777216)] * 16777216 + f[q(jM / 65536) % 256] * 65536 + f[q(jM / 256) % 256] * 256 + f[jM % 256]
            end
            local function jM(ju)
                return (ju % 16777216) * 256 + q(ju / 16777216)
            end
            local ju = {
                1,
                2,
                4,
                8,
                16,
                32,
                64,
                128,
                27,
                54,
            }
            local function jI(jD)
                local jt = {
                }
                local jU = q(#jD / 4)
                for jv = 0, jU - 1 do
                    local jo = jv * 4 + 1
                    jt[jv] = D(jD, jo) * 16777216 + D(jD, jo + 1) * 65536 + D(jD, jo + 2) * 256 + D(jD, jo + 3)
                end
                local jD = 4 * (jU + 7)
                for jv = jU, jD - 1 do
                    local jD = jt[jv - 1]
                    if jv % jU == 0 then
                        jD = je(p(jM(jD)), ju[q(jv / jU)] * 16777216)
                    elseif jU > 6 and jv % jU == 4 then
                        jD = p(jD)
                    end
                    jt[jv] = je(jt[jv - jU], jD)
                end
                return jt
            end
            local p, jM, ju, jD = {
            }, {
            }, {
            }, {
            }
            for jt = 0, 255 do
                p[jt] = f[jt] * 16777216
                ;
                jM[jt] = f[jt] * 65536
                ;
                ju[jt] = f[jt] * 256
                ;
                jD[jt] = f[jt]
            end
            local function f(jt, jU, jv, jo, jw)
                local jd = 0
                local jp = (#jt + 1) / 4 - 1
                jU = je(jU, jt[0])
                ;
                jv = je(jv, jt[1])
                ;
                jo = je(jo, jt[2])
                ;
                jw = je(jw, jt[3])
                jd = 4
                for jz = 1, jp - 1 do
                    local jp = jh(jZ[q(jU / 16777216)], jS[q(jv / 65536) % 256], jE[q(jo / 256) % 256], ja[jw % 256], jt[jd])
                    local jz = jh(jZ[q(jv / 16777216)], jS[q(jo / 65536) % 256], jE[q(jw / 256) % 256], ja[jU % 256], jt[jd + 1])
                    local jf = jh(jZ[q(jo / 16777216)], jS[q(jw / 65536) % 256], jE[q(jU / 256) % 256], ja[jv % 256], jt[jd + 2])
                    local jG = jh(jZ[q(jw / 16777216)], jS[q(jU / 65536) % 256], jE[q(jv / 256) % 256], ja[jo % 256], jt[jd + 3])
                    jU, jv, jo, jw = jp, jz, jf, jG
                    jd = jd + 4
                end
                return je(p[q(jU / 16777216)] + jM[q(jv / 65536) % 256] + ju[q(jo / 256) % 256] + jD[jw % 256], jt[jd]), je(p[q(jv / 16777216)] + jM[q(jo / 65536) % 256] + ju[q(jw / 256) % 256] + jD[jU % 256], jt[jd + 1]), je(p[q(jo / 16777216)] + jM[q(jw / 65536) % 256] + ju[q(jU / 256) % 256] + jD[jv % 256], jt[jd + 2]), je(p[q(jw / 16777216)] + jM[q(jU / 65536) % 256] + ju[q(jv / 256) % 256] + jD[jo % 256], jt[jd + 3])
            end
            local function p(jh, jZ)
                local jS, jE, ja, jM = D(jh, jZ, jZ + 3)
                return (jS or 0) * 16777216 + (jE or 0) * 65536 + (ja or 0) * 256 + (jM or 0)
            end
            local function jh(jZ, jS, jE, ja)
                local jM, ju, jD, jt = jZ, jS, jE, ja
                ja = q(jt / 2) + (jD % 2) * 2147483648
                jE = q(jD / 2) + (ju % 2) * 2147483648
                jS = q(ju / 2) + (jM % 2) * 2147483648
                jZ = q(jM / 2)
                if jt % 2 == 1 then
                    jZ = je(jZ, 3774873600)
                end
                return jZ, jS, jE, ja
            end
            local function jZ(jS, jE, ja, jM)
                local ju, jD, jt, jU = {
                }, {
                }, {
                }, {
                }
                local jv, jo, jw, jd = jS, jE, ja, jM
                for jS = 0, 127 do
                    ju[jS] = jv
                    ;
                    jD[jS] = jo
                    ;
                    jt[jS] = jw
                    ;
                    jU[jS] = jd
                    jv, jo, jw, jd = jh(jv, jo, jw, jd)
                end
                local jh, jS, jE, ja = {
                }, {
                }, {
                }, {
                }
                for jM = 0, 31 do
                    jh[jM] = {
                    }
                    ;
                    jS[jM] = {
                    }
                    ;
                    jE[jM] = {
                    }
                    ;
                    ja[jM] = {
                    }
                    for jv = 0, 15 do
                        local jo, jw, jd, jp = 0, 0, 0, 0
                        if jv % 2 == 1 then
                            local jz = 4 * jM + 3
                            ;
                            jo = ju[jz]
                            ;
                            jw = jD[jz]
                            ;
                            jd = jt[jz]
                            ;
                            jp = jU[jz]
                        end
                        if q(jv / 2) % 2 == 1 then
                            local jz = 4 * jM + 2
                            ;
                            jo = je(jo, ju[jz])
                            ;
                            jw = je(jw, jD[jz])
                            ;
                            jd = je(jd, jt[jz])
                            ;
                            jp = je(jp, jU[jz])
                        end
                        if q(jv / 4) % 2 == 1 then
                            local jz = 4 * jM + 1
                            ;
                            jo = je(jo, ju[jz])
                            ;
                            jw = je(jw, jD[jz])
                            ;
                            jd = je(jd, jt[jz])
                            ;
                            jp = je(jp, jU[jz])
                        end
                        if q(jv / 8) % 2 == 1 then
                            local jz = 4 * jM
                            ;
                            jo = je(jo, ju[jz])
                            ;
                            jw = je(jw, jD[jz])
                            ;
                            jd = je(jd, jt[jz])
                            ;
                            jp = je(jp, jU[jz])
                        end
                        jh[jM][jv] = jo
                        ;
                        jS[jM][jv] = jw
                        ;
                        jE[jM][jv] = jd
                        ;
                        ja[jM][jv] = jp
                    end
                end
                local jM, ju, jD, jt = {
                }, {
                }, {
                }, {
                }
                for jU = 0, 15 do
                    local jv, jo, jw, jd = jh[2 * jU], jS[2 * jU], jE[2 * jU], ja[2 * jU]
                    local jp, jz, jf, jG = jh[2 * jU + 1], jS[2 * jU + 1], jE[2 * jU + 1], ja[2 * jU + 1]
                    local jh, jS, jE, ja = {
                    }, {
                    }, {
                    }, {
                    }
                    for jH = 0, 255 do
                        local jW, j_ = jH % 16, q(jH / 16)
                        jh[jH] = je(jv[j_], jp[jW])
                        ;
                        jS[jH] = je(jo[j_], jz[jW])
                        ;
                        jE[jH] = je(jw[j_], jf[jW])
                        ;
                        ja[jH] = je(jd[j_], jG[jW])
                    end
                    jM[jU] = jh
                    ;
                    ju[jU] = jS
                    ;
                    jD[jU] = jE
                    ;
                    jt[jU] = ja
                end
                return jM, ju, jD, jt
            end
            local jh, jS, jE, ja, jM, ju
            local function jD(jt)
                if jh == jt then
                    return jS, jE, ja, jM, ju
                end
                local jU = jI(jt)
                local jI, jv, jo, jw = f(jU, 0, 0, 0, 0)
                local jd, jp, jz, jf = jZ(jI, jv, jo, jw)
                jh, jS, jE, ja, jM, ju = jt, jU, jd, jp, jz, jf
                return jU, jd, jp, jz, jf
            end
            local function jh(jZ, jS, jE, ja, jM, ju, jI, jt)
                local jU, jv, jo, jw = 0, 0, 0, 0
                local jd
                jd = q(jM / 16777216) % 256
                ;
                jU = je(jU, jZ[0][jd])
                ;
                jv = je(jv, jS[0][jd])
                ;
                jo = je(jo, jE[0][jd])
                ;
                jw = je(jw, ja[0][jd])
                jd = q(jM / 65536) % 256
                ;
                jU = je(jU, jZ[1][jd])
                ;
                jv = je(jv, jS[1][jd])
                ;
                jo = je(jo, jE[1][jd])
                ;
                jw = je(jw, ja[1][jd])
                jd = q(jM / 256) % 256
                ;
                jU = je(jU, jZ[2][jd])
                ;
                jv = je(jv, jS[2][jd])
                ;
                jo = je(jo, jE[2][jd])
                ;
                jw = je(jw, ja[2][jd])
                jd = jM % 256
                ;
                jU = je(jU, jZ[3][jd])
                ;
                jv = je(jv, jS[3][jd])
                ;
                jo = je(jo, jE[3][jd])
                ;
                jw = je(jw, ja[3][jd])
                jd = q(ju / 16777216) % 256
                ;
                jU = je(jU, jZ[4][jd])
                ;
                jv = je(jv, jS[4][jd])
                ;
                jo = je(jo, jE[4][jd])
                ;
                jw = je(jw, ja[4][jd])
                jd = q(ju / 65536) % 256
                ;
                jU = je(jU, jZ[5][jd])
                ;
                jv = je(jv, jS[5][jd])
                ;
                jo = je(jo, jE[5][jd])
                ;
                jw = je(jw, ja[5][jd])
                jd = q(ju / 256) % 256
                ;
                jU = je(jU, jZ[6][jd])
                ;
                jv = je(jv, jS[6][jd])
                ;
                jo = je(jo, jE[6][jd])
                ;
                jw = je(jw, ja[6][jd])
                jd = ju % 256
                ;
                jU = je(jU, jZ[7][jd])
                ;
                jv = je(jv, jS[7][jd])
                ;
                jo = je(jo, jE[7][jd])
                ;
                jw = je(jw, ja[7][jd])
                jd = q(jI / 16777216) % 256
                ;
                jU = je(jU, jZ[8][jd])
                ;
                jv = je(jv, jS[8][jd])
                ;
                jo = je(jo, jE[8][jd])
                ;
                jw = je(jw, ja[8][jd])
                jd = q(jI / 65536) % 256
                ;
                jU = je(jU, jZ[9][jd])
                ;
                jv = je(jv, jS[9][jd])
                ;
                jo = je(jo, jE[9][jd])
                ;
                jw = je(jw, ja[9][jd])
                jd = q(jI / 256) % 256
                ;
                jU = je(jU, jZ[10][jd])
                ;
                jv = je(jv, jS[10][jd])
                ;
                jo = je(jo, jE[10][jd])
                ;
                jw = je(jw, ja[10][jd])
                jd = jI % 256
                ;
                jU = je(jU, jZ[11][jd])
                ;
                jv = je(jv, jS[11][jd])
                ;
                jo = je(jo, jE[11][jd])
                ;
                jw = je(jw, ja[11][jd])
                jd = q(jt / 16777216) % 256
                ;
                jU = je(jU, jZ[12][jd])
                ;
                jv = je(jv, jS[12][jd])
                ;
                jo = je(jo, jE[12][jd])
                ;
                jw = je(jw, ja[12][jd])
                jd = q(jt / 65536) % 256
                ;
                jU = je(jU, jZ[13][jd])
                ;
                jv = je(jv, jS[13][jd])
                ;
                jo = je(jo, jE[13][jd])
                ;
                jw = je(jw, ja[13][jd])
                jd = q(jt / 256) % 256
                ;
                jU = je(jU, jZ[14][jd])
                ;
                jv = je(jv, jS[14][jd])
                ;
                jo = je(jo, jE[14][jd])
                ;
                jw = je(jw, ja[14][jd])
                jd = jt % 256
                ;
                jU = je(jU, jZ[15][jd])
                ;
                jv = je(jv, jS[15][jd])
                ;
                jo = je(jo, jE[15][jd])
                ;
                jw = je(jw, ja[15][jd])
                return jU, jv, jo, jw
            end
            local function jZ(jS, jE, ja)
                local jM, ju, jI, jt = p(jE, 1), p(jE, 5), p(jE, 9), 1
                local jE = {
                }
                local jU = 0
                local jv = 1
                local jo = #ja
                while jv + 15 <= jo do
                    jt = (jt + 1) % jx
                    local jw, jd, jp, jz = f(jS, jM, ju, jI, jt)
                    local jf, jG, jH, jW, j_, jK, Aj, AA, AY, AT, AB, AC, AF, Ax, Ab, Am = D(ja, jv, jv + 15)
                    local AV = je(jf * 16777216 + jG * 65536 + jH * 256 + jW, jw)
                    local jw = je(j_ * 16777216 + jK * 65536 + Aj * 256 + AA, jd)
                    local jd = je(AY * 16777216 + AT * 65536 + AB * 256 + AC, jp)
                    local jp = je(AF * 16777216 + Ax * 65536 + Ab * 256 + Am, jz)
                    jU = jU + 1
                    jE[jU] = t(q(AV / 16777216) % 256, q(AV / 65536) % 256, q(AV / 256) % 256, AV % 256, q(jw / 16777216) % 256, q(jw / 65536) % 256, q(jw / 256) % 256, jw % 256, q(jd / 16777216) % 256, q(jd / 65536) % 256, q(jd / 256) % 256, jd % 256, q(jp / 16777216) % 256, q(jp / 65536) % 256, q(jp / 256) % 256, jp % 256)
                    jv = jv + 16
                end
                if jv <= jo then
                    jt = (jt + 1) % jx
                    local jw, jd, jp, jz = f(jS, jM, ju, jI, jt)
                    local jS = {
                        q(jw / 16777216) % 256,
                        q(jw / 65536) % 256,
                        q(jw / 256) % 256,
                        jw % 256,
                        q(jd / 16777216) % 256,
                        q(jd / 65536) % 256,
                        q(jd / 256) % 256,
                        jd % 256,
                        q(jp / 16777216) % 256,
                        q(jp / 65536) % 256,
                        q(jp / 256) % 256,
                        jp % 256,
                        q(jz / 16777216) % 256,
                        q(jz / 65536) % 256,
                        q(jz / 256) % 256,
                        jz % 256,
                    }
                    local jM = {
                    }
                    for ju = 1, 16 do
                        local jI = jv + ju - 1
                        if jI <= jo then
                            jM[ju] = t(jg(D(ja, jI), jS[ju]))
                        end
                    end
                    jU = jU + 1
                    ;
                    jE[jU] = U(jM)
                end
                return U(jE)
            end
            local function U(jg, jS, jE, ja, jM, ju, jI, jt)
                local jU, jv, jo, jw = 0, 0, 0, 0
                local jd = 1
                local jp = #jt
                while jd + 15 <= jp do
                    local jz, jf, jG, jH, jW, j_, jK, Aj, AA, AY, AT, AB, AC, AF, Ax, Ab = D(jt, jd, jd + 15)
                    jU, jv, jo, jw = jh(jS, jE, ja, jM, je(jU, jz * 16777216 + jf * 65536 + jG * 256 + jH), je(jv, jW * 16777216 + j_ * 65536 + jK * 256 + Aj), je(jo, AA * 16777216 + AY * 65536 + AT * 256 + AB), je(jw, AC * 16777216 + AF * 65536 + Ax * 256 + Ab))
                    jd = jd + 16
                end
                if jd <= jp then
                    jU, jv, jo, jw = jh(jS, jE, ja, jM, je(jU, p(jt, jd)), je(jv, p(jt, jd + 4)), je(jo, p(jt, jd + 8)), je(jw, p(jt, jd + 12)))
                end
                jd = 1
                jp = #jI
                while jd + 15 <= jp do
                    local jz, jf, jG, jH, jW, j_, jK, Aj, AA, AY, AT, AB, AC, AF, Ax, Ab = D(jI, jd, jd + 15)
                    jU, jv, jo, jw = jh(jS, jE, ja, jM, je(jU, jz * 16777216 + jf * 65536 + jG * 256 + jH), je(jv, jW * 16777216 + j_ * 65536 + jK * 256 + Aj), je(jo, AA * 16777216 + AY * 65536 + AT * 256 + AB), je(jw, AC * 16777216 + AF * 65536 + Ax * 256 + Ab))
                    jd = jd + 16
                end
                if jd <= jp then
                    jU, jv, jo, jw = jh(jS, jE, ja, jM, je(jU, p(jI, jd)), je(jv, p(jI, jd + 4)), je(jo, p(jI, jd + 8)), je(jw, p(jI, jd + 12)))
                end
                local jd = #jt * 8
                ;
                local jt = #jI * 8
                jU, jv, jo, jw = jh(jS, jE, ja, jM, je(jU, q(jd / jx)), je(jv, jd % jx), je(jo, q(jt / jx)), je(jw, jt % jx))
                local jx, jh, jS, jE = f(jg, p(ju, 1), p(ju, 5), p(ju, 9), 1)
                return je(jU, jx), je(jv, jh), je(jo, jS), je(jw, jE)
            end
            local function p(f, jx, jg, jh)
                return t(q(f / 16777216) % 256, q(f / 65536) % 256, q(f / 256) % 256, f % 256, q(jx / 16777216) % 256, q(jx / 65536) % 256, q(jx / 256) % 256, jx % 256, q(jg / 16777216) % 256, q(jg / 65536) % 256, q(jg / 256) % 256, jg % 256, q(jh / 16777216) % 256, q(jh / 65536) % 256, q(jh / 256) % 256, jh % 256)
            end
            local function q(t, f, jx, jg)
                if (#t ~= 16 and #t ~= 32) or #f ~= 12 then
                    return nil
                end
                local jh, je, jS, jE, ja = jD(t)
                local t = jZ(jh, f, jx)
                local jx, jM, ju, jI = U(jh, je, jS, jE, ja, f, t, jg)
                return t, p(jx, jM, ju, jI)
            end
            local function t(f, jx, jg, jh, je)
                if (#f ~= 16 and #f ~= 32) or #jx ~= 12 or #jh ~= 16 then
                    return nil
                end
                local jS, jE, ja, jM, ju = jD(f)
                local f, jI, jD, jt = U(jS, jE, ja, jM, ju, jx, jg, je)
                local U = p(f, jI, jD, jt)
                local p = 0
                for f = 1, 16 do
                    if D(U, f) ~= D(jh, f) then
                        p = 1
                    end
                end
                if p ~= 0 then
                    return nil
                end
                return jZ(jS, jx, jg)
            end
            return {
                q,
                t,
            }
        end)(O, v, k, w, z, jr))[2]
        ;
        local q = l(__catlog_literals[22], 871577687)
        ;
        local D = {
        }
        ;
        for t = 1, #q do
            D[v(q, t)] = t - 1
        end
        ;
        local function q(t, U)
            if jb(U) ~= Z or U < 0 or U ~= O(U) then
                K()
            end
            local p, z = jF[19], jF[9]
            if not (z and jF[7] and jF[11]) then
                p = nil
            elseif U > jF[20] then
                p = jF[1] and jF[1](U) or nil
            end
            local f, jx, jg, jh = 0, -1, 0, 0
            local je, jZ, jS, jE = {
            }, 0, {
            }, 0
            local function ja()
                if jZ == 0 then
                    return 
                end
                jE = jE + 1
                jS[jE] = k(d(je, 1, jZ))
                jZ = 0
                while jE > 1 and #jS[jE - 1] <= 2 * #jS[jE] do
                    jS[jE - 1] = jS[jE - 1] .. jS[jE]
                    jS[jE] = nil
                    jE = jE - 1
                end
            end
            local function jM(ju)
                if jb(ju) ~= J then
                    K()
                end
                for jI = 1, #ju do
                    local jD = D[v(ju, jI)]
                    if jD == nil then
                        K()
                    end
                    if jx < 0 then
                        jx = jD
                    else
                        local D = jx + jD * 91
                        jh = jh + D * jV[jg]
                        jg = jg + ((D % 8192) > 88 and 13 or 14)
                        while jg >= 8 do
                            if f >= U then
                                K()
                            end
                            local D = jh % 256
                            if p then
                                z(p, f, D)
                            else
                                jZ = jZ + 1
                                ;
                                je[jZ] = D
                                if jZ == 240 then
                                    ja()
                                end
                            end
                            f = f + 1
                            jh = (jh - D) / 256
                            jg = jg - 8
                        end
                        jx = -1
                    end
                end
            end
            if jb(t) == Q then
                t(jM)
            else
                jM(t)
            end
            if jx >= 0 then
                local D = jh + jx * jV[jg]
                if D >= 256 or f >= U then
                    K()
                end
                if p then
                    z(p, f, D)
                else
                    jZ = jZ + 1
                    ;
                    je[jZ] = D
                end
                f = f + 1
            end
            if f ~= U then
                K()
            end
            if p then
                local D = jF[7](p, 0, U)
                jF[11](p, 0, 0, U)
                return D
            end
            ja()
            return w(jS, __catlog_literals[23], 1, jE)
        end
        local D, t, U, w, p, z, f, jx, jg, jh
        local je = function(jZ)
            jZ(__catlog_literals[24])
            ;
            jZ(__catlog_literals[25])
            ;
            jZ(__catlog_literals[26])
            ;
            jZ(__catlog_literals[27])
            ;
            jZ(__catlog_literals[28])
            ;
            jZ(__catlog_literals[29])
            ;
            jZ(__catlog_literals[30])
            ;
            jZ(__catlog_literals[31])
            ;
            jZ(__catlog_literals[32])
            ;
            jZ(__catlog_literals[33])
            ;
            jZ(__catlog_literals[34])
            ;
            jZ(__catlog_literals[35])
            ;
            jZ(__catlog_literals[36])
            ;
            jZ(__catlog_literals[37])
            ;
            jZ(__catlog_literals[38])
            ;
            jZ(__catlog_literals[39])
            ;
        end
        do
            if g ~= 94431100 then
                c()
            end
            y = 53975
            local jZ = l(__catlog_literals[40], 430564044)
            if jb(jZ) ~= J or #jZ ~= 32 then
                c()
            end
            jO = l(__catlog_literals[41], 1865825993)
            local jS = q(je, 52357)
            je = nil
            local q, je, jE = js(jS, 17, 28), js(jS, 29), js(jS, 1, 16)
            local jS = l(__catlog_literals[42], 1767685507)
            local ja = x(jZ, q, je, jE, jS)
            if ja == nil then
                c()
            end
            if #ja <= 32 then
                jj()
            end
            D = js(ja, 1, 32)
            t = jB(js(ja, 33))
            jk = F(t, 16, D)
            local F
            U, w, p, z, jx, jg, F, jh = C(t, D, 73)
            t = nil
            ;
            l = nil
            ;
            s = nil
            ;
            e = nil
            D = nil
        end
        ;
        for C = 1, #w do
            jR(w[C])
        end
        ;
        jR(w)
        ;
        r(function()
            D = nil
            ;
            jg = nil
            ;
            jh = nil
            ;
            jF[21] = nil
            ;
            jF[60] = nil
            ;
            jF[49] = nil
            ;
            jF[73] = nil
        end)
        ;
        local C = #w
        ;
        local function F(h, l, s, e, a, X, q, D, t, _)
            local jB, je = 1, #h
            local function jZ()
                if jB > je then
                    return _()
                end
                local jS = e(h, jB)
                jB = jB + 1
                return jS
            end
            local function jS()
                if jB + 1 > je then
                    return _()
                end
                local jE, ja = e(h, jB, jB + 1)
                jB = jB + 2
                return jE + ja * 256
            end
            local function jE()
                if jB + 3 > je then
                    return _()
                end
                local ja, jM, ju, jI = e(h, jB, jB + 3)
                jB = jB + 4
                return ja + jM * 256 + ju * 65536 + jI * 16777216
            end
            if jZ() ~= 5 then
                return _()
            end
            if jB + 31 > je then
                return _()
            end
            jB = jB + 32
            local ja, jM, ju, jI = jZ(), jZ(), jE(), jZ()
            if jM > 1 or ju == 0 then
                return _()
            end
            local jD = 3
            for jt = 1, 4 do
                local jU = X(jI / 4 ^ (jt - 1)) % 4
                if jU == 3 then
                    return _()
                end
                jD = jD + 2 ^ jU
            end
            local jt, jU, jv = jS(), jE(), jS()
            if jt == 0 or jU == 0 or jv < ja then
                return _()
            end
            local jo = jZ()
            if jo < 1 or jo > l or jo > jU or jo > je - jB + 1 then
                return _()
            end
            local jw = a(h, jB, jB + jo - 1)
            jB = jB + jo
            local jd = {
            }
            for jp = 1, jo do
                local jo = e(jw, jp)
                if jo < 1 or jo > l or jd[jo] then
                    return _()
                end
                jd[jo] = true
            end
            local l = jE()
            if l == 0 or l > jU or l > X((je - jB + 1) / 10) then
                return _()
            end
            local jo, jd = {
            }, 1
            for jp = 1, l do
                local l, jp, jz, jf = jZ(), jZ(), jE(), jE()
                local jZ = jd + l - 1
                if l == 0 or l > 32 or jZ > jU or jp > 3 or jf >= 2147483647 then
                    return _()
                end
                if jp <= 1 and jZ == jU then
                    return _()
                end
                if jp == 1 or jp == 2 then
                    if jz == 0 or jz > jU then
                        return _()
                    end
                elseif jz ~= 0 then
                    return _()
                end
                jo[jd] = t({
                    jZ,
                    jp,
                    jz,
                    jf,
                })
                jd = jZ + 1
            end
            if jd ~= jU + 1 then
                return _()
            end
            jd = 1
            while jd <= jU do
                local l = jo[jd]
                local jZ = l[3]
                if jZ ~= 0 and jo[jZ] == nil then
                    return _()
                end
                jd = l[1] + 1
            end
            local l = jS()
            if l ~= X((jU + jt - 1) / jt) or l > X((je - jB + 1) / (jD + 20)) then
                return _()
            end
            local X = a(h, 1, jB - 1)
            local jZ = {
            }
            for jS = 1, l do
                local l = jU - (jS - 1) * jt
                local jE = jt < l and jt or l
                local l = jE * jD + 20
                if l > je - jB + 1 then
                    return _()
                end
                jZ[jS] = t({
                    a(h, jB, jB + l - 1),
                    jE,
                })
                jB = jB + l
            end
            if jB ~= je + 1 then
                return _()
            end
            local h = s(ju)
            if q(h) ~= D or #h < 3 then
                return _()
            end
            local l, s, a = e(h, 1, 3)
            if #h ~= 3 + l * 3 then
                return _()
            end
            local q = s + a * 256
            local s = {
            }
            for a = 1, l do
                local l, D, jB = e(h, 4 + (a - 1) * 3, 6 + (a - 1) * 3)
                local h = (l - q - a * 37 - 11) % 256
                local l = (D - q - a * 37 - 22) % 256 + (jB - q - a * 37 - 33) % 256 * 256
                if h > 1 or (h == 1 and l == 0) then
                    return _()
                end
                s[a] = t({
                    h,
                    l,
                })
            end
            return t({
                ja,
                jM,
                t(s),
                jt,
                jU,
                t(jZ),
                ju,
                jI,
                jv,
                t(jo),
                X,
                jw,
            })
        end
        local h = {
        }
        r(function()
            h = {
            }
            ;
            w = nil
        end)
        local function l(s)
            jA()
            local e = h[s]
            if e then
                return d(e, 1, 12)
            end
            local a = w[s]
            if jb(a) ~= R then
                jj()
            end
            local X = a[1]
            if jb(X) ~= J or #X ~= a[2] then
                jj()
            end
            e = F(X, 73, function(F)
                if F > p then
                    return jj()
                end
                return jx(F, s)
            end, v, js, O, jb, J, jR, jj)
            h[s] = e
            return d(e, 1, 12)
        end
        for F = 1, C do
            l(F)
        end
        w = nil
        local function F(h, s)
            return v(h, s)
        end
        local function F(h, s)
            return v(h, s) + v(h, s + 1) * 256
        end
        local function F(h, s)
            return v(h, s) + v(h, s + 1) * 256 + v(h, s + 2) * 65536 + v(h, s + 3) * 16777216
        end
        jn[106] = function(h, s, e, a, X, q)
            local D = ((s * 131 + e * 17 + a * 537) % 65535) + 1
            ;
            local s = (jn[90](jn[3](h, D), 2654435761) + X + a * 24425) % m
            ;
            return jn[60](q, s, 2 + a)
        end
        ;
        jn[154] = function(h, s, e, a, X, q, D, t, w, _)
            local jB, jx, je, jZ = jn[90], jl, O, P
            ;
            local P = w or jn[3](h, ((s * 131 + e * 17) % 65535) + 1)
            ;
            local h = (jB(P, 2246822519) + a * 44051 + jB(X, 2654435761) + jB(q, 3266489917) + jB(D, 668265263) + jB(t, 374761393) + jB(879727, _ or 0) + s * 117 + e) % m
            ;
            local s = h
            ;
            s = jx(s, je(s / 65536))
            ;
            s = jB(s, 1759455) % m
            ;
            s = (s + 1799153012) % m
            ;
            s = jx(s, je(s / 2048))
            ;
            s = jZ(s, 17)
            ;
            s = jx(s, je(s / 65536))
            ;
            s = jB(s, 88103) % m
            ;
            s = (s + 4233519348) % m
            ;
            s = jx(s, je(s / 2048))
            ;
            s = jZ(s, 20)
            ;
            s = jx(s, je(s / 65536))
            ;
            s = jB(s, 968299) % m
            ;
            s = (s + 174181846) % m
            ;
            s = jx(s, je(s / 2048))
            ;
            s = jZ(s, 20)
            ;
            s = jx(s, je(s / 65536))
            ;
            s = jB(s, 2684171) % m
            ;
            s = (s + 3170048869) % m
            ;
            s = jx(s, je(s / 2048))
            ;
            s = jZ(s, 6)
            ;
            return (s + h) % 65536
        end
        ;
        jn[160] = function(h, s, e)
            local P, a, X, q = {
            }, {
            }, {
            }, {
            }
            local D = (h % 2147483646) + 1
            local function h(t, w)
                while w ~= 0 do
                    t, w = w, t % w
                end
                return t == 1
            end
            for t = 1, e do
                P[t] = (t - 1) * s
                if h(t, e) then
                    q[#q + 1] = t
                end
            end
            for t = e, 2, -1 do
                D = (D * 16807) % 2147483647
                local w = D % t + 1
                P[t], P[w] = P[w], P[t]
            end
            for t = 1, e do
                D = (D * 16807) % 2147483647
                local e = D % s + 1
                while not h(e, s) do
                    e = e % s + 1
                end
                a[t] = e
                D = (D * 16807) % 2147483647
                X[t] = D % s
            end
            return {
                P,
                a,
                X,
                D,
                q,
                {
                },
            }
        end
        ;
        jn[138] = function(h, s, e, P)
            local a = (P + e * 17 + h[4]) % 2147483647
            local e = a % s
            local P = h[5]
            return e, P[((a - e) / s) % #P + 1]
        end
        ;
        jn[186] = function(h)
            if jb(h) ~= Q then
                jj()
            end
            ;
            return h(848721)
        end
        ;
        jn[88] = function(h, s)
            if jb(h) ~= Q then
                jj()
            end
            ;
            h(544848, s)
        end
        ;
        jn[159] = function(h, s)
            local e = s or 0
            ;
            local s
            ;
            local P = (jb(h) == Z and (h ~= 0 or 1 / h > 0) and h >= 0 and h <= 4294967295 and h % 1 == 0)
            ;
            local a = ((jk[(e % #jk) + 1] or 1) * 80453 + (jk[5] or 1) * 261 + e * 60639) % 2147483647
            ;
            if P then
                s = (h + a) % 4294967296
                ;
                if o and o(h) == M then
                    s = N(s) or s
                end
            else
                s = h
            end
            ;
            return function(h, e)
                if h == 848721 then
                    if not P then
                        return s
                    end
                    ;
                    local X = (s - a) % 4294967296
                    ;
                    if X == 0 then
                        return 0
                    end
                    ;
                    if o and o(s) == M then
                        return N(X) or X
                    end
                    ;
                    return X
                elseif h == 544848 then
                    P = (jb(e) == Z and (e ~= 0 or 1 / e > 0) and e >= 0 and e <= 4294967295 and e % 1 == 0)
                    ;
                    if P then
                        s = (e + a) % 4294967296
                        ;
                        if o and o(e) == M then
                            s = N(s) or s
                        end
                    else
                        s = e
                    end
                    ;
                    return 0
                end
                ;
                jj()
            end
        end
        ;
        jn[189] = function(h, s, e, P, a, X)
            local M = #h
            ;
            return jn[151](h, jn[4]((jn[50](s, jn[60](a, (e * 65537 + P + X) % m, 9) % 2147483647, 0) + jn[90](M, 2246822519) % 2147483647 + (M % 251) * 40503) % 2147483647 + 1, M))
        end
        ;
        jn[161] = function(h, s, e, P, a, X)
            local M, q = jF[64](h[P], s, P, h), jF[64](h[a], s, a, h)
            X = jF[112][X]
            local P
            if X == 45382 then
                P = M + q
            elseif X == 11426 then
                P = M - q
            elseif X == 23210 then
                P = M * q
            else
                jj()
            end
            h[e] = jF[99](P, s, e, h)
        end
        ;
        jn[163] = function(h, s, e, P, a, X)
            local M = jF[64](h[P], s, P, h)
            X = jF[112][X]
            if X == 5580 then
                M = M + a
            elseif X == 26901 then
                M = a + M
            elseif X == 24862 then
                M = M - a
            elseif X == 39550 then
                M = a - M
            elseif X == 58750 then
                M = M * a
            elseif X == 24464 then
                M = a * M
            else
                jj()
            end
            h[e] = jF[99](M, s, e, h)
        end
        ;
        jn[183] = function(h, s, e, P, a)
            local X = jF[64](h[P], s, P, h)
            local P = jF[112][a]
            if P == 2732 then
                X = -X
            elseif P ~= 26093 then
                jj()
            end
            h[e] = jF[99](X, s, e, h)
        end
        ;
        jn[15] = function(h, s, e, P, a)
            local X = jF[64](h[e], s, e, h) == jF[64](h[P], s, P, h)
            if a ~= nil then
                if jb(a) ~= Z or a < 1 or a > 513 or a % 1 ~= 0 or s[a] == nil then
                    jj()
                end
                h[a], h[-a] = X, nil
            end
            return X
        end
        ;
        jn[45] = function(h, s, e, P, a, X)
            local M = jF[64](h[e], s, e, h) == P
            if X then
                M = not M
            end
            if a ~= nil then
                if jb(a) ~= Z or a < 1 or a > 513 or a % 1 ~= 0 or s[a] == nil then
                    jj()
                end
                h[a], h[-a] = M, nil
            end
            return M
        end
        ;
        jR(jn)
        ;
        local h = jc({
        }, {
            __mode = __catlog_literals[43],
        })
        local function s(e)
            local s = h[e]
            if s == nil then
                s = {
                }
                ;
                h[e] = s
            end
            return s
        end
        local h = d
        ;
        local function s(...)
            return H(__catlog_literals[44], ...), {
                ...,
            }
        end
        ;
        local function e(P, a, X, M, q)
            if jb(X) ~= Z or X < 0 or X % 1 ~= 0 then
                jj()
            end
            if M ~= nil and q ~= nil and X >= q then
                return M[X - q + 1]
            end
            local M = a[-2]
            if M ~= nil and X >= M then
                jj()
            end
            local M = a[X]
            if M == nil then
                if X < 513 then
                    jj()
                end
                return P[X + 1]
            end
            return jF[64](P[M], a[-1], M, P)
        end
        local function P(a, X, M, q)
            if jb(M) ~= Z or M < 0 or M % 1 ~= 0 then
                jj()
            end
            local D = X[-2]
            if D ~= nil and M >= D then
                jj()
            end
            local D = X[M]
            if D == nil then
                if M < 513 then
                    jj()
                end
                a.large = true
                a[M + 1] = q
            else
                a[D] = jF[99](q, X[-1], D, a)
            end
        end
        local function a(X, M, q, D, t, o, N)
            if t == 0 then
                return X()
            end
            if t > 4 and o ~= nil and N == D + 1 then
                return X(h(o, 1, t))
            end
            local w = e(M, q, D + 1, o, N)
            if t == 1 then
                return X(w)
            end
            local d = e(M, q, D + 2, o, N)
            if t == 2 then
                return X(w, d)
            end
            local _ = e(M, q, D + 3, o, N)
            if t == 3 then
                return X(w, d, _)
            end
            local jB = e(M, q, D + 4, o, N)
            if t == 4 then
                return X(w, d, _, jB)
            end
            local jx = {
                w,
                d,
                _,
                jB,
            }
            for w = 5, t do
                jx[w] = e(M, q, D + w, o, N)
            end
            return X(h(jx, 1, t))
        end
        local function X(M, q, D, t, o, N, w)
            jL()[2] = false
            local d = D[-2]
            if jb(t) ~= Z or t < 0 or t % 1 ~= 0 or (d ~= nil and t >= d) then
                jj()
            end
            local _ = (o == 0) and (w - t - 1) or (o - 1)
            if _ < 0 then
                jj()
            end
            local jB, jx
            if o == 0 then
                jB, jx = q[0], q.o
                q[0], q.o = nil, nil
                if jB == nil or jx == nil or jx < t + 1 then
                    jj()
                end
            else
                if d ~= nil and t + _ >= d then
                    jj()
                end
                q[0], q.o = nil, nil
            end
            if N > 1 and d ~= nil and t + N - 2 >= d then
                jj()
            end
            if N == 1 then
                a(M, q, D, t, _, jB, jx)
            elseif N == 2 then
                local o = a(M, q, D, t, _, jB, jx)
                P(q, D, t, o)
            elseif N == 3 then
                local o, d = a(M, q, D, t, _, jB, jx)
                P(q, D, t, o)
                P(q, D, t + 1, d)
            else
                local o, d = s(a(M, q, D, t, _, jB, jx))
                if N == 0 then
                    q[0], q.o = d, t
                    w = t + o
                else
                    for M = 1, N - 1 do
                        P(q, D, t + M - 1, d[M])
                    end
                end
            end
            return w
        end
        local function M(q, ...)
            local D = H(__catlog_literals[45], ...)
            q[2] = D
            if D > 2 then
                q[3] = {
                    ...,
                }
            else
                local D, t = ...
                q[3] = nil
                q[4], q[5] = D, t
            end
        end
        local function q(D, t, o, N, w, d, _)
            jL()[2] = false
            local jB = o[-2]
            if jb(N) ~= Z or N < 0 or N % 1 ~= 0 or (jB ~= nil and N >= jB) then
                jj()
            end
            local jx = (w == 0) and (d - N - 1) or (w - 1)
            if jx < 0 then
                jj()
            end
            local d, jc
            if w == 0 then
                d, jc = t[0], t.o
                t[0], t.o = nil, nil
                if d == nil or jc == nil or jc < N + 1 then
                    jj()
                end
            else
                if jB ~= nil and N + jx >= jB then
                    jj()
                end
                t[0], t.o = nil, nil
            end
            M(_, a(D, t, o, N, jx, d, jc))
            return nil
        end
        local function a(M, D, t, o, N, w)
            local d = D[-2]
            local _ = o == 0 and N - t or o - 1
            if _ < 0 or (_ > 0 and (jb(t) ~= Z or t < 0 or t % 1 ~= 0 or (d ~= nil and t >= d))) then
                jj()
            end
            local N, jB
            if o == 0 then
                N, jB = M[0], M.o
                M[0], M.o = nil, nil
                if N == nil or jB == nil or jB < t then
                    jj()
                end
            else
                if _ > 0 and d ~= nil and t + _ - 1 >= d then
                    jj()
                end
                M[0], M.o = nil, nil
            end
            w[2] = _
            if _ > 2 then
                local o = t == jB and N or nil
                if o == nil then
                    o = {
                    }
                    for d = 1, _ do
                        o[d] = e(M, D, t + d - 1, N, jB)
                    end
                elseif N == w[-5] then
                    w[-5] = nil
                end
                w[3] = o
            else
                w[3] = nil
                if _ >= 1 then
                    w[4] = e(M, D, t, N, jB)
                end
                if _ == 2 then
                    w[5] = e(M, D, t + 1, N, jB)
                end
            end
        end
        local function M(D, t, o, N, w, d)
            if o == nil then
                jj()
            end
            local _ = t[-2]
            if jb(N) ~= Z or N < 0 or N % 1 ~= 0 then
                jj()
            end
            if w == 0 then
                local jB = {
                    W = o.W,
                }
                for jx = 1, o.W do
                    jB[jx] = o[jx]
                end
                D[0], D.o = jB, N
                return N + o.W
            end
            if _ ~= nil and N + w - 2 >= _ then
                jj()
            end
            D[0], D.o = nil, nil
            for _ = 1, w - 1 do
                P(D, t, N + _ - 1, o[_])
            end
            return d
        end
        local function D(t, o, N, w, d, _)
            local jB = o[-2]
            local jx = e(t, o, N)
            if jb(jx) ~= R or jb(d) ~= Z or d < 0 or d % 1 ~= 0 then
                jj()
            end
            local jc = w == 0 and _ - N - 1 or w
            if jc < 0 then
                jj()
            end
            local _, je
            if w == 0 then
                _, je = t[0], t.o
                t[0], t.o = nil, nil
                if _ == nil or je == nil or je < N + 1 then
                    jj()
                end
            else
                if jB ~= nil and N + jc >= jB then
                    jj()
                end
                t[0], t.o = nil, nil
            end
            for w = 1, jc do
                jx[d + w] = e(t, o, N + w, _, je)
            end
        end
        local e
        ;
        local function t(o, N, w, d, _, jB)
            local N, jx = {
            }, {
            }
            for jc = 1, jB do
                local jB = z[jc]
                local je = jB and jB[1]
                if je == nil or jx[je] or jb(w[je]) ~= Q then
                    jj()
                end
                jx[je] = true
                N[jc] = jB
                if u ~= nil then
                    jr(u, w[je], I)
                end
            end
            jR(N)
            z = nil
            local function u(I, z)
                local jB = w[z]
                if N[I][1] ~= z or jB == nil then
                    jj()
                end
                return jB
            end
            local I = {
            }
            ;
            local w = {
                function()
                    jC(__catlog_literals[46], 1010898176, g)
                    ;
                    local z = (function()
                        return ((function()
                            local jB = (g or 0)
                            ;
                            local jx = b[jT[227]][jT[228]]
                            ;
                            if b[jT[229]](b[jT[230]]) == jT[231] and b[jT[229]](b[jT[230]][jT[232]]) == jT[233] then
                                local jr = {
                                    1,
                                    21,
                                    23,
                                    24,
                                    26,
                                    28,
                                    37,
                                    106,
                                    119,
                                    135,
                                    141,
                                    192,
                                    194,
                                    199,
                                    1003,
                                    1004,
                                    1010,
                                    1019,
                                    1022,
                                    1032,
                                }
                                ;
                                local jc = b[jT[230]][jT[232]](jr[((jB + 769) % 20) + 1])
                                ;
                                local jB = jc[jT[234]] .. jT[235] .. b[jT[236]](jc[jT[237]])
                                ;
                                local jr = 19
                                ;
                                for jc = 1, #jB do
                                    jr = (jr * 131 + jx(jB, jc)) % 65521
                                end
                                ;
                                return ((jr * 659 + 81 * 71) % 2147483647)
                            end
                            return 0
                        end)())
                    end)()
                    ;
                    for jB = 227, 237 do
                        jT[jB] = nil
                    end
                    ;
                    return z
                end,
                function()
                    jC(__catlog_literals[47], 2087138453, g)
                    ;
                    local z = (function()
                        return ((function()
                            local jB = (g or 0)
                            ;
                            if b[jT[238]](b[jT[239]]) == jT[240] or b[jT[238]](b[jT[239]]) == jT[241] then
                                local jx = ((b[jT[239]][jT[242]][jT[243]][jT[244]] * 31 + b[jT[239]][jT[245]][jT[246]][jT[244]] * 131 + b[jT[239]][jT[247]][jT[248]][jT[244]] * 977 + (jB % 65521)) % 65521)
                                ;
                                return ((jx * 4868 + 61 * 73) % 2147483647)
                            end
                            return 0
                        end)())
                    end)()
                    ;
                    for jB = 238, 248 do
                        jT[jB] = nil
                    end
                    ;
                    return z
                end,
                function()
                    jC(__catlog_literals[48], 931539638, g)
                    ;
                    local z = (function()
                        return ((function()
                            local jB = (g or 0)
                            ;
                            if b[jT[249]](b[jT[250]]) == jT[251] and b[jT[249]](b[jT[250]][jT[252]]) == jT[253] then
                                local jx = b[jT[250]][jT[252]](jT[254])
                                ;
                                local jr = (((jx[jT[255]] + 7) * 31 + (jx[jT[256]] and 131 or 0) + (jB % 65521)) % 65521)
                                ;
                                b[jT[257]](function()
                                    jY(jx, jT[258])()
                                end)
                                ;
                                return ((jr * 1515 + 46 * 83) % 2147483647)
                            end
                            return 0
                        end)())
                    end)()
                    ;
                    for jY = 249, 258 do
                        jT[jY] = nil
                    end
                    ;
                    return z
                end,
                function()
                    jC(__catlog_literals[49], 1896792927, g)
                    ;
                    local z = (function()
                        return ((function()
                            local jY = (g or 0)
                            ;
                            if b[jT[259]](b[jT[260]]) == jT[261] or b[jT[259]](b[jT[260]]) == jT[262] then
                                local g = ((b[jT[260]][jT[263]][jT[264]][jT[265]] * 37 + b[jT[260]][jT[266]][jT[267]][jT[265]] * 131 + b[jT[260]][jT[268]][jT[269]][jT[265]] * 257 + (jY % 65521)) % 65521)
                                ;
                                return ((g * 992 + 14 * 79) % 2147483647)
                            end
                            return 0
                        end)())
                    end)()
                    ;
                    for g = 259, 269 do
                        jT[g] = nil
                    end
                    ;
                    return z
                end,
            }
            ;
            local g = {
                2971,
                1503,
                1572,
                103,
            }
            local z = V({
                {
                },
                {
                },
                {
                },
                {
                },
            })
            local jY = {
                32,
                128,
                256,
                513,
            }
            local jT = jF[18] or function(jB)
                for jC in jy, jB do
                    jB[jC] = nil
                end
            end
            local jB = V({
                W = 0,
            })
            local function V(jC, jx, jr, jc, je, jZ, jS, jL, jE, ...)
                local ja = jC <= 32 and 1 or (jC <= 128 and 2 or (jC <= 256 and 3 or 4))
                local jC = z[ja]
                local jM = jC[#jC]
                local ju
                if jM ~= nil then
                    jC[#jC] = nil
                    ju = jM[-1]
                else
                    ju = jF[17] and jF[17](jY[ja]) or {
                    }
                    jM = {
                        0,
                        0,
                    }
                    jM[3], jM[4], jM[5] = nil, nil, nil
                    jM[-1], jM[-2] = ju, ja
                    jM[-4] = {
                    }
                end
                local jY
                if je > 4 and (jr > 4 or jc ~= 0) then
                    jY = {
                        ...,
                    }
                end
                if jr > 0 then
                    P(ju, jx, 0, jZ)
                end
                if jr > 1 then
                    P(ju, jx, 1, jS)
                end
                if jr > 2 then
                    P(ju, jx, 2, jL)
                end
                if jr > 3 then
                    P(ju, jx, 3, jE)
                end
                if jY ~= nil then
                    for jC = 5, jr do
                        P(ju, jx, jC - 1, jY[jC - 4])
                    end
                end
                local P = jc ~= 0 and jB or nil
                if jc ~= 0 and je > jr then
                    P = jM[-5]
                    if P == nil then
                        P = {
                        }
                        ;
                        jM[-5] = P
                    end
                    P.W = je - jr
                    local jB = jr + 1
                    if jB <= 1 then
                        P[1] = jZ
                    end
                    if jB <= 2 and je >= 2 then
                        P[2 - jr] = jS
                    end
                    if jB <= 3 and je >= 3 then
                        P[3 - jr] = jL
                    end
                    if jB <= 4 and je >= 4 then
                        P[4 - jr] = jE
                    end
                    if jY ~= nil then
                        local jC = jB > 5 and jB or 5
                        for jB = jC, je do
                            P[jB - jr] = jY[jB - 4]
                        end
                    end
                end
                return ju, jM, P
            end
            local function P(jY, jB)
                local jC = z[jB[-2]]
                local z = jB[-5]
                if #jC >= 16 or jY.large or (z ~= nil and z.W > 512) then
                    return 
                end
                jT(jY)
                jT(jB[-4])
                if z ~= nil then
                    jT(z)
                    ;
                    z.W = 0
                end
                jB[1], jB[2], jB[3], jB[4], jB[5] = 0, 0, nil, nil, nil
                jC[#jC + 1] = jB
            end
            local z
            ;
            local jY = {
            }
            local function jT(jB)
                local jC = jY[jB]
                if jC then
                    return jC
                end
                local jx, jr, jc, je, jZ, jS, jL, jE, ja, jM, ju, jI = l(jB)
                local jL = jq[28](_, jO .. jN(jB) .. ju)
                local jq = jF[91](jB, _, ja)
                jR(jq[-1])
                local ju = jR({
                    [13] = jQ,
                    [10] = je,
                    [11] = jS,
                    [2] = jZ,
                    [8] = jR(jF[76](jE)),
                    [5] = jx,
                    [4] = jr,
                    [12] = #jc,
                    [7] = jR(jq),
                    [1] = jM,
                    [6] = ja,
                    [3] = jL,
                    [9] = jI,
                })
                jC = jR({
                    ju,
                    {
                    },
                    {
                    },
                })
                jY[jB] = jC
                return jC
            end
            local function jB(jC, jx, jr, jc, je, jZ, jS)
                if jr[1] ~= jc or jC[13] ~= jQ then
                    jj()
                end
                ;
                local jr = jC[10]
                ;
                local jL = jC[11]
                ;
                if jZ < 1 or jZ > jC[2] then
                    jj()
                end
                ;
                local jE = O((jZ - 1) / jr) + 1
                ;
                local ja = jZ - (jE - 1) * jr
                ;
                local jr = jL[jE]
                ;
                if not jr or ja < 1 or ja > jr[2] then
                    jj()
                end
                ;
                local jL = jr[2]
                ;
                local jM = jC[8]
                ;
                local jq = jM[1]
                local ju = (jE - 1) % 8 + 1
                local jI = jx[ju]
                if jI == nil or jI[1] ~= jE then
                    local jD = jr[1]
                    local jr = k(0, 0, 0, 0, 0, 0, 0, 0, jE % 256, O(jE / 256) % 256, 0, 0)
                    local k = jn[131](jc, jE, jL)
                    local jt = x(je, jr, js(jD, 1, #jD - 16), js(jD, #jD - 15), k)
                    if jt == nil then
                        c()
                    end
                    if #jt ~= 4 + jL * jq then
                        jj()
                    end
                    jI = jR({
                        jE,
                        jn[160](F(jt, 1), jL, jq),
                        js(jt, 5),
                    })
                    jx[ju] = jI
                end
                local x, k = jI[2], jI[3]
                local jx = jn[90](jc, 2246822519)
                local jr, js = jn[138](x, jq, jZ, jS)
                local je, jE, ju, jI = x[1], x[2], x[3], x[6]
                local x = ja - 1
                for ja = 1, jq do
                    local jD = jr + 1
                    local jt = je[jD] + (x * jE[jD] + ju[jD]) % jL + 1
                    jI[ja] = v(k, jt)
                    jr = (jr + js) % jq
                end
                local x = jx + jn[90](jZ, 3266489917)
                local k = jn[3](_, ((jc * 131 + jZ * 17) % 65535) + 1)
                local jx = (jn[90](k, 2654435761) + x) % m
                local jr = (jI[1] - jn[60](jS, jx, 2)) % 256
                local jx = jr > 0 and v(jC[9], jr) or nil
                if jx == nil then
                    jj()
                end
                local jC = (jM[3](jI, 2) - jn[106](_, jc, jZ, 4, x, jS)) % jM[10]
                ;
                local jr = (jM[4](jI, jM[7]) - jn[106](_, jc, jZ, 3, x, jS)) % jM[11]
                ;
                local js = (jM[5](jI, jM[8]) - jn[106](_, jc, jZ, 2, x, jS)) % jM[12]
                ;
                local je = (jM[6](jI, jM[9]) - jn[106](_, jc, jZ, 1, x, jS)) % jM[13]
                ;
                local x, jL, jE, ja = je, js, jr, jC
                ;
                local jC = jI[jq - 1] + jI[jq] * 256
                ;
                local jr = jn[154](_, jc, jZ, jx, x, jL, jE, ja, k, jS)
                ;
                if jC ~= jr then
                    jj()
                end
                ;
                return jx, x, jL, jE, ja
            end
            ;
            local function x(k, jC, jx, jr, jc)
                if #k < 2 or #k > 2 + 5 * jC or jx(k, 1) ~= 1 then
                    return jc()
                end
                local js = jx(k, 2)
                if js ~= jC or js > 32 then
                    return jc()
                end
                local jC, je = {
                }, {
                }
                local jZ = 3
                for jS = 1, js do
                    local js, jL = 0, 1
                    for jE = 1, 5 do
                        local ja = jx(k, jZ)
                        if ja == nil then
                            return jc()
                        end
                        jZ = jZ + 1
                        js = js + (ja % 128) * jL
                        if ja < 128 then
                            if jE > 1 and ja == 0 then
                                return jc()
                            end
                            break
                        end
                        if jE == 5 then
                            return jc()
                        end
                        jL = jL * 128
                    end
                    local jx = js % 4
                    js = jr(js / 4)
                    if js > 4294967295 or jx > 2 or (jx == 1 and js > 512) or (jx == 2 and js == 0) then
                        return jc()
                    end
                    jC[jS], je[jS] = js, jx
                end
                if jZ ~= #k + 1 then
                    return jc()
                end
                return jC, je
            end
            local function k(jC, jx, jr, jc, js, je, jZ, jS, jL, jE, ja)
                if jS(jC) ~= jL or #jC > 2 + 5 * #jx then
                    return ja()
                end
                local jS, jL = x(jC, #jx, je, jZ, ja)
                local x = {
                }
                for jC = 1, #jx do
                    local jZ, jM, jq = jS[jC], jL[jC], je(jx, jC)
                    local jC = jZ * 4 + jM
                    if x[jC] then
                        return ja()
                    end
                    x[jC] = true
                    local x = jr[-2]
                    if jq == 114 then
                        if jM ~= 1 or jZ < 0 or (x ~= nil and jZ >= x) or jr[jZ] == nil then
                            return ja()
                        end
                    elseif jq == 99 then
                        if jM ~= 2 or jZ < 1 or jZ > jc then
                            return ja()
                        end
                    elseif jq == 98 then
                        if jM ~= 0 or jZ > 1 then
                            return ja()
                        end
                    elseif jq == 105 then
                        if jM ~= 0 or jZ > 65535 then
                            return ja()
                        end
                    else
                        return ja()
                    end
                end
                for x = 1, #jx do
                    local jC = jL[x]
                    if jC == 1 then
                        jS[x] = jr[jS[x]]
                    elseif jC == 2 then
                        local jC = js(jS[x])
                        if jC == nil then
                            return ja()
                        end
                        jS[x] = jC
                    end
                end
                return jE(jS)
            end
            local function x(jC, jx, jr, jc, js, je, jZ, jS, jL, jE, ja, jM, jq)
                local ju, jI, jD, jt, jU = jM(jC, 1, 5)
                local jC = 0
                for jM = 1, 4 do
                    local jO, jv = ju, jx
                    if jM == 2 then
                        jO, jv = jI, jr
                    elseif jM == 3 then
                        jO, jv = jD, jc
                    elseif jM == 4 then
                        jO, jv = jt, js
                    end
                    if jv < 0 or jv >= 4294967296 or jv % 1 ~= 0 then
                        return jq()
                    end
                    if jO == 107 then
                        if jM == 1 or jv < 1 or jv > jZ then
                            return jq()
                        end
                        jC = jC + (jM == 4 and 4 or jM - 1)
                    elseif jO == 114 then
                        if jv >= je then
                            return jq()
                        end
                    elseif jO == 117 then
                        if jv < 1 or jv > jS then
                            return jq()
                        end
                    elseif jO == 112 then
                        if jv < 1 or jv > jL then
                            return jq()
                        end
                    elseif jO == 106 then
                        if jv < 1 or jv > jE then
                            return jq()
                        end
                    elseif jO == 98 then
                        if jv > 1 then
                            return jq()
                        end
                    elseif jO == 122 then
                        if jv ~= 0 then
                            return jq()
                        end
                    elseif jO ~= 105 then
                        return jq()
                    end
                end
                if jU == 99 or jU == 109 then
                    if (jr > 0 and jx + jr > je) or (jc > 1 and jx + jc - 1 > je) or (jU == 109 and (jx + 1 >= je or jr == 1)) then
                        return jq()
                    end
                elseif jU == 114 or jU == 118 then
                    if (jr > 1 and jx + jr - 1 > je) or (jr == 0 and jx > je) or (jU == 118 and ja ~= 1) then
                        return jq()
                    end
                elseif jU == 110 then
                    if jx > jr then
                        return jq()
                    end
                elseif jU == 108 then
                    if jx + jr >= je then
                        return jq()
                    end
                elseif jU == 102 then
                    if jr == 0 or jx + 2 + jr >= je then
                        return jq()
                    end
                elseif jU >= 49 and jU <= 52 then
                    if jx + jU - 48 >= je then
                        return jq()
                    end
                elseif jU == 103 then
                    jC = jC + 8
                elseif jU ~= 46 then
                    return jq()
                end
                return jC
            end
            local function jC(jx, jr, jc)
                local js, je, jZ = jx[2], jx[1], jx[3]
                if js == 0 and jr == false then
                    return je + 1
                end
                if js == 1 and (jr == jZ or jr == je + 1) then
                    return jr
                end
                if js == 2 and jr == jZ then
                    return jZ
                end
                if js == 3 and jr == nil then
                    return nil
                end
                return jc()
            end
            local function jx(jr, jc, js, je, jZ, jS, jL, jE)
                local ja = jF[74](jL)
                local jM, jq, ju, jI, jD = jB(jr, jc, js, je, jZ, jS, ja)
                local jB = N[jM]
                if jB == nil then
                    return jj()
                end
                local N = jB[1]
                local jc = u(jM, N)
                local js = jr[8]
                local jZ = (jq - jn[90](650051, ja)) % js[9 + 4]
                local jt = (ju - jn[90](1811961, ja)) % js[9 + 3]
                local jU = (jI - jn[90](1163389, ja)) % js[9 + 2]
                local jO = (jD - jn[90](1097639, ja)) % js[9 + 1]
                local js = jS == jE[1] and jE[2] or 0
                if jB[2] ~= js then
                    jj()
                end
                if (js == 1 or js == 2) and jO ~= jE[3] then
                    jj()
                end
                local js = x(jB[3], jZ, jt, jU, jO, jr[6], p, jr[12], C, jr[2], jr[4], v, jj)
                local x = (jM * 51455 + jq * 169 + ju * 81 + jn[90](jI, 668265263) + jn[90](jD, 374761393) + jS) % m
                local m = jn[60]((jL * 30759) % 2147483647, x, 7) % 2147483647
                local x, jL = jB[4], false
                if x then
                    local jB = jh(jt, je, jS, m)
                    if jb(jB) ~= J or #jB < 2 or #jB > 2 + 5 * #x then
                        return jj()
                    end
                    local function jE(ja)
                        if ja == jt then
                            return jj()
                        end
                        return jh(ja, je, jS, m)
                    end
                    jL = k(jn[189](jB, _, je, jS, m, 43546), x, jr[7], p, jE, v, O, jb, J, jR, jj)
                    js = 0
                end
                local x = (jn[143](jM, jZ, jt, jU, jO, _, jS) + N * 479 + m + js) % 2147483647
                return jR({
                    jO,
                    jc,
                    jZ,
                    N,
                    jU,
                    m,
                    jM,
                    jS + 1,
                    jt,
                    js,
                    jL,
                    x,
                })
            end
            local function x(m, k, v, N, p, jB, jr)
                if N[2] then
                    return jj()
                end
                local jc = m[1][jr]
                if jc == nil then
                    return jj()
                end
                local jh = (jr - 1) % 127 + 1
                local js = k[jh]
                if js ~= nil and js[1] == jr then
                    return jc, js[2]
                end
                local js = {
                }
                local je = jc[4]
                for jZ = jr, jc[1] do
                    local jS = jx(m, v, N, p, jB, jZ, je, jc)
                    js[jZ - jr + 1] = jS
                    je = jS[6]
                end
                k[jh] = jR({
                    jr,
                    jR(js),
                })
                return jc, js
            end
            local function m(k, v, N, p, jB)
                if k[13] ~= jQ or jF[42](v) ~= nil or jF[42](N) ~= nil or (jF[84] ~= nil and jF[84]()) then
                    c()
                end
                local k, v = p[7], p[4]
                local N = jn[143](k, p[3], p[9], p[5], p[1], _, jB)
                if p[2] ~= u(k, v) or p[8] ~= jB + 1 or p[12] ~= (N + v * 479 + p[6] + p[10]) % 2147483647 then
                    jj()
                end
                if jm() then
                    jX()
                    ;
                    c()
                end
            end
            r(function()
                jY = {
                }
                ;
                _ = nil
            end)
            local u
            ;
            local function k(v, N, p, jY, jB, jx, jm, jr, jc, jh, ...)
                jA()
                if jb(N) ~= Z or N < 1 or N > C or N % 1 ~= 0 or jb(p) ~= R then
                    jj()
                end
                if jl(jB, N * 40503 + jY * 131 + #p) ~= e(jY, N, #p) then
                    jj()
                end
                u()
                local jY = ((N - 1) % 4) + 1
                if not I[jY] then
                    if w[jY]() % 4093 ~= g[jY] then
                        c()
                    end
                    I[jY] = true
                end
                local g = jT(N)
                local I, w, jY = g[1], g[2], g[3]
                if #p ~= I[12] then
                    jj()
                end
                local g = I[3]
                local jT, jB, js = I[5], I[4], I[7]
                ;
                local je, jZ, jQ = V(I[6], js, jT, jB, jx, jm, jr, jc, jh, ...)
                if z == nil then
                    z = o()
                end
                ;
                local V = jZ[-4]
                ;
                V[1] = je
                ;
                V[2] = js
                ;
                V[3] = jZ
                ;
                V[4] = p
                ;
                V[5] = d
                ;
                V[6] = jQ
                ;
                V[7] = z
                ;
                V[8] = N
                ;
                V[9] = g
                ;
                V[10] = _
                ;
                local o = 1
                local d = 1096
                while true do
                    jA()
                    local p, z = x(I, w, jY, v, N, g, o)
                    local x, g = p[1], false
                    for N = o, x do
                        local _ = z[N - o + 1]
                        v[2], v[3], v[4], v[5] = _[10] ~= 0, N, _[6], _
                        g = _[2](V, _)
                        v[2] = false
                        jA()
                        if N ~= x and g ~= false then
                            jj()
                        end
                        d = d - 1
                        if d == 0 then
                            m(I, w, je, _, N)
                            d = 1096
                        end
                    end
                    o = jC(p, g, jj)
                    if o == nil then
                        local x, m, V, g = jZ[2], jZ[3], jZ[4], jZ[5]
                        P(je, jZ)
                        if m ~= nil then
                            return h(m, 1, x)
                        end
                        if x == 1 then
                            return V
                        end
                        if x == 2 then
                            return V, g
                        end
                        return 
                    end
                end
            end
            local decoder_exports = {get_proto=jT, get_instruction=jx, get_block=x}
            local x = b[S]
            local b = (jb(x) == R and jb(x[L]) == Q) and x[L] or nil
            local x = 0
            u = function()
                if b ~= nil and b() ~= nil then
                    jX()
                    ;
                    c()
                end
                x = x + 1
                if x == 1 or x >= 64 then
                    x = 0
                    E()
                end
            end
            return decoder_exports
        end
        local x = {
            jk[1],
            jk[2],
        }
        ;
        local b = x
        ;
        do
            local x = {
                function(b, m)
                    return b[m]
                end,
                function(b, m)
                    return b[m] + b[m + 1] * 256
                end,
                function(b, m)
                    return b[m] + b[m + 1] * 256 + b[m + 2] * 65536 + b[m + 3] * 16777216
                end,
            }
            ;
            local b = {
                1,
                2,
                4,
            }
            ;
            local m = {
                256,
                65536,
                4294967296,
            }
            ;
            local V = {
                1330675,
                1419573,
                601749,
                169265,
            }
            ;
            jF[74] = function(c)
                local g = c
                ;
                for h = 1, 4 do
                    g = jl(g, O(g / 65536))
                    ;
                    g = jn[90](g, V[h]) % 2147483648
                    ;
                    g = (g + 1243123 + h * 1036585) % 2147483648
                    ;
                    g = jl(g, O(g / 2048))
                    ;
                    local V = 5 + h * 3
                    ;
                    g = (g * jV[V]) % 2147483648 + O(g / jV[31 - V])
                end
                ;
                return (g + c) % 2147483648
            end
            ;
            jF[99] = function(V, c, g, h)
                if jb(c) ~= R or jb(g) ~= Z or g < 1 or g > 513 or g % 1 ~= 0 or c[g] == nil then
                    jj()
                end
                ;
                if jb(V) == Z and V % 1 == 0 and (V ~= 0 or 1 / V > 0) and V >= -1073741824 and V < 1073741824 then
                    if h ~= nil then
                        h[-g] = true
                    end
                    ;
                    local S = (V * c[1026 + g] + c[g]) % 2147483648
                    ;
                    local L = c[513 + g]
                    ;
                    return (S + L - 2 * n(S, L)) - 1073741824
                end
                ;
                if h ~= nil then
                    h[-g] = nil
                end
                ;
                return V
            end
            ;
            jF[64] = function(V, c, g, h)
                if jb(c) ~= R or jb(g) ~= Z or g < 1 or g > 513 or g % 1 ~= 0 or c[g] == nil then
                    jj()
                end
                ;
                local S = (jb(V) == Z and V % 1 == 0 and (V ~= 0 or 1 / V > 0) and V >= -1073741824 and V < 1073741824)
                ;
                if h ~= nil then
                    local L = h[-g]
                    ;
                    if (L == true and not S) or (L ~= true and S) then
                        jj()
                    end
                end
                ;
                if S then
                    local h = V + 1073741824
                    ;
                    local S = c[513 + g]
                    ;
                    local L = h + S - 2 * n(h, S)
                    ;
                    local h = jn[90]((L - c[g]) % 2147483648, c[1539 + g]) % 2147483648
                    ;
                    if h >= 1073741824 then
                        h = h - 2147483648
                    end
                    ;
                    if h == 0 then
                        return 0
                    end
                    ;
                    return h
                end
                ;
                return V
            end
            ;
            jF[91] = function(V, c, g)
                local h = g < 513 and g or 513
                local S = {
                }
                for L = 0, h - 1 do
                    S[L] = L + 1
                end
                local L = h - 1 < 29 and h - 1 or 29
                local P = h - 1 < 255 and h - 1 or 255
                local u = jn[3](c, ((V * 131 + 7) % 65535) + 1)
                local I = (V * 10029 + u * 12187 + y * 32882) % 2147483647
                for u = L, 1, -1 do
                    I = jl(jn[90](I, 25205) % 2147483647, O(I / 4096) + 118217) % 2147483648
                    local L = I % (u + 1)
                    S[u], S[L] = S[L], S[u]
                end
                for L = P, 31, -1 do
                    I = jl(jn[90](I, 25205) % 2147483647, O(I / 4096) + 118217) % 2147483648
                    local P = 30 + I % (L - 29)
                    S[L], S[P] = S[P], S[L]
                end
                local L = {
                }
                local P = jn[3](c, ((V * 257 + 19) % 65535) + 1)
                I = (V * 12187 + P * 10029 + y * 118217 + 137) % 2147483647
                for V = 1, h do
                    I = (I * 25205 + 32882) % 2147483647
                    local c = I ~= 0 and I or 13579
                    I = (I * 25205 + 118217) % 2147483647
                    local h = I ~= 0 and I or 24681
                    I = (I * 25205 + 10029) % 2147483647
                    local y = 1 + 2 * (I % 32768)
                    local P = 1
                    for u = 1, 5 do
                        P = jn[90](P, (2 - jn[90](y, P) % 2147483648) % 2147483648) % 2147483648
                    end
                    L[V], L[513 + V], L[1026 + V], L[1539 + V] = c, h, y, P
                end
                S[-1] = L
                S[-2] = g
                return S
            end
            ;
            jF[44] = i[5]
            ;
            jF[67] = F
            ;
            jF[98] = i[7]
            ;
            jF[94] = i[15]
            ;
            jF[76] = function(F)
                local V, c, g, h = F % 4 + 1, O(F / 4) % 4 + 1, O(F / 16) % 4 + 1, O(F / 64) % 4 + 1
                local y, S, L, P = b[V], b[c], b[g], b[h]
                if y == nil or S == nil or L == nil or P == nil then
                    K()
                end
                return {
                    3 + y + S + L + P,
                    F,
                    x[V],
                    x[c],
                    x[g],
                    x[h],
                    2 + y,
                    2 + y + S,
                    2 + y + S + L,
                    m[V],
                    m[c],
                    m[g],
                    m[h],
                }
            end
        end
        ;
        local F = jR({
            [24] = function(x, b)
                local m, V, c, g, h, y, S, L = x[1], x[2], x[3], x[4], b[3], b[9], b[5], b[1]
                ;
                local x = c[1]
                ;
                local b, P
                ;
                b = h
                ;
                P = jn[186](g[L])
                ;
                x = X(P, m, V, b, y, S, x)
                ;
                c[1] = x
                ;
                return false
            end,
            [4] = function(x, b)
                local m, V, c, g, h = x[1], x[2], x[4], b[3], b[9]
                ;
                local x = V[-1]
                ;
                local b = jF[99]
                ;
                local y
                ;
                y = jn[186](c[h])
                ;
                m[V[g]] = b(y, x, V[g], m)
                ;
                return false
            end,
            [14] = function(x, b)
                local m, V, c, g, h = x[1], x[2], b[3], b[9], b[5]
                ;
                local x = V[-1]
                ;
                local b = jF[99]
                ;
                local y = jF[64]
                ;
                m[V[c]] = b(y(m[V[g]], x, V[g], m) .. U[h], x, V[c], m)
                ;
                return false
            end,
            [5] = function(x, b)
                local m, V, c, g, h = x[1], x[2], b[3], b[9], b[5]
                ;
                local x = V[-1]
                ;
                local b = jF[99]
                ;
                local y = jF[64]
                ;
                m[V[c]] = b(y(m[V[g]], x, V[g], m) ~= U[h], x, V[c], m)
                ;
                return false
            end,
            [43] = function(x, b)
                local m, V, c, g, h = x[1], x[2], b[3], b[1], b[8]
                ;
                local x = V[-1]
                ;
                local b = jF[64]
                ;
                local y = b(m[V[c]], x, V[c], m)
                ;
                if not (y == nil or y == false) then
                    h = g
                end
                ;
                return h
            end,
            [46] = function(x, b)
                local m, V = x[1], x[2]
                ;
                local x = V[-1]
                ;
                local V = jF[99]
                ;
                local c = jF[64]
                ;
                local g = b[11]
                ;
                local b = c(m[g[1]], x, g[1], m)
                ;
                b = (b) == (g[2])
                ;
                jA()
                ;
                m[g[3]] = V(b, x, g[3], m)
                ;
                return false
            end,
            [47] = function(x, b)
                local m, V, c, g, h = x[1], x[2], b[3], b[9], b[5]
                ;
                local x = V[-1]
                ;
                local b = jF[64]
                ;
                local y = b(m[V[g]], x, V[g], m)
                ;
                m[V[c]][y] = b(m[V[h]], x, V[h], m)
                ;
                return false
            end,
            [56] = function(x, b)
                local m, V = x[1], x[2]
                ;
                local x = V[-1]
                ;
                local V = jF[99]
                ;
                local c = b[11]
                ;
                local b = c[1]
                ;
                local g = c[2]
                ;
                local h = c[3]
                ;
                local y = c[4]
                ;
                local S = c[5]
                ;
                local L = c[6]
                ;
                local P = c[7]
                ;
                m[c[8]] = V(b, x, c[8], m)
                ;
                m[c[9]] = V(g, x, c[9], m)
                ;
                m[c[10]] = V(h, x, c[10], m)
                ;
                m[c[11]] = V(y, x, c[11], m)
                ;
                m[c[12]] = V(S, x, c[12], m)
                ;
                m[c[13]] = V(L, x, c[13], m)
                ;
                m[c[14]] = V(P, x, c[14], m)
                ;
                return false
            end,
            [20] = function(x, b)
                local m, V, c, g, h = x[1], x[2], b[3], b[9], b[5]
                ;
                local x = V[-1]
                ;
                local b = jF[99]
                ;
                local y = jF[64]
                ;
                m[V[c]] = b(U[g] .. y(m[V[h]], x, V[h], m), x, V[c], m)
                ;
                return false
            end,
            [31] = function(x, b)
                local m, V, c, g, h, y, S, L = x[1], x[2], x[4], x[7], x[8], x[10], b[3], b[9]
                ;
                local x = V[-1]
                ;
                local b = jF[99]
                ;
                local P = jF[64]
                ;
                local i, u, I = l(L)
                ;
                local i = {
                }
                ;
                for u = 1, #I do
                    local O = I[u]
                    ;
                    local k, v = O[1], O[2]
                    ;
                    if k == 0 then
                        if v < 0 or (V[-2] ~= nil and v >= V[-2]) or V[v] == nil then
                            jj()
                        end
                        ;
                        i[u] = P(m[V[v]], x, V[v], m)
                    elseif k == 1 then
                        if v < 1 or v > #c then
                            jj()
                        end
                        ;
                        i[u] = c[v]
                    else
                        jj()
                    end
                    ;
                    if i[u] == nil then
                        jj()
                    end
                end
                ;
                m[V[S]] = b(g(L, i, h, jn[50](y, L, h * 4099 + #I * 131 + 17)), x, V[S], m)
                ;
                return false
            end,
            [8] = function(x, b)
                local m, V, c, g = x[1], x[2], b[3], b[9]
                ;
                local x = V[-1]
                ;
                local b = jF[99]
                ;
                local h = jF[64]
                ;
                m[V[c]] = b(jn[186](h(m[V[g]], x, V[g], m)), x, V[c], m)
                ;
                return false
            end,
            [13] = function(x, b)
                local m, V = x[1], x[2]
                ;
                local x = V[-1]
                ;
                local V = jF[99]
                ;
                local c = jF[64]
                ;
                local g = b[11]
                ;
                local b = c(m[g[1]], x, g[1], m)
                ;
                local h = c(m[g[2]], x, g[2], m)
                ;
                local y = c(m[g[3]], x, g[3], m)
                ;
                m[g[4]] = V(b, x, g[4], m)
                ;
                m[g[5]] = V(h, x, g[5], m)
                ;
                m[g[6]] = V(y, x, g[6], m)
                ;
                return false
            end,
            [11] = function(x, b)
                local m, V, c, g = x[1], x[2], b[3], b[9]
                ;
                do
                    local x = c
                    ;
                    while (x) <= (g) do
                        m[V[x]] = nil
                        ;
                        m[-(V[x])] = nil
                        ;
                        x = x + 1
                    end
                end
                ;
                return false
            end,
            [64] = function(x, b)
                local m, V, c, g, h = x[1], x[2], b[3], b[1], b[8]
                ;
                local x = V[-1]
                ;
                local b = jF[64]
                ;
                if b(m[V[c]], x, V[c], m) ~= nil then
                    h = g
                end
                ;
                return h
            end,
            [23] = function(x, b)
                local m, V, c, g, h = x[1], x[2], b[3], b[1], b[8]
                ;
                local x = V[-1]
                ;
                local b = jF[99]
                ;
                local y = jF[64]
                ;
                local S = W(y(m[V[c]], x, V[c], m))
                ;
                if S == nil then
                    G(__catlog_literals[50], 0)
                end
                ;
                local L = W(y(m[V[c + 1]], x, V[c + 1], m))
                ;
                if L == nil then
                    G(__catlog_literals[51], 0)
                end
                ;
                local P = W(y(m[V[c + 2]], x, V[c + 2], m))
                ;
                if P == nil then
                    G(__catlog_literals[52], 0)
                end
                ;
                m[V[c]] = b(S, x, V[c], m)
                ;
                m[V[c + 1]] = b(L, x, V[c + 1], m)
                ;
                m[V[c + 2]] = b(P, x, V[c + 2], m)
                ;
                if (P > 0 and S <= L) or (not (P > 0) and L <= S) then
                    m[V[c + 3]] = b(S, x, V[c + 3], m)
                else
                    h = g
                end
                ;
                return h
            end,
            [55] = function(x, b)
                local m, V = x[1], x[2]
                ;
                local x = V[-1]
                ;
                local V = jF[99]
                ;
                local c = jF[64]
                ;
                local g = b[11]
                ;
                local b = c(m[g[1]], x, g[1], m)
                ;
                local c = g[2]
                ;
                m[g[3]] = V(b, x, g[3], m)
                ;
                m[g[4]] = V(c, x, g[4], m)
                ;
                return false
            end,
            [59] = function(x, b)
                local m, V, c, g, h, y, S, L = x[1], x[2], x[3], x[5], b[3], b[9], b[5], b[1]
                ;
                local x = c[1]
                ;
                local b, P
                ;
                b = h
                ;
                P = g[B[U[L]]]
                ;
                x = X(P, m, V, b, y, S, x)
                ;
                c[1] = x
                ;
                return false
            end,
            [70] = function(x, b)
                local m, V, c, g, h, y = x[1], x[2], x[3], x[6], b[3], b[9]
                ;
                local x = c[1]
                ;
                x = M(m, V, g, h, y, x)
                ;
                c[1] = x
                ;
                return false
            end,
            [22] = function(x, b)
                local x, m = b[1], b[8]
                ;
                m = x
                ;
                return m
            end,
            [40] = function(x, b)
                local m, V, c, g, h, y = x[1], x[2], x[5], b[3], b[9], b[5]
                ;
                local x = V[-1]
                ;
                local b = jF[99]
                ;
                local S, L
                ;
                S = c[B[U[h]]]
                ;
                L = U[y]
                ;
                m[V[g]] = b(S[L], x, V[g], m)
                ;
                return false
            end,
            [61] = function(x, b)
                local m, V, c, g, h = x[1], x[2], b[3], b[9], b[5]
                ;
                local x = V[-1]
                ;
                local b = jF[99]
                ;
                local y = jF[64]
                ;
                m[V[c]] = b(y(m[V[g]], x, V[g], m) * U[h], x, V[c], m)
                ;
                return false
            end,
            [26] = function(x, b)
                local m, V = x[1], x[2]
                ;
                local x = V[-1]
                ;
                local V = jF[99]
                ;
                local c = jF[64]
                ;
                local g = b[11]
                ;
                local b = c(m[g[1]], x, g[1], m)
                ;
                local h = c(m[g[2]], x, g[2], m)
                ;
                local y = c(m[g[3]], x, g[3], m)
                ;
                local S = c(m[g[4]], x, g[4], m)
                ;
                local c = nil
                ;
                m[g[5]] = V(b, x, g[5], m)
                ;
                m[g[6]] = V(h, x, g[6], m)
                ;
                m[g[7]] = V(y, x, g[7], m)
                ;
                m[g[8]] = V(S, x, g[8], m)
                ;
                m[g[9]] = V(c, x, g[9], m)
                ;
                return false
            end,
            [69] = function(x, b)
                local m, V, c, g, h, y = x[1], x[2], b[3], b[9], b[1], b[8]
                ;
                local x = V[-1]
                ;
                local b = jF[64]
                ;
                if b(m[V[c]], x, V[c], m) == b(m[V[g]], x, V[g], m) then
                    y = h
                end
                ;
                return y
            end,
            [71] = function(x, b)
                local m, V, c, g, h = x[1], x[2], b[3], b[1], b[8]
                ;
                local x = V[-1]
                ;
                local b = jF[64]
                ;
                local y = b(m[V[c]], x, V[c], m)
                ;
                if y == nil or y == false then
                    h = g
                end
                ;
                return h
            end,
            [65] = function(x, b)
                local m, V, c, g, h = x[1], x[2], b[3], b[9], b[5]
                ;
                local x = V[-1]
                ;
                local b = jF[99]
                ;
                local y = jF[64]
                ;
                m[V[c]] = b(y(m[V[g]], x, V[g], m) / U[h], x, V[c], m)
                ;
                return false
            end,
            [21] = function(x, b)
                local m, V, c, g, h = x[1], x[2], x[4], b[3], b[9]
                ;
                local x = V[-1]
                ;
                local b = jF[64]
                ;
                local y
                ;
                y = b(m[V[h]], x, V[h], m)
                ;
                jn[88](c[g], y)
                ;
                return false
            end,
            [58] = function(x, b)
                local m, V = x[1], x[2]
                ;
                local x = V[-1]
                ;
                local V = jF[99]
                ;
                local c = jF[64]
                ;
                local g = b[11]
                ;
                local b = c(m[g[1]], x, g[1], m)
                ;
                b = not (b)
                ;
                m[g[2]] = V(b, x, g[2], m)
                ;
                return false
            end,
            [19] = function(x, b)
                local m, V, c, g, h, y = x[1], x[2], x[3], b[3], b[9], b[5]
                ;
                local x = c[1]
                ;
                D(m, V, g, h, y, x)
                ;
                c[1] = x
                ;
                return false
            end,
            [72] = function(x, b)
                local m, V, c, g, h, y, S = x[1], x[2], x[3], b[3], b[9], b[5], b[1]
                ;
                local x = V[-1]
                ;
                local b = jF[99]
                ;
                local L = jF[64]
                ;
                local P = c[1]
                ;
                local i, M
                ;
                m[V[g + 1]] = b(L(m[V[g]], x, V[g], m), x, V[g + 1], m)
                ;
                i = g
                ;
                M = (L(m[V[g]], x, V[g], m))[U[S]]
                ;
                P = X(M, m, V, i, h, y, P)
                ;
                c[1] = P
                ;
                return false
            end,
            [30] = function(x, b)
                local m, V, c, g = x[1], x[2], b[3], b[9]
                ;
                local x = V[-1]
                ;
                local b = jF[99]
                ;
                local h = jF[64]
                ;
                m[V[c]] = b(h(m[V[g]], x, V[g], m), x, V[c], m)
                ;
                return false
            end,
            [7] = function(x, b)
                local m, V = x[1], x[2]
                ;
                local x = V[-1]
                ;
                local V = jF[99]
                ;
                local c = b[11]
                ;
                local b = c[1]
                ;
                local g = c[2]
                ;
                local h = c[3]
                ;
                local y = c[4]
                ;
                local S = c[5]
                ;
                local L = c[6]
                ;
                local P = c[7]
                ;
                local i = c[8]
                ;
                m[c[9]] = V(b, x, c[9], m)
                ;
                m[c[10]] = V(g, x, c[10], m)
                ;
                m[c[11]] = V(h, x, c[11], m)
                ;
                m[c[12]] = V(y, x, c[12], m)
                ;
                m[c[13]] = V(S, x, c[13], m)
                ;
                m[c[14]] = V(L, x, c[14], m)
                ;
                m[c[15]] = V(P, x, c[15], m)
                ;
                m[c[16]] = V(i, x, c[16], m)
                ;
                return false
            end,
            [37] = function(x, b)
                local m, V, c, g, h = x[1], x[2], b[3], b[9], b[5]
                ;
                local x = V[-1]
                ;
                local b = jF[99]
                ;
                local y = jF[64]
                ;
                m[V[c]] = b(y(m[V[g]], x, V[g], m) * y(m[V[h]], x, V[h], m), x, V[c], m)
                ;
                return false
            end,
            [44] = function(x, b)
                local m, V = x[1], x[2]
                ;
                local x = V[-1]
                ;
                local V = jF[99]
                ;
                local c = b[11]
                ;
                local b = c[1] - 32768
                ;
                local g = c[1] - 32768
                ;
                local h = c[1] - 32768
                ;
                m[c[2]] = V(b, x, c[2], m)
                ;
                m[c[3]] = V(g, x, c[3], m)
                ;
                m[c[4]] = V(h, x, c[4], m)
                ;
                return false
            end,
            [29] = function(x, b)
                local m, V, c = x[1], x[2], b[3]
                ;
                local x = V[-1]
                ;
                local b = jF[99]
                ;
                local g
                ;
                g = {
                }
                ;
                m[V[c]] = b(g, x, V[c], m)
                ;
                return false
            end,
            [2] = function(x, b)
                local m, V = x[1], x[2]
                ;
                local x = V[-1]
                ;
                local V = jF[99]
                ;
                local c = b[11]
                ;
                local b = c[1]
                ;
                local g = c[2] - 32768
                ;
                local h = c[3]
                ;
                local y = c[2] - 32768
                ;
                m[c[4]] = V(b, x, c[4], m)
                ;
                m[c[5]] = V(g, x, c[5], m)
                ;
                m[c[6]] = V(h, x, c[6], m)
                ;
                m[c[7]] = V(y, x, c[7], m)
                ;
                return false
            end,
            [53] = function(x, b)
                local m, V, c = x[1], x[2], b[3]
                ;
                local x = V[-1]
                ;
                local b = jF[99]
                ;
                local g = jF[64]
                ;
                local h = g(m[V[c]], x, V[c], m)
                ;
                local g = jb(h)
                ;
                if g ~= Q then
                    local y = jJ(h)
                    ;
                    local S = jb(y) == R and rawget(y, jF[98])
                    ;
                    if S ~= nil and S ~= false then
                        local L, P, i = S(h)
                        ;
                        m[V[c]] = b(L, x, V[c], m)
                        ;
                        m[V[c + 1]] = b(P, x, V[c + 1], m)
                        ;
                        m[V[c + 2]] = b(i, x, V[c + 2], m)
                    elseif jb(y) == R and rawget(y, __catlog_literals[53]) ~= nil then
                        do

                        end
                    elseif g == R then
                        m[V[c]] = b(jy, x, V[c], m)
                        ;
                        m[V[c + 1]] = b(h, x, V[c + 1], m)
                        ;
                        m[V[c + 2]] = nil
                        ;
                        m[-(V[c + 2])] = nil
                    else
                        K()
                    end
                end
                ;
                return false
            end,
            [45] = function(x, b)
                local m, V, c, g = x[1], x[2], b[3], b[9]
                ;
                local x = V[-1]
                ;
                local b = jF[99]
                ;
                local h = (g ~= 0)
                ;
                m[V[c]] = b(h, x, V[c], m)
                ;
                return false
            end,
            [12] = function(x, b)
                local m, V, c, g, h = x[1], x[2], b[3], b[9], b[5]
                ;
                local x = V[-1]
                ;
                local b = jF[99]
                ;
                local y = jF[64]
                ;
                m[V[c]] = b(y(m[V[g]], x, V[g], m) + y(m[V[h]], x, V[h], m), x, V[c], m)
                ;
                return false
            end,
            [10] = function(x, b)
                local m, V, c, g = x[1], x[2], b[3], b[9]
                ;
                local x = V[-1]
                ;
                local b = jF[99]
                ;
                local h = jF[64]
                ;
                local y, S, L = h(m[V[c]], x, V[c], m), h(m[V[c + 1]], x, V[c + 1], m), h(m[V[c + 2]], x, V[c + 2], m)
                ;
                if g == 2 then
                    local h, P = y(S, L)
                    ;
                    m[V[c + 3]] = b(h, x, V[c + 3], m)
                    ;
                    m[V[c + 4]] = b(P, x, V[c + 4], m)
                elseif g == 1 then
                    m[V[c + 3]] = b(y(S, L), x, V[c + 3], m)
                elseif g == 3 then
                    local h, P, i = y(S, L)
                    ;
                    m[V[c + 3]] = b(h, x, V[c + 3], m)
                    ;
                    m[V[c + 4]] = b(P, x, V[c + 4], m)
                    ;
                    m[V[c + 5]] = b(i, x, V[c + 5], m)
                else
                    local h, P = s(y(S, L))
                    ;
                    for h = 1, g do
                        m[V[c + 3 + h - 1]] = b(P[h], x, V[c + 3 + h - 1], m)
                    end
                end
                ;
                return false
            end,
            [27] = function(x, b)
                local m, V = x[1], x[2]
                ;
                local x = V[-1]
                ;
                local V = jF[99]
                ;
                local c = jF[64]
                ;
                local g = b[11]
                ;
                local b = c(m[g[1]], x, g[1], m)
                ;
                local h = c(m[g[2]], x, g[2], m)
                ;
                m[g[3]] = V(b, x, g[3], m)
                ;
                m[g[4]] = V(h, x, g[4], m)
                ;
                return false
            end,
            [15] = function(x, b)
                local m, V, c, g = x[1], x[2], b[3], b[9]
                ;
                local x = V[-1]
                ;
                local b = jF[99]
                ;
                local h = jF[64]
                ;
                local s = h(m[V[g]], x, V[g], m)
                ;
                m[V[c]] = b(not s, x, V[c], m)
                ;
                return false
            end,
            [35] = function(x, b)
                local m, V, c, g, h, s, y = x[1], x[2], x[3], x[4], b[3], b[9], b[1]
                ;
                local x = c[1]
                ;
                local b = h
                ;
                local h = jn[186](g[y])
                ;
                return q(h, m, V, b, s, x, c)
            end,
            [48] = function(x, b)
                local m, V = x[1], x[2]
                ;
                local x = V[-1]
                ;
                local V = jF[99]
                ;
                local c = b[11]
                ;
                local b = c[1] - 32768
                ;
                local g = c[2] - 32768
                ;
                m[c[3]] = V(b, x, c[3], m)
                ;
                m[c[4]] = V(g, x, c[4], m)
                ;
                return false
            end,
            [16] = function(x, b)
                local m, V, c, g, h = x[1], x[2], x[3], b[3], b[9]
                ;
                local x = V[-1]
                ;
                local b = jF[64]
                ;
                local s = c[1]
                ;
                local y = g
                ;
                local g = b(m[V[y]], x, V[y], m)
                ;
                return q(g, m, V, y, h, s, c)
            end,
            [54] = function(x, b)
                local m, V, c, g, h = x[1], x[2], b[3], b[9], b[5]
                ;
                local x = V[-1]
                ;
                local b = jF[99]
                ;
                local s = jF[64]
                ;
                local y = s(m[V[h]], x, V[h], m)
                ;
                m[V[c]] = b((s(m[V[g]], x, V[g], m))[y], x, V[c], m)
                ;
                return false
            end,
            [6] = function(x, b)
                local m, V = x[1], x[2]
                ;
                local x = V[-1]
                ;
                local V = jF[99]
                ;
                local c = jF[64]
                ;
                local g = b[11]
                ;
                local b = c(m[g[1]], x, g[1], m)
                ;
                b = (g[2]) .. (b)
                ;
                jA()
                ;
                m[g[3]] = V(b, x, g[3], m)
                ;
                return false
            end,
            [36] = function(x, b)
                local m, V, c, g, h = x[1], x[2], x[5], b[3], b[9]
                ;
                local x = V[-1]
                ;
                local b = jF[99]
                ;
                local s, y
                ;
                s = B[U[h]]
                ;
                y = c[s]
                ;
                m[V[g]] = b(y, x, V[g], m)
                ;
                return false
            end,
            [25] = function(B, x)
                local b, m, V, c, g = B[1], B[2], x[3], x[9], x[5]
                ;
                local B = m[-1]
                ;
                local x = jF[99]
                ;
                local h = jF[64]
                ;
                local s, y
                ;
                s = h(b[m[c]], B, m[c], b)
                ;
                b[m[V + 1]] = x(s, B, m[V + 1], b)
                ;
                y = U[g]
                ;
                b[m[V]] = x(s[y], B, m[V], b)
                ;
                return false
            end,
            [57] = function(B, x)
                local b, m, V, c, g = B[1], B[2], B[3], x[3], x[9]
                ;
                local B = V[1]
                ;
                a(b, m, c, g, B, V)
                ;
                return nil
            end,
            [39] = function(B, x)
                local b, m, V, c, g = B[1], B[2], x[3], x[1], x[8]
                ;
                local B = m[-1]
                ;
                local x = jF[64]
                ;
                if x(b[m[V]], B, m[V], b) == nil then
                    g = c
                end
                ;
                return g
            end,
            [73] = function(B, x)
                local b, m = B[1], B[2]
                ;
                local B = m[-1]
                ;
                local m = jF[99]
                ;
                local V = x[11]
                ;
                local x = V[1]
                ;
                local c = V[2]
                ;
                local g = V[3]
                ;
                local h = V[4]
                ;
                local s = V[5]
                ;
                b[V[6]] = m(x, B, V[6], b)
                ;
                b[V[7]] = m(c, B, V[7], b)
                ;
                b[V[8]] = m(g, B, V[8], b)
                ;
                b[V[9]] = m(h, B, V[9], b)
                ;
                b[V[10]] = m(s, B, V[10], b)
                ;
                return false
            end,
            [1] = function(B, x)
                local b, m, V, c, g = B[1], B[2], x[3], x[1], x[8]
                ;
                local B = m[-1]
                ;
                local x = jF[99]
                ;
                local h = jF[64]
                ;
                local s = h(b[m[V]], B, m[V], b) + 1
                ;
                b[m[V]] = x(s, B, m[V], b)
                ;
                if s <= h(b[m[V + 1]], B, m[V + 1], b) then
                    b[m[V + 3]] = x(s, B, m[V + 3], b)
                    ;
                    g = c
                end
                ;
                return g
            end,
            [32] = function(B, x)
                local b, m, V, c, g = B[1], B[2], x[3], x[9], x[5]
                ;
                local B = m[-1]
                ;
                local x = jF[99]
                ;
                local h = jF[64]
                ;
                b[m[V]] = x((h(b[m[c]], B, m[c], b) < h(b[m[g]], B, m[g], b)), B, m[V], b)
                ;
                return false
            end,
            [66] = function(B, x)
                local b, m, V, c, g = B[1], B[2], x[3], x[9], x[5]
                ;
                local B = m[-1]
                ;
                local x = jF[99]
                ;
                local h = jF[64]
                ;
                local s = h(b[m[c]], B, m[c], b)
                ;
                local c = h(b[m[g]], B, m[g], b)
                ;
                b[m[V]] = x(s .. c, B, m[V], b)
                ;
                return false
            end,
            [49] = function(B, x)
                local b, m, V, c, g = B[1], B[2], x[3], x[9], x[5]
                ;
                local B = m[-1]
                ;
                local x = jF[99]
                ;
                local h = jF[64]
                ;
                b[m[V]] = x(h(b[m[c]], B, m[c], b) - h(b[m[g]], B, m[g], b), B, m[V], b)
                ;
                return false
            end,
            [42] = function(B, x)
                local b, m, V, c, g = B[1], B[2], x[3], x[9], x[5]
                ;
                local B = m[-1]
                ;
                local x = jF[99]
                ;
                local h = jF[64]
                ;
                b[m[V]] = x(h(b[m[c]], B, m[c], b) == U[g], B, m[V], b)
                ;
                return false
            end,
            [18] = function(B, x)
                local b, m = B[1], B[2]
                ;
                local B = m[-1]
                ;
                local m = jF[99]
                ;
                local V = jF[64]
                ;
                local c = x[11]
                ;
                local x = c[1]
                ;
                local g = c[2] - 32768
                ;
                local h = V(b[c[3]], B, c[3], b)
                ;
                local V = c[2] - 32768
                ;
                b[c[4]] = m(x, B, c[4], b)
                ;
                b[c[5]] = m(g, B, c[5], b)
                ;
                b[c[6]] = m(h, B, c[6], b)
                ;
                b[c[7]] = m(V, B, c[7], b)
                ;
                return false
            end,
            [67] = function(B, x)
                local b, m, V, c, g = B[1], B[2], x[3], x[9], x[5]
                ;
                local B = m[-1]
                ;
                local x = jF[99]
                ;
                local h = jF[64]
                ;
                b[m[V]] = x(h(b[m[c]], B, m[c], b) == h(b[m[g]], B, m[g], b), B, m[V], b)
                ;
                return false
            end,
            [3] = function(B, x)
                local b, m = B[1], B[2]
                ;
                local B = m[-1]
                ;
                local m = jF[99]
                ;
                local V = x[11]
                ;
                local x = V[1] - 32768
                ;
                local c = V[2]
                ;
                b[V[3]] = m(x, B, V[3], b)
                ;
                b[V[4]] = m(c, B, V[4], b)
                ;
                return false
            end,
            [62] = function(B, x)
                local b, m, V, c, g, h = B[1], B[2], x[3], x[9], x[1], x[8]
                ;
                local B = m[-1]
                ;
                local x = jF[64]
                ;
                if x(b[m[V]], B, m[V], b) ~= U[c] then
                    h = g
                end
                ;
                return h
            end,
            [68] = function(B, x)
                local b, m, V, c, g = B[1], B[2], x[3], x[9], x[5]
                ;
                local B = m[-1]
                ;
                local x = jF[99]
                ;
                local h = jF[64]
                ;
                b[m[V]] = x(h(b[m[c]], B, m[c], b) + U[g], B, m[V], b)
                ;
                return false
            end,
            [33] = function(B, x)
                local b, m, V, c, g = B[1], B[2], x[3], x[9], x[8]
                ;
                local B = m[-1]
                ;
                local x = jF[99]
                ;
                local h = jF[64]
                ;
                local s
                ;
                s = h(b[m[c]], B, m[c], b)
                ;
                b[m[V]] = x(jn[159](s, g * 40503 + V), B, m[V], b)
                ;
                return false
            end,
            [51] = function(B, x)
                local b, m, V, c, g, h = B[1], B[2], x[3], x[9], x[1], x[8]
                ;
                local B = m[-1]
                ;
                local x = jF[64]
                ;
                if x(b[m[V]], B, m[V], b) == U[c] then
                    h = g
                end
                ;
                return h
            end,
            [9] = function(B, x)
                local b, m, V, c, g, h = B[1], B[2], B[3], x[3], x[9], x[5]
                ;
                local B = m[-1]
                ;
                local x = jF[64]
                ;
                local s = V[1]
                ;
                local y, S
                ;
                y = c
                ;
                S = x(b[m[y]], B, m[y], b)
                ;
                s = X(S, b, m, y, g, h, s)
                ;
                V[1] = s
                ;
                return false
            end,
            [38] = function(B, x)
                local b, m, V, c, g = B[1], B[2], x[3], x[9], x[5]
                ;
                local B = m[-1]
                ;
                local x = jF[64]
                ;
                local h, s, y
                ;
                h = x(b[m[V]], B, m[V], b)
                ;
                s = U[c]
                ;
                y = x(b[m[g]], B, m[g], b)
                ;
                h[s] = y
                ;
                return false
            end,
            [52] = function(B, x)
                local b, m, V, c = B[1], B[2], x[3], x[9]
                ;
                local B = m[-1]
                ;
                local x = jF[99]
                ;
                local g = jF[64]
                ;
                b[m[V]] = x((jb(g(b[m[c]], B, m[c], b)) == Q), B, m[V], b)
                ;
                return false
            end,
            [28] = function(B, x)
                local b, m, V, c = B[1], B[2], x[3], x[9]
                ;
                local B = m[-1]
                ;
                local x = jF[99]
                ;
                local g = jF[64]
                ;
                local h = g(b[m[c]], B, m[c], b)
                ;
                b[m[V]] = x(#h, B, m[V], b)
                ;
                return false
            end,
            [60] = function(B, x)
                local b, m, V, c = B[1], B[2], x[3], x[9]
                ;
                local B = m[-1]
                ;
                local x = jF[99]
                ;
                local g = U[c]
                ;
                local c = g
                ;
                b[m[V]] = x(c, B, m[V], b)
                ;
                return false
            end,
            [63] = function(B, x)
                local b, m = B[1], B[2]
                ;
                local B = m[-1]
                ;
                local m = jF[99]
                ;
                local V = jF[64]
                ;
                local c = x[11]
                ;
                local x = c[1] - 32768
                ;
                local g = #(V(b[c[2]], B, c[2], b))
                ;
                jA()
                ;
                b[c[3]] = m(x, B, c[3], b)
                ;
                b[c[4]] = m(g, B, c[4], b)
                ;
                return false
            end,
            [34] = function(B, x)
                local b, m, V, c, g, h = B[1], B[2], x[3], x[9], x[1], x[8]
                ;
                local B = m[-1]
                ;
                local x = jF[64]
                ;
                if x(b[m[V]], B, m[V], b) ~= x(b[m[c]], B, m[c], b) then
                    h = g
                end
                ;
                return h
            end,
            [50] = function(B, x)
                local b, m, V, c, g = B[1], B[2], x[3], x[1], x[8]
                ;
                local B = m[-1]
                ;
                local x = jF[99]
                ;
                local h = jF[64]
                ;
                local s = h(b[m[V + 3]], B, m[V + 3], b)
                ;
                if s ~= nil then
                    b[m[V + 2]] = x(s, B, m[V + 2], b)
                    ;
                    g = c
                end
                ;
                return g
            end,
            [17] = function(B, x)
                local b, m, V, c = B[1], B[2], x[3], x[9]
                ;
                local B = m[-1]
                ;
                local x = jF[64]
                ;
                jn[88](x(b[m[V]], B, m[V], b), x(b[m[c]], B, m[c], b))
                ;
                return false
            end,
            [41] = function(B, x)
                local b, m, V, c, g = B[1], B[2], x[3], x[9], x[5]
                ;
                local B = m[-1]
                ;
                local x = jF[99]
                ;
                local h = jF[64]
                ;
                local s, y
                ;
                s = h(b[m[c]], B, m[c], b)
                ;
                y = U[g]
                ;
                b[m[V]] = x(s[y], B, m[V], b)
                ;
                return false
            end,
        })
        ;
        f = nil
        ;
        local B = jg
        ;
        r(function()
            B = nil
        end)
        ;
        e = function(x, b, m)
            if jb(B) ~= J then
                jj()
            end
            return jn[50](B, b, x * 4099 + m * 131 + 17)
        end
        ;
        local B = t(function()
            return ji
        end, U, F, j, jg, 73)
        F = nil
        ;
        return {decoder=B,jn=jn,jF=jF,count=C,constant_context=jh,constant_get=jx,prototypes=l,key=jg,fingerprint=jk,global_names=global_name_map}
    end)
    if not Y then error(T,0) end
    return T
end)(59474)
