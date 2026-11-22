-- Pure-Luau implementations of MD5, SHA-1, SHA-256, Blake2b, Blake-3.
-- Used by EncodingService:ComputeStringHash / ComputeBufferHash so hash
-- fixtures match the canonical digests (e.g. sha256("hello") =
-- 2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824).
-- Bitwise ops go through bit32: infix << >> ~ parse as type-parameter
-- syntax under lune's Luau config, so we stay library-only.

local Hash = {}

local band, bor, bxor, bnot = bit32.band, bit32.bor, bit32.bxor, bit32.bnot
local lshift, rshift, lrotate, rrotate =
	bit32.lshift, bit32.rshift, bit32.lrotate, bit32.rrotate

local TWO32 = 2 ^ 32

local function rotl(n, b)
	return lrotate(n, b % 32)
end

local function rotr(n, b)
	return rrotate(n, b % 32)
end

local function be32(n)
	return string.char(
		math.floor(n / 16777216) % 256,
		math.floor(n / 65536) % 256,
		math.floor(n / 256) % 256,
		n % 256
	)
end

local function le32(n)
	return string.char(
		n % 256,
		math.floor(n / 256) % 256,
		math.floor(n / 65536) % 256,
		math.floor(n / 16777216) % 256
	)
end

-- ============================ MD5 ============================
local md5_s = {
	7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22,
	5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20,
	4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23,
	6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21,
}
local md5_K = {}
do
	for i = 1, 64 do
		md5_K[i] = math.floor(math.abs(math.sin(i)) * TWO32) % TWO32
	end
end

function Hash.md5(msg)
	local len = #msg
	local a0, b0, c0, d0 = 0x67452301, 0xEFCDAB89, 0x98BADCFE, 0x10325476
	local withOne = msg .. "\128"
	local padLen = ((56 - #withOne % 64) + 64) % 64
	local padded = withOne
		.. string.rep("\0", padLen)
		.. le32(len * 8 % TWO32)
		.. le32(math.floor(len * 8 / TWO32) % TWO32)
	for blk = 1, #padded, 64 do
		local M = {}
		for j = 0, 15 do
			local o = blk + j * 4
			M[j + 1] = string.byte(padded, o)
				+ string.byte(padded, o + 1) * 256
				+ string.byte(padded, o + 2) * 65536
				+ string.byte(padded, o + 3) * 16777216
		end
		local A, B, C, D = a0, b0, c0, d0
		for i = 1, 64 do
			local F, g0
			if i <= 16 then
				F = bor(band(B, C), band(bnot(B), D))
				g0 = i - 1
			elseif i <= 32 then
				F = bor(band(D, B), band(bnot(D), C))
				g0 = (5 * (i - 1) + 1) % 16
			elseif i <= 48 then
				F = bxor(bxor(B, C), D)
				g0 = (3 * (i - 1) + 5) % 16
			else
				F = bxor(C, bor(B, bnot(D)))
				g0 = (7 * (i - 1)) % 16
			end
			F = (F + A + md5_K[i] + M[g0 + 1]) % TWO32
			A = D
			D = C
			C = B
			B = (B + rotl(F, md5_s[i])) % TWO32
		end
		a0 = (a0 + A) % TWO32
		b0 = (b0 + B) % TWO32
		c0 = (c0 + C) % TWO32
		d0 = (d0 + D) % TWO32
	end
	return le32(a0) .. le32(b0) .. le32(c0) .. le32(d0)
end

-- ============================ SHA-1 ============================
function Hash.sha1(msg)
	local len = #msg
	local h0, h1, h2, h3, h4 = 0x67452301, 0xEFCDAB89, 0x98BADCFE, 0x10325476, 0xC3D2E1F0
	local withOne = msg .. "\128"
	local padLen = ((56 - #withOne % 64) + 64) % 64
	local padded = withOne
		.. string.rep("\0", padLen)
		.. be32(math.floor(len * 8 / TWO32) % TWO32)
		.. be32(len * 8 % TWO32)
	for blk = 1, #padded, 64 do
		local w = {}
		for j = 1, 16 do
			local o = blk + (j - 1) * 4
			w[j] = string.byte(padded, o) * 16777216
				+ string.byte(padded, o + 1) * 65536
				+ string.byte(padded, o + 2) * 256
				+ string.byte(padded, o + 3)
		end
		for j = 17, 80 do
			w[j] = rotl(bxor(bxor(w[j - 3], w[j - 8]), bxor(w[j - 14], w[j - 16])), 1)
		end
		local a, b, c, d, e = h0, h1, h2, h3, h4
		for i = 1, 80 do
			local f, k
			if i <= 20 then
				f = bor(band(b, c), band(bnot(b), d))
				k = 0x5A827999
			elseif i <= 40 then
				f = bxor(bxor(b, c), d)
				k = 0x6ED9EBA1
			elseif i <= 60 then
				f = bor(bor(band(b, c), band(b, d)), band(c, d))
				k = 0x8F1BBCDC
			else
				f = bxor(bxor(b, c), d)
				k = 0xCA62C1D6
			end
			local temp = (rotl(a, 5) + f + e + k + w[i]) % TWO32
			-- RFC 3174 order: e=d; d=c; c=rol(b,30); b=a; a=temp
			e = d
			d = c
			c = rotl(b, 30)
			b = a
			a = temp
		end
		h0 = (h0 + a) % TWO32
		h1 = (h1 + b) % TWO32
		h2 = (h2 + c) % TWO32
		h3 = (h3 + d) % TWO32
		h4 = (h4 + e) % TWO32
	end
	return be32(h0) .. be32(h1) .. be32(h2) .. be32(h3) .. be32(h4)
end

-- ============================ SHA-256 ============================
local sha256_k = {
	0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
	0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
	0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
	0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
	0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
	0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
	0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
	0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
}

function Hash.sha256(msg)
	local h = {
		0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
		0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
	}
	local len = #msg
	local withOne = msg .. "\128"
	local padLen = ((56 - #withOne % 64) + 64) % 64
	local padded = withOne
		.. string.rep("\0", padLen)
		.. be32(math.floor(len * 8 / TWO32) % TWO32)
		.. be32(len * 8 % TWO32)
	for blk = 1, #padded, 64 do
		local w = {}
		for j = 1, 16 do
			local o = blk + (j - 1) * 4
			w[j] = string.byte(padded, o) * 16777216
				+ string.byte(padded, o + 1) * 65536
				+ string.byte(padded, o + 2) * 256
				+ string.byte(padded, o + 3)
		end
		for j = 17, 64 do
			local s0 = bxor(bxor(rotr(w[j - 15], 7), rotr(w[j - 15], 18)), rshift(w[j - 15], 3))
			local s1 = bxor(bxor(rotr(w[j - 2], 17), rotr(w[j - 2], 19)), rshift(w[j - 2], 10))
			w[j] = (w[j - 16] + s0 + w[j - 7] + s1) % TWO32
		end
		local a, b, c, d, e, f, g, hh = h[1], h[2], h[3], h[4], h[5], h[6], h[7], h[8]
		for i = 1, 64 do
			local S1 = bxor(bxor(rotr(e, 6), rotr(e, 11)), rotr(e, 25))
			local ch = bor(band(e, f), band(bnot(e), g))
			local temp1 = (hh + S1 + ch + sha256_k[i] + w[i]) % TWO32
			local S0 = bxor(bxor(rotr(a, 2), rotr(a, 13)), rotr(a, 22))
			local maj = bxor(bxor(band(a, b), band(a, c)), band(b, c))
			local temp2 = (S0 + maj) % TWO32
			hh = g
			g = f
			f = e
			e = (d + temp1) % TWO32
			d = c
			c = b
			b = a
			a = (temp1 + temp2) % TWO32
		end
		h[1] = (h[1] + a) % TWO32
		h[2] = (h[2] + b) % TWO32
		h[3] = (h[3] + c) % TWO32
		h[4] = (h[4] + d) % TWO32
		h[5] = (h[5] + e) % TWO32
		h[6] = (h[6] + f) % TWO32
		h[7] = (h[7] + g) % TWO32
		h[8] = (h[8] + hh) % TWO32
	end
	local out = {}
	for i = 1, 8 do
		out[i] = be32(h[i])
	end
	return table.concat(out)
end

-- ============================ Blake2b ============================
-- 64-bit lanes as (hi, lo) pairs of 32-bit words to keep arithmetic exact.
local blake2b_iv = {
	{ 0x6A09E667, 0xF3BCC908 }, { 0xBB67AE85, 0x84CAA73B },
	{ 0x3C6EF372, 0xFE94F82B }, { 0xA54FF53A, 0x5F1D36F1 },
	{ 0x510E527F, 0xADE682D1 }, { 0x9B05688C, 0x2B3E6C1F },
	{ 0x1F83D9AB, 0xFB41BD6B }, { 0x5BE0CD19, 0x137E2179 },
}
local blake2b_sigma = {
	{ 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15 },
	{ 14, 10, 4, 8, 9, 15, 13, 6, 11, 12, 5, 7, 3, 10, 2, 13 },
	{ 11, 8, 12, 0, 5, 2, 15, 13, 10, 14, 3, 6, 7, 1, 9, 4 },
	{ 7, 9, 3, 1, 13, 12, 11, 14, 2, 6, 5, 10, 4, 0, 15, 8 },
	{ 9, 0, 5, 7, 2, 4, 10, 15, 14, 1, 11, 12, 6, 8, 3, 13 },
	{ 2, 12, 6, 10, 0, 11, 8, 3, 4, 13, 7, 5, 15, 14, 1, 9 },
	{ 12, 5, 1, 15, 14, 13, 4, 10, 0, 7, 6, 3, 9, 2, 8, 11 },
	{ 13, 11, 7, 14, 12, 1, 3, 9, 5, 0, 15, 4, 8, 6, 2, 10 },
	{ 6, 15, 14, 9, 11, 3, 0, 8, 12, 2, 13, 7, 1, 4, 10, 5 },
	{ 10, 2, 8, 4, 7, 6, 1, 5, 15, 11, 9, 14, 3, 12, 13, 0 },
}

local function pair(n)
	-- split a < 2^53 number into {hi, lo} 32-bit words
	local lo = n % TWO32
	local hi = (n - lo) / TWO32
	return { hi % TWO32, lo }
end

local function join(p)
	return p[1] * TWO32 + p[2]
end

local function add64(p, q)
	local lo = p[2] + q[2]
	local carry = lo >= TWO32 and 1 or 0
	lo = lo % TWO32
	local hi = (p[1] + q[1] + carry) % TWO32
	return { hi, lo }
end

local function xor64(p, q)
	return { bxor(p[1], q[1]), bxor(p[2], q[2]) }
end

local function rotr64(p, n)
	if n == 0 then
		return { p[1], p[2] }
	end
	local n32 = n % 64
	if n32 == 0 then
		return { p[1], p[2] }
	end
	if n32 == 32 then
		return { p[2], p[1] }
	end
	if n32 < 32 then
		-- (hi:lo) >> n : parts
		local lo_new = bor(rshift(p[2], n32), lshift(p[1], 32 - n32))
		local hi_new = bor(rshift(p[1], n32), lshift(p[2], 32 - n32))
		return { hi_new % TWO32, lo_new % TWO32 }
	else
		local m = 64 - n32
		local lo_new = bor(rshift(p[1], m), lshift(p[2], 32 - m))
		local hi_new = bor(rshift(p[2], m), lshift(p[1], 32 - m))
		return { hi_new % TWO32, lo_new % TWO32 }
	end
end

function Hash.blake2b(msg, digestLen)
	digestLen = digestLen or 32
	local h = {}
	for i = 1, 8 do
		h[i] = { blake2b_iv[i][1], blake2b_iv[i][2] }
	end
	-- parameter block: h[1] ^= 0x01010000 ^ outlen ^ keylen(0)
	h[1] = xor64(h[1], { 0, bit32.bxor(0x01010000, digestLen) })

	local data = msg
	local padded
	if #data == 0 then
		padded = string.rep("\0", 128)
	elseif #data % 128 == 0 then
		padded = data .. string.rep("\0", 128)
	else
		padded = data .. string.rep("\0", 128 - #data % 128)
	end
	local nblocks = #padded / 128

	local function g(v, a, b, c, d, x, y)
		v[a + 1] = add64(v[a + 1], add64(v[b + 1], x))
		v[d + 1] = rotr64(xor64(v[d + 1], v[a + 1]), 32)
		v[c + 1] = add64(v[c + 1], v[d + 1])
		v[b + 1] = rotr64(xor64(v[b + 1], v[c + 1]), 24)
		v[a + 1] = add64(v[a + 1], add64(v[b + 1], y))
		v[d + 1] = rotr64(xor64(v[d + 1], v[a + 1]), 16)
		v[c + 1] = add64(v[c + 1], v[d + 1])
		v[b + 1] = rotr64(xor64(v[b + 1], v[c + 1]), 63)
	end

	for block = 1, nblocks do
		local m = {}
		for i = 1, 16 do
			local o = (block - 1) * 128 + (i - 1) * 8
			local lo = string.byte(padded, o + 5)
				+ string.byte(padded, o + 6) * 256
				+ string.byte(padded, o + 7) * 65536
				+ string.byte(padded, o + 8) * 16777216
			local hi = string.byte(padded, o + 1)
				+ string.byte(padded, o + 2) * 256
				+ string.byte(padded, o + 3) * 65536
				+ string.byte(padded, o + 4) * 16777216
			m[i] = { hi, lo }
		end
		local v = {}
		for i = 1, 8 do
			v[i] = { h[i][1], h[i][2] }
			v[8 + i] = { blake2b_iv[i][1], blake2b_iv[i][2] }
		end
		-- counter: bytes so far (128 per block)
		local counterBytes = 128 * (block - 1)
		v[13] = xor64(v[13], pair(counterBytes))
		if block == nblocks then
			v[15] = xor64(v[15], { 0xFFFFFFFF, 0xFFFFFFFF })
		end
		for round = 1, 12 do
			local s = blake2b_sigma[(round - 1) % 10 + 1]
			g(v, 0, 4, 8, 12, m[s[1] + 1], m[s[2] + 1])
			g(v, 1, 5, 9, 13, m[s[3] + 1], m[s[4] + 1])
			g(v, 2, 6, 10, 14, m[s[5] + 1], m[s[6] + 1])
			g(v, 3, 7, 11, 15, m[s[7] + 1], m[s[8] + 1])
			g(v, 0, 5, 10, 15, m[s[9] + 1], m[s[10] + 1])
			g(v, 1, 6, 11, 12, m[s[11] + 1], m[s[12] + 1])
			g(v, 2, 7, 8, 13, m[s[13] + 1], m[s[14] + 1])
			g(v, 3, 4, 9, 14, m[s[15] + 1], m[s[16] + 1])
		end
		for i = 1, 8 do
			h[i] = xor64(xor64(h[i], v[i]), v[8 + i])
		end
	end
	local out = {}
	for i = 1, digestLen / 8 do
		local w = h[i]
		out[i] = string.char(
			w[2] % 256,
			math.floor(w[2] / 256) % 256,
			math.floor(w[2] / 65536) % 256,
			math.floor(w[2] / 16777216) % 256,
			w[1] % 256,
			math.floor(w[1] / 256) % 256,
			math.floor(w[1] / 65536) % 256,
			math.floor(w[1] / 16777216) % 256
		)
	end
	return table.concat(out)
end

-- ============================ Blake-3 ============================
local blake3_iv = {
	0x6A09E667, 0xBB67AE85, 0x3C6EF372, 0xA54FF53A,
	0x510E527F, 0x9B05688C, 0x1F83D9AB, 0x5BE0CD19,
}
local blake3_msg_perm = {
	{ 2, 6, 3, 10, 7, 0, 4, 13, 1, 11, 12, 5, 9, 14, 15, 8 },
	{ 3, 4, 10, 12, 13, 2, 7, 14, 6, 5, 9, 0, 11, 8, 15, 1 },
	{ 10, 7, 12, 9, 14, 3, 13, 11, 4, 15, 8, 6, 5, 1, 0, 2 },
	{ 12, 13, 9, 11, 15, 10, 14, 8, 7, 2, 5, 3, 0, 6, 4, 1 },
	{ 9, 14, 15, 7, 8, 12, 4, 10, 13, 6, 2, 1, 3, 0, 11, 5 },
	{ 14, 11, 8, 15, 5, 9, 10, 6, 12, 0, 3, 13, 1, 4, 2, 7 },
	{ 11, 15, 5, 14, 6, 8, 12, 4, 10, 3, 2, 13, 0, 1, 7, 9 },
}

function Hash.blake3(msg, digestLen)
	digestLen = digestLen or 32
	local len = #msg
	local padded
	if len == 0 then
		padded = string.rep("\0", 64)
	elseif len % 64 == 0 then
		padded = msg .. string.rep("\0", 64)
	else
		padded = msg .. string.rep("\0", 64 - len % 64)
	end
	local nchunks = #padded / 64

	local cv = { table.unpack(blake3_iv) }
	local outWords = {}

	local function round_fn(state, m, s)
		local function g(a, b, c, d, mx, my)
			state[a + 1] = (state[a + 1] + state[b + 1] + mx) % TWO32
			state[d + 1] = rotr(bxor(state[d + 1], state[a + 1]), 16)
			state[c + 1] = (state[c + 1] + state[d + 1]) % TWO32
			state[b + 1] = rotr(bxor(state[b + 1], state[c + 1]), 12)
			state[a + 1] = (state[a + 1] + state[b + 1] + my) % TWO32
			state[d + 1] = rotr(bxor(state[d + 1], state[a + 1]), 8)
			state[c + 1] = (state[c + 1] + state[d + 1]) % TWO32
			state[b + 1] = rotr(bxor(state[b + 1], state[c + 1]), 7)
		end
		g(0, 4, 8, 12, m[s[1] + 1], m[s[2] + 1])
		g(1, 5, 9, 13, m[s[3] + 1], m[s[4] + 1])
		g(2, 6, 10, 14, m[s[5] + 1], m[s[6] + 1])
		g(3, 7, 11, 15, m[s[7] + 1], m[s[8] + 1])
		g(0, 5, 10, 15, m[s[9] + 1], m[s[10] + 1])
		g(1, 6, 11, 12, m[s[11] + 1], m[s[12] + 1])
		g(2, 7, 8, 13, m[s[13] + 1], m[s[14] + 1])
		g(3, 4, 9, 14, m[s[15] + 1], m[s[16] + 1])
	end

	for c = 1, nchunks do
		local m = {}
		for i = 1, 16 do
			local o = (c - 1) * 64 + (i - 1) * 4
			m[i] = string.byte(padded, o + 1) * 16777216
				+ string.byte(padded, o + 2) * 65536
				+ string.byte(padded, o + 3) * 256
				+ string.byte(padded, o + 4)
		end
		local isLast = c == nchunks
		local state = { table.unpack(cv) }
		local blockLen = 64
		if isLast and len % 64 ~= 0 then
			blockLen = len % 64
		elseif isLast and len % 64 == 0 and len > 0 then
			-- full final chunk: this chunk is full
			blockLen = 64
		end
		local startFlag = c == 1
		-- flags: START=1 (first chunk), CHUNK_END=2, PARENT=4, ROOT=8
		local flags = 0
		if startFlag then
			flags = flags + 1
		end
		if isLast then
			flags = flags + 2 + 8 -- CHUNK_END | ROOT
		end
		state[9], state[10], state[11] = 0, 0, 0
		state[12] = 0
		state[13] = blockLen
		state[14] = flags
		state[15] = 0
		state[16] = 0
		local sched = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15 }
		for r = 1, 7 do
			round_fn(state, m, sched)
			local perm = blake3_msg_perm[r]
			local newm = {}
			for i = 1, 16 do
				newm[i] = m[perm[i] + 1]
			end
			m = newm
		end
		for i = 1, 8 do
			state[i] = bxor(state[i], state[i + 8])
			state[8 + i] = bxor(state[8 + i], cv[i])
		end
		cv = { table.unpack(state, 1, 8) }
	end

	-- output: little-endian words from the final cv
	local out = {}
	local words = digestLen / 4
	for i = 1, words do
		local idx = ((i - 1) % 8) + 1
		local w = cv[idx]
		out[i] = string.char(
			w % 256,
			math.floor(w / 256) % 256,
			math.floor(w / 65536) % 256,
			math.floor(w / 16777216) % 256
		)
	end
	return table.concat(out)
end

return Hash
