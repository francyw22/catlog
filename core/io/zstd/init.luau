-- Pure-Luau Zstandard (RFC 8878) decoder and encoder.
--
-- Lune 0.8.9 ships @lune/serde without zstd, so EncodingService:*Buffer with
-- Enum.CompressionAlgorithm.Zstd had no backend. The decoder handles real
-- frames: raw / RLE / compressed blocks, Huffman literals in 1 or 4 streams,
-- FSE, predefined or repeated sequence tables, repeat offsets, content
-- checksums (skipped, not verified), skippable frames and concatenated
-- frames. The encoder emits valid frames made of raw and RLE blocks.
-- Decoded output is bounded by MAX_OUTPUT to stop expansion bombs.
--
-- Errors are raised with level 0: the message reaches the script and must
-- not carry the host path of this file.

local buffer = buffer
local byte, sub, rep, schar = string.byte, string.sub, string.rep, string.char
local band, rshift = bit32.band, bit32.rshift
local floor = math.floor
local tcreate, tunpack = table.create, table.unpack

local M = {}

local MAX_OUTPUT = 64 * 1024 * 1024
local MAX_WINDOW = 64 * 1024 * 1024
local BLOCK_MAX = 128 * 1024
local HUF_LOG_MAX = 12
local LL_LOG_MAX, OF_LOG_MAX, ML_LOG_MAX = 9, 8, 9
local MAX_LL, MAX_OF, MAX_ML = 35, 31, 52

local function fail(msg)
	error("zstd: " .. msg, 0)
end

local P2 = {}
for i = 0, 48 do
	P2[i] = 2 ^ i
end

-- floor(log2(x)) for x >= 1
local function highbit(x)
	local n = 0
	while x >= 65536 do
		x = floor(x / 65536)
		n += 16
	end
	while x >= 256 do
		x = floor(x / 256)
		n += 8
	end
	while x >= 16 do
		x = floor(x / 16)
		n += 4
	end
	while x >= 2 do
		x = floor(x / 2)
		n += 1
	end
	return n
end

local function le16(s, i)
	return byte(s, i) + byte(s, i + 1) * 256
end
local function le32(s, i)
	return byte(s, i) + byte(s, i + 1) * 256 + byte(s, i + 2) * 65536 + byte(s, i + 3) * 16777216
end
local function le64(s, i)
	return le32(s, i) + le32(s, i + 4) * 4294967296
end

-- bits [pos, pos + n) of a little-endian field already read as a number
local function field(v, pos, n)
	return floor(v / P2[pos]) % P2[n]
end

-- ---------------------------------------------------------------------------
-- Bit reader: MSB-first, consumed backwards from the last byte of a stream.
-- The last byte holds the end marker (its highest set bit). The stream is
-- padded with zeros on both sides so the 5-byte look-ahead window and the
-- reads that deliberately run past the start resolve without bounds checks.
-- ---------------------------------------------------------------------------
local Reader = {}
Reader.__index = Reader
local PAD8 = rep("\0", 8)

local function reader_new(data, start, size)
	if size < 1 then
		fail("empty bitstream")
	end
	local last = byte(data, start + size - 1)
	if not last or last == 0 then
		fail("bitstream has no end marker")
	end
	return setmetatable({
		data = PAD8 .. sub(data, start, start + size - 1) .. PAD8,
		n = size,
		i = 8 - highbit(last),
	}, Reader)
end

-- Next k bits (1..32). Position i is counted from the first bit of the
-- stream; the byte holding bit i sits at padded index n + 8 - (i >> 3), and
-- bit i is the (7 - i%8)-th bit of that byte, which heads the window.
function Reader:read(k)
	if k == 0 then
		return 0
	end
	local i = self.i
	local j = self.n + 8 - rshift(i, 3)
	local b4, b3, b2, b1, b0 = byte(self.data, j, j + 4)
	local acc = (((b4 * 256 + b3) * 256 + b2) * 256 + b1) * 256 + b0
	local v = floor(acc / P2[40 - band(i, 7) - k]) % P2[k]
	i += k
	if i > 8 * self.n then
		fail("bitstream overrun")
	end
	self.i = i
	return v
end

function Reader:done()
	return self.i == 8 * self.n
end

-- LSB-first bit field at bit offset p from byte s (used by FSE table
-- descriptions, which are read forward). Only the requested bits matter, so
-- the window may run into whatever follows the table.
local function lsb(data, s, p, n)
	local i = s + rshift(p, 3)
	local l0, l1, l2, l3, l4 = byte(data, i, i + 4)
	local v = l0 + l1 * 256 + l2 * 65536 + l3 * 16777216 + l4 * 4294967296
	return floor(v / P2[band(p, 7)]) % P2[n]
end

-- ---------------------------------------------------------------------------
-- FSE
-- ---------------------------------------------------------------------------
-- Builds the decoding table of a normalized distribution (counters indexed
-- from 0; -1 marks a "less than one" symbol). sym/nb/nxt are indexed from 1
-- by state + 1: symbol, bits to read for the next state, state baseline.
local function build_fse(norm, max_sym, log)
	local size = P2[log]
	local high = size - 1
	local spread, nexts = tcreate(size), tcreate(max_sym + 1)
	for s = 0, max_sym do
		local c = norm[s]
		if c == -1 then
			if high < 0 then
				fail("invalid FSE distribution")
			end
			spread[high] = s
			high -= 1
			nexts[s] = 1
		else
			nexts[s] = c or 0
		end
	end
	local step = (size // 2) + (size // 8) + 3
	local mask = size - 1
	local pos = 0
	for s = 0, max_sym do
		local c = norm[s]
		if c and c > 0 then
			for _ = 1, c do
				spread[pos] = s
				pos = band(pos + step, mask)
				while pos > high do
					pos = band(pos + step, mask)
				end
			end
		end
	end
	if pos ~= 0 then
		fail("invalid FSE distribution")
	end
	local sym, nb, nxt = tcreate(size), tcreate(size), tcreate(size)
	for u = 0, size - 1 do
		local s = spread[u]
		if s == nil then
			fail("invalid FSE distribution")
		end
		local nx = nexts[s]
		nexts[s] = nx + 1
		local b = log - highbit(nx)
		sym[u + 1] = s
		nb[u + 1] = b
		nxt[u + 1] = nx * P2[b] - size
	end
	return { log = log, sym = sym, nb = nb, nxt = nxt }
end

local function rle_table(s)
	return { log = 0, sym = { s }, nb = { 0 }, nxt = { 0 } }
end

-- Reads a normalized counter table description. Returns the counters
-- (indexed from 0), the highest symbol, the accuracy log and the bytes used.
local function read_ncount(data, s, max_sym, max_log)
	local p = 4
	local log = lsb(data, s, 0, 4) + 5
	if log > max_log then
		fail("FSE accuracy log too large")
	end
	local size = P2[log]
	local remaining = size + 1
	local threshold = size
	local nb_bits = log + 1
	local norm = {}
	local charnum = 0
	local previous0 = false
	while remaining > 1 and charnum <= max_sym do
		if previous0 then
			local repeats = 0
			while lsb(data, s, p, 2) == 3 do
				repeats += 1
				p += 2
			end
			charnum += 3 * repeats + lsb(data, s, p, 2)
			p += 2
			if charnum >= max_sym + 1 then
				break
			end
		end
		local max = 2 * threshold - 1 - remaining
		local low = lsb(data, s, p, nb_bits - 1)
		local count
		if low < max then
			count = low
			p += nb_bits - 1
		else
			count = lsb(data, s, p, nb_bits)
			p += nb_bits
			if count >= threshold then
				count -= max
			end
		end
		count -= 1
		if count >= 0 then
			remaining -= count
		else
			remaining -= 1
		end
		norm[charnum] = count
		charnum += 1
		previous0 = count == 0
		if remaining < threshold then
			if remaining <= 1 then
				break
			end
			nb_bits = highbit(remaining) + 1
			threshold = P2[nb_bits - 1]
		end
		if charnum >= max_sym + 1 then
			break
		end
	end
	if remaining ~= 1 then
		fail("corrupted FSE distribution")
	end
	if charnum > max_sym + 1 then
		fail("FSE distribution has too many symbols")
	end
	return norm, charnum - 1, log, rshift(p + 7, 3)
end

-- ---------------------------------------------------------------------------
-- Huffman
-- ---------------------------------------------------------------------------
-- Reads a Huffman tree description. Returns the decoding table (indexed by
-- the top log bits of the stream plus one) and the bytes it used.
local function read_huffman(data, s, size)
	local hdr = byte(data, s)
	if not hdr then
		fail("truncated Huffman tree")
	end
	local weights, n, used = {}, 0, 0
	if hdr >= 128 then
		-- direct representation: 4-bit weights, two per byte
		n = hdr - 127
		local nbytes = (n + 1) // 2
		if 1 + nbytes > size then
			fail("truncated Huffman weights")
		end
		for i = 0, n - 1 do
			local b = byte(data, s + 1 + (i // 2))
			weights[i + 1] = (i % 2 == 0) and rshift(b, 4) or band(b, 15)
		end
		used = 1 + nbytes
	else
		-- FSE-compressed weights: two states sharing one table take turns,
		-- and the stream ends when an update would need more bits than remain
		if 1 + hdr > size then
			fail("truncated Huffman weights")
		end
		local norm, maxsv, log, hb = read_ncount(data, s + 1, 255, 6)
		local fse = build_fse(norm, maxsv, log)
		local ssize = hdr - hb
		if ssize < 1 then
			fail("corrupted Huffman weights")
		end
		local r = reader_new(data, s + 1 + hb, ssize)
		local limit = 8 * r.n
		local st1, st2 = r:read(log), r:read(log)
		local fsym, fnb, fnxt = fse.sym, fse.nb, fse.nxt
		local function push(st)
			if n >= 255 then
				fail("too many Huffman weights")
			end
			n += 1
			weights[n] = fsym[st + 1]
		end
		while true do
			push(st1)
			local b = fnb[st1 + 1]
			if r.i + b > limit then
				push(st2)
				break
			end
			st1 = fnxt[st1 + 1] + r:read(b)
			push(st2)
			b = fnb[st2 + 1]
			if r.i + b > limit then
				push(st1)
				break
			end
			st2 = fnxt[st2 + 1] + r:read(b)
		end
		used = 1 + hdr
	end

	local rank = {}
	local total = 0
	for i = 1, n do
		local w = weights[i]
		if w > HUF_LOG_MAX then
			fail("Huffman weight too large")
		end
		rank[w] = (rank[w] or 0) + 1
		total += P2[w] // 2
	end
	if total == 0 then
		fail("invalid Huffman tree")
	end
	local log = highbit(total) + 1
	if log > HUF_LOG_MAX then
		fail("Huffman table log too large")
	end
	-- the last weight completes the total to the next power of two
	local rest = P2[log] - total
	if rest <= 0 or P2[highbit(rest)] ~= rest then
		fail("invalid Huffman tree")
	end
	local last_w = highbit(rest) + 1
	weights[n + 1] = last_w
	rank[last_w] = (rank[last_w] or 0) + 1
	if (rank[1] or 0) < 2 or band(rank[1], 1) ~= 0 then
		fail("invalid Huffman tree")
	end
	-- shortest codes first: ascending weight, then ascending symbol; each
	-- weight w fills 2^(w-1) entries read with log + 1 - w bits
	local nsym = n + 1
	local tsize = P2[log]
	local sym, bits = tcreate(tsize), tcreate(tsize)
	local pos = 0
	for w = 1, log do
		local len = P2[w - 1]
		local nb = log + 1 - w
		for sidx = 0, nsym - 1 do
			if weights[sidx + 1] == w then
				for _ = 1, len do
					pos += 1
					sym[pos] = sidx
					bits[pos] = nb
				end
			end
		end
	end
	if pos ~= tsize then
		fail("invalid Huffman tree")
	end
	return { log = log, sym = sym, bits = bits }, used
end

-- Decodes exactly `count` symbols from one Huffman bitstream. The 5-byte
-- window is re-read only when the position moves to another byte.
local function decode_huffman_stream(data, start, size, huf, dst, dstpos, count)
	local r = reader_new(data, start, size)
	local sym, bits, k = huf.sym, huf.bits, huf.log
	local padded, n = r.data, r.n
	local limit = 8 * n
	local i, j, acc = r.i, -1, 0
	for o = 0, count - 1 do
		local nj = n + 8 - rshift(i, 3)
		if nj ~= j then
			j = nj
			local b4, b3, b2, b1, b0 = byte(padded, j, j + 4)
			acc = (((b4 * 256 + b3) * 256 + b2) * 256 + b1) * 256 + b0
		end
		local e = floor(acc / P2[40 - band(i, 7) - k]) % P2[k] + 1
		i += bits[e]
		if i > limit then
			fail("Huffman stream overrun")
		end
		buffer.writeu8(dst, dstpos + o, sym[e])
	end
	if i ~= limit then
		fail("Huffman stream not fully consumed")
	end
end

-- ---------------------------------------------------------------------------
-- Literals section
-- ---------------------------------------------------------------------------
-- Returns the literal buffer, its size and the bytes the section used. The
-- Huffman table in `state` is replaced when the section carries a new one.
local function decode_literals(data, s, size, state)
	local b0 = byte(data, s)
	if not b0 then
		fail("truncated literals section")
	end
	local ltype = band(b0, 3)
	local sf = band(rshift(b0, 2), 3)
	local regen, used
	if ltype < 2 then
		-- raw / RLE: Size_Format 00 or 10 is a 1-bit format with a 5-bit size
		if band(sf, 1) == 0 then
			regen, used = rshift(b0, 3), 1
		elseif sf == 1 then
			regen, used = rshift(le16(data, s), 4), 2
		else
			regen, used = rshift(le32(data, s), 4) % P2[20], 3
		end
		local content = ltype == 0 and regen or 1
		if used + content > size then
			fail("truncated literals section")
		end
		if regen > BLOCK_MAX then
			fail("literals section too large")
		end
		local lit = buffer.create(regen)
		if ltype == 0 then
			buffer.writestring(lit, 0, sub(data, s + used, s + used + regen - 1))
		else
			buffer.writestring(lit, 0, rep(sub(data, s + used, s + used), regen))
		end
		return lit, regen, used + content
	end

	-- compressed / treeless: header 3, 4 or 5 bytes, sizes 10, 14 or 18 bits
	local comp, streams
	local v = le32(data, s) + (byte(data, s + 4) or 0) * 4294967296
	if sf < 2 then
		regen, comp, used, streams = field(v, 4, 10), field(v, 14, 10), 3, (sf == 0) and 1 or 4
	elseif sf == 2 then
		regen, comp, used, streams = field(v, 4, 14), field(v, 18, 14), 4, 4
	else
		regen, comp, used, streams = field(v, 4, 18), field(v, 22, 18), 5, 4
	end
	if used + comp > size or regen > BLOCK_MAX then
		fail("corrupted literals section")
	end
	local huf, hused = state.huf, 0
	if ltype == 2 then
		huf, hused = read_huffman(data, s + used, comp)
		state.huf = huf
	elseif not huf then
		fail("treeless literals without a previous Huffman tree")
	end
	local lit = buffer.create(regen)
	local cs = s + used + hused
	local csize = comp - hused
	if streams == 1 then
		decode_huffman_stream(data, cs, csize, huf, lit, 0, regen)
	else
		-- 4 streams: sizes of the first three come from a 6-byte jump table
		if csize < 10 or regen < 6 then
			fail("corrupted literals section")
		end
		local l1, l2, l3 = le16(data, cs), le16(data, cs + 2), le16(data, cs + 4)
		local l4 = csize - 6 - l1 - l2 - l3
		local seg = (regen + 3) // 4
		if l1 < 1 or l2 < 1 or l3 < 1 or l4 < 1 or seg * 3 > regen then
			fail("corrupted literals section")
		end
		decode_huffman_stream(data, cs + 6, l1, huf, lit, 0, seg)
		decode_huffman_stream(data, cs + 6 + l1, l2, huf, lit, seg, seg)
		decode_huffman_stream(data, cs + 6 + l1 + l2, l3, huf, lit, 2 * seg, seg)
		decode_huffman_stream(data, cs + 6 + l1 + l2 + l3, l4, huf, lit, 3 * seg, regen - 3 * seg)
	end
	return lit, regen, used + comp
end

-- ---------------------------------------------------------------------------
-- Sequences
-- ---------------------------------------------------------------------------
local LL_defaultNorm = {
	4, 3, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 1, 1, 1, 2, 2, 2, 2, 2, 2, 2, 2, 2, 3, 2, 1, 1, 1, 1, 1,
	-1, -1, -1, -1,
}
local ML_defaultNorm = {
	1, 4, 3, 2, 2, 2, 2, 2, 2, 1, 1, 1, 1, 1, 1, 1,
	1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
	1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
	-1, -1, -1, -1, -1, -1, -1,
}
local OF_defaultNorm = {
	1, 1, 1, 1, 1, 1, 2, 2, 2, 1, 1, 1, 1, 1, 1, 1,
	1, 1, 1, 1, 1, 1, 1, 1, -1, -1, -1, -1, -1,
}
-- Predefined tables (built once; build_fse counts symbols from 0)
local function zero_based(t)
	local out = {}
	for i = 1, #t do
		out[i - 1] = t[i]
	end
	return out
end
local PREDEF_LL = build_fse(zero_based(LL_defaultNorm), 35, 6)
local PREDEF_OF = build_fse(zero_based(OF_defaultNorm), 28, 5)
local PREDEF_ML = build_fse(zero_based(ML_defaultNorm), 52, 6)
local LL_base = {
	0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 18, 20, 22, 24, 28, 32, 40, 48, 64,
	128, 256, 512, 1024, 2048, 4096, 8192, 16384, 32768, 65536,
}
local LL_bits = {
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 3, 3, 4, 6, 7, 8, 9, 10, 11, 12,
	13, 14, 15, 16,
}
local ML_base = {
	3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28,
	29, 30, 31, 32, 33, 34, 35, 37, 39, 41, 43, 47, 51, 59, 67, 83, 99, 131, 259, 515, 1027, 2051,
	4099, 8195, 16387, 32771, 65539,
}
local ML_bits = {
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1,
	1, 1, 2, 2, 3, 3, 4, 4, 5, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16,
}

local function ensure_capacity(ob, len)
	local cap = buffer.len(ob.b)
	if len <= cap then
		return
	end
	if len > MAX_OUTPUT then
		fail("decompressed output exceeds the limit")
	end
	local newcap = cap * 2
	while newcap < len do
		newcap *= 2
	end
	if newcap > MAX_OUTPUT then
		newcap = MAX_OUTPUT
	end
	local nb = buffer.create(newcap)
	buffer.copy(nb, 0, ob.b, 0, ob.len)
	ob.b = nb
end

-- Decodes the sequences section and appends literals and matches to the
-- frame output `ob` ({b = buffer, len = n}). Matches may only reach back to
-- `state.base`, where the current frame starts in the shared output.
local function decode_sequences(data, s, size, lit, litn, ob, state)
	local p = s
	local nb_seq = byte(data, p) or fail("truncated sequences section")
	p += 1
	local olen = ob.len
	if nb_seq == 0 then
		-- literals only; the repeat tables stay untouched
		if litn > 0 then
			ensure_capacity(ob, olen + litn)
			buffer.writestring(ob.b, olen, buffer.readstring(lit, 0, litn))
			ob.len = olen + litn
		end
		return
	end
	if nb_seq >= 128 then
		if nb_seq == 255 then
			nb_seq = (byte(data, p + 1) or fail("truncated sequences section")) * 256
				+ (byte(data, p) or fail("truncated sequences section")) + 0x7F00
			p += 2
		else
			nb_seq = (nb_seq - 128) * 256 + (byte(data, p) or fail("truncated sequences section"))
			p += 1
		end
	end
	local modes = byte(data, p) or fail("truncated sequences section")
	p += 1
	if band(modes, 3) ~= 0 then
		fail("reserved sequence compression mode")
	end
	local prev = state.tabs
	local tabs = {}
	local function table(mode, kind, predef, default_max, default_log)
		if mode == 0 then
			return predef
		elseif mode == 1 then
			local c = byte(data, p) or fail("truncated sequences section")
			p += 1
			if c > default_max then
				fail("RLE sequence symbol out of range")
			end
			return rle_table(c)
		elseif mode == 2 then
			local norm, maxsv, log, hb = read_ncount(data, p, default_max, default_log)
			p += hb
			return build_fse(norm, maxsv, log)
		end
		local t = prev and prev[kind]
		if not t then
			fail("repeated sequence table without a previous one")
		end
		return t
	end
	tabs.LL = table(rshift(modes, 6), "LL", PREDEF_LL, MAX_LL, LL_LOG_MAX)
	tabs.OF = table(band(rshift(modes, 4), 3), "OF", PREDEF_OF, MAX_OF, OF_LOG_MAX)
	tabs.ML = table(band(rshift(modes, 2), 3), "ML", PREDEF_ML, MAX_ML, ML_LOG_MAX)
	state.tabs = tabs
	local tLL, tOF, tML = tabs.LL, tabs.OF, tabs.ML

	local bs = size - (p - s)
	if bs < 1 then
		fail("missing sequence bitstream")
	end
	local r = reader_new(data, p, bs)
	local st_ll = r:read(tLL.log)
	local st_of = r:read(tOF.log)
	local st_ml = r:read(tML.log)
	local rep1, rep2, rep3 = state.rep1, state.rep2, state.rep3
	local base = state.base
	local litpos = 0
	local ll_sym, ll_nb, ll_nxt = tLL.sym, tLL.nb, tLL.nxt
	local of_sym, of_nb, of_nxt = tOF.sym, tOF.nb, tOF.nxt
	local ml_sym, ml_nb, ml_nxt = tML.sym, tML.nb, tML.nxt
	for n = 1, nb_seq do
		local i_ll, i_of, i_ml = st_ll + 1, st_of + 1, st_ml + 1
		local ll_code, of_code, ml_code = ll_sym[i_ll], of_sym[i_of], ml_sym[i_ml]
		if ll_code > MAX_LL or of_code > MAX_OF or ml_code > MAX_ML then
			fail("sequence code out of range")
		end
		-- offset extra bits first, then match length, then literals length
		local offset
		if of_code > 1 then
			offset = P2[of_code] - 3 + r:read(of_code)
			rep3, rep2, rep1 = rep2, rep1, offset
		else
			-- offset values 1-3 name a repeat offset; shifted by one when
			-- the sequence has no literals, value 3 then means rep1 - 1
			local v = of_code == 1 and (2 + r:read(1)) or 1
			local idx = ll_code == 0 and v + 1 or v
			if idx == 2 then
				offset = rep2
				rep2, rep1 = rep1, offset
			elseif idx == 3 then
				offset = rep3
				rep3, rep2, rep1 = rep2, rep1, offset
			elseif idx == 4 then
				offset = rep1 - 1
				rep3, rep2, rep1 = rep2, rep1, offset
			else
				offset = rep1
			end
		end
		local mb = ML_bits[ml_code + 1]
		local ml = ML_base[ml_code + 1] + (mb > 0 and r:read(mb) or 0)
		local lb = LL_bits[ll_code + 1]
		local ll = LL_base[ll_code + 1] + (lb > 0 and r:read(lb) or 0)
		-- the last sequence leaves the states alone: no update bits follow
		if n < nb_seq then
			local b = ll_nb[i_ll]
			st_ll = ll_nxt[i_ll]
			if b > 0 then
				st_ll += r:read(b)
			end
			b = ml_nb[i_ml]
			st_ml = ml_nxt[i_ml]
			if b > 0 then
				st_ml += r:read(b)
			end
			b = of_nb[i_of]
			st_of = of_nxt[i_of]
			if b > 0 then
				st_of += r:read(b)
			end
		end

		if ll > 0 then
			if litpos + ll > litn then
				fail("sequences need more literals than the block holds")
			end
			ensure_capacity(ob, olen + ll)
			buffer.writestring(ob.b, olen, buffer.readstring(lit, litpos, ll))
			litpos += ll
			olen += ll
		end
		if offset < 1 or offset > olen - base then
			fail("match offset beyond the decoded output")
		end
		ensure_capacity(ob, olen + ml)
		local from = olen - offset
		if offset >= ml then
			buffer.writestring(ob.b, olen, buffer.readstring(ob.b, from, ml))
		else
			-- overlapping match: the bytes behind the output repeat
			local pattern = buffer.readstring(ob.b, from, offset)
			buffer.writestring(ob.b, olen, sub(rep(pattern, ml // offset + 1), 1, ml))
		end
		olen += ml
	end
	if not r:done() then
		fail("sequence bitstream not fully consumed")
	end
	if litpos < litn then
		ensure_capacity(ob, olen + litn - litpos)
		buffer.writestring(ob.b, olen, buffer.readstring(lit, litpos, litn - litpos))
		olen += litn - litpos
	end
	state.rep1, state.rep2, state.rep3 = rep1, rep2, rep3
	ob.len = olen
end

-- ---------------------------------------------------------------------------
-- Frames
-- ---------------------------------------------------------------------------
local MAGIC = schar(0x28, 0xB5, 0x2F, 0xFD)

local function is_skippable(data, s)
	local b0, b1, b2, b3 = byte(data, s, s + 3)
	return b0 ~= nil and b0 >= 0x50 and b0 <= 0x5F and b1 == 0x2A and b2 == 0x4D and b3 == 0x18
end

-- Parses the frame header at s. Returns the position after it, the stated
-- content size (nil when absent), the checksum flag and the block size limit.
local function frame_header(data, s, e)
	local fhd = byte(data, s + 4)
	if not fhd then
		fail("truncated frame header")
	end
	if band(fhd, 0x08) ~= 0 then
		fail("reserved frame header bit set")
	end
	local fcs_flag = rshift(fhd, 6)
	local single = band(rshift(fhd, 5), 1)
	local checksum = band(rshift(fhd, 2), 1)
	if band(fhd, 3) ~= 0 then
		fail("dictionary-compressed frames are not supported")
	end
	local p = s + 5
	local window
	if single == 1 then
		window = nil -- a single segment: the window is the content size
	else
		local wd = byte(data, p) or fail("truncated frame header")
		p += 1
		local base = P2[10 + rshift(wd, 3)]
		window = base + (base // 8) * band(wd, 7)
		if window > MAX_WINDOW then
			fail("window size exceeds the limit")
		end
	end
	local fcs
	if fcs_flag == 0 then
		if single == 1 then
			fcs = byte(data, p) or fail("truncated frame header")
			p += 1
		end
	elseif fcs_flag == 1 then
		if p + 1 > e then
			fail("truncated frame header")
		end
		fcs = le16(data, p) + 256
		p += 2
	elseif fcs_flag == 2 then
		if p + 3 > e then
			fail("truncated frame header")
		end
		fcs = le32(data, p)
		p += 4
	else
		if p + 7 > e then
			fail("truncated frame header")
		end
		fcs = le64(data, p)
		p += 8
	end
	if fcs then
		if fcs > MAX_OUTPUT then
			fail("frame size exceeds the limit")
		end
		if single == 1 then
			window = fcs
		end
	end
	local block_max = window < BLOCK_MAX and window or BLOCK_MAX
	return p, fcs, checksum, block_max
end

local function decode_frame(data, s, e, ob)
	if sub(data, s, s + 3) ~= MAGIC then
		fail("not a Zstandard frame")
	end
	local p, fcs, checksum, block_max = frame_header(data, s, e)
	local state = { rep1 = 1, rep2 = 4, rep3 = 8, huf = nil, tabs = nil, base = ob.len }
	local start_len = ob.len
	local last = false
	while not last do
		if p + 2 > e then
			fail("truncated block header")
		end
		local bh = le32(data, p) % 16777216
		p += 3
		last = band(bh, 1) == 1
		local btype = band(rshift(bh, 1), 3)
		local bsize = rshift(bh, 3)
		if btype == 3 then
			fail("reserved block type")
		end
		if bsize > block_max then
			fail("block size exceeds the maximum")
		end
		local olen = ob.len
		if btype == 0 then
			if p + bsize - 1 > e then
				fail("truncated block")
			end
			ensure_capacity(ob, olen + bsize)
			buffer.writestring(ob.b, olen, sub(data, p, p + bsize - 1))
			ob.len = olen + bsize
			p += bsize
		elseif btype == 1 then
			local v = byte(data, p) or fail("truncated block")
			p += 1
			ensure_capacity(ob, olen + bsize)
			buffer.writestring(ob.b, olen, rep(sub(data, p - 1, p - 1), bsize))
			ob.len = olen + bsize
		else
			if p + bsize - 1 > e then
				fail("truncated block")
			end
			local lit, litn, used = decode_literals(data, p, bsize, state)
			decode_sequences(data, p + used, bsize - used, lit, litn, ob, state)
			if ob.len - olen > block_max then
				fail("block size exceeds the maximum")
			end
			p += bsize
		end
	end
	if checksum == 1 then
		if p + 3 > e then
			fail("truncated content checksum")
		end
		p += 4
	end
	if fcs and ob.len - start_len ~= fcs then
		fail("content size does not match the frame header")
	end
	return p
end

-- ---------------------------------------------------------------------------
-- Public API
-- ---------------------------------------------------------------------------
function M.isZstd(data)
	if type(data) ~= "string" or #data < 4 then
		return false
	end
	return sub(data, 1, 4) == MAGIC or is_skippable(data, 1)
end

-- Total decoded size stated by the frame headers, or nil when a frame does
-- not state it. Walks the block headers without decoding anything.
function M.decompressedSize(data)
	if type(data) ~= "string" then
		fail("expected a string")
	end
	local s, e, total = 1, #data, 0
	-- padded like the decoder: header fields at the very end read 4 bytes
	local padded = data .. PAD8
	while s <= e do
		if is_skippable(padded, s) then
			if s + 8 > e + 1 then
				fail("truncated skippable frame")
			end
			s += 8 + le32(padded, s + 4)
		else
			if sub(padded, s, s + 3) ~= MAGIC then
				fail("trailing data after a Zstandard frame")
			end
			local p, fcs, checksum, _ = frame_header(padded, s, e)
			if not fcs then
				return nil
			end
			total += fcs
			local last = false
			while not last do
				if p + 2 > e then
					fail("truncated block header")
				end
				local bh = le32(padded, p) % 16777216
				last = band(bh, 1) == 1
				local btype = band(rshift(bh, 1), 3)
				p += 3 + (btype == 1 and 1 or rshift(bh, 3))
				if p > e + 1 then
					fail("truncated block")
				end
			end
			if checksum == 1 then
				p += 4
			end
			s = p
		end
	end
	return total
end

function M.decompress(data)
	if type(data) ~= "string" then
		fail("expected a string")
	end
	local s, e = 1, #data
	if s > e then
		fail("empty input")
	end
	-- trailing zeros let multi-byte little-endian reads at the very end of
	-- the input resolve without bounds checks
	local padded = data .. PAD8
	local ob = { b = buffer.create(4096), len = 0 }
	local frames = 0
	while s <= e do
		if is_skippable(padded, s) then
			if s + 8 > e + 1 then
				fail("truncated skippable frame")
			end
			s += 8 + le32(padded, s + 4)
		else
			s = decode_frame(padded, s, e, ob)
			frames += 1
		end
	end
	if frames == 0 then
		fail("no Zstandard frame found")
	end
	return buffer.readstring(ob.b, 0, ob.len)
end

local function put_le(str, v, n)
	local bytes = {}
	for i = 1, n do
		bytes[i] = v % 256
		v = floor(v / 256)
	end
	return str .. schar(tunpack(bytes, 1, n))
end

-- Encodes `data` as a Zstandard frame. Blocks are raw or RLE, so the frame
-- is a few bytes larger than the input; every Zstandard decoder reads it,
-- and the header states the exact content size (single segment).
function M.compress(data)
	if type(data) ~= "string" then
		fail("expected a string")
	end
	local n = #data
	if n > MAX_OUTPUT then
		fail("input exceeds the limit")
	end
	local out = MAGIC
	-- Frame_Header_Descriptor: Single_Segment_Flag plus the FCS field size
	if n < 256 then
		out = put_le(out .. "\32", n, 1)
	elseif n < 65792 then
		out = put_le(out .. "\96", n - 256, 2)
	elseif n < 4294967296 then
		out = put_le(out .. "\160", n, 4)
	else
		out = put_le(out .. "\224", n % 4294967296, 4)
		out = put_le(out, floor(n / 4294967296), 4)
	end
	if n == 0 then
		return out .. "\1\0\0"
	end
	local pos = 1
	while pos <= n do
		local chunk = sub(data, pos, pos + BLOCK_MAX - 1)
		local len = #chunk
		local last = pos + len > n and 1 or 0
		local first, same = byte(chunk), true
		for i = 2, len do
			if byte(chunk, i) ~= first then
				same = false
				break
			end
		end
		if same and len > 1 then
			out = put_le(out, last + 2 + len * 8, 3) .. sub(chunk, 1, 1)
		else
			out = put_le(out, last + len * 8, 3) .. chunk
		end
		pos += len
	end
	return out
end

return M
