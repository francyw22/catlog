--!nocheck
--[[
One simulated Roblox + executor environment ("world").

Everything the script can touch is either a plain Luau value or a *symbol*:
an opaque userdata that knows the expression that produced it (`expr`), the
type it pretends to have (`ty`) and, when it is known, a concrete value
(`val`). Symbols flow through the script; using them writes readable code to
the current trace, and branching on them records a decision that the
explorer can later replay the other way.

The script never receives a Lune API or a native Roblox datatype, only
wrappers, so an uploaded script has no route to the host.
]]
local api = require("./api")
local rewrite = require("./rewrite")
local luau = require("@lune/luau")
local serde = require("@lune/serde")
local rb = require("@lune/roblox")

local M = {}

local ntype, ntypeof, npcall, nerror = type, typeof, pcall, error
local ntostring, ntonumber, nselect, nnext = tostring, tonumber, select, next
local nstring, ntable, nmath, nbuffer = string, table, math, buffer
local running, yield, cocreate, coresume, costatus = coroutine.running, coroutine.yield, coroutine.create, coroutine.resume, coroutine.status
local fmt, concat, clock = string.format, table.concat, os.clock
local rawmt = getmetatable

M.ENTRY = "\2" -- function placeholder delimiters inside event text
M.EXIT = "\3"

local LIMITS = {
	events = 20000, -- per execution
	repeats = 60, -- identical wait-to-wait segments before a thread is parked
	silent = 400, -- waits with no visible effect before a thread is parked
	resumes = 6000,
	captured = 4000,
}

local RESERVED = {}
for w in ("and break do else elseif end false for function if in local nil not or repeat return then true until while continue game workspace script print warn error task math string table type typeof pairs ipairs next select"):gmatch("%a+") do
	RESERVED[w] = true
end

-- Children with a well-known class; everything else is an untyped Instance.
local CHILD_CLASS = {
	Humanoid = "Humanoid", HumanoidRootPart = "Part", Head = "Part", Torso = "Part", UpperTorso = "MeshPart",
	LowerTorso = "MeshPart", PlayerGui = "PlayerGui", Backpack = "Backpack", PlayerScripts = "PlayerScripts",
	Animator = "Animator", Camera = "Camera", Terrain = "Terrain", CurrentCamera = "Camera", leaderstats = "Folder",
	Baseplate = "Part", PlayerModule = "ModuleScript", CoreGui = "CoreGui",
}

-- Values the environment pretends to have. Conditions on them are explored
-- both ways, so they only decide which path is the default one.
local KNOWN = {
	["Player.Name"] = "Player1", ["Player.DisplayName"] = "Player1", ["Player.UserId"] = 1, ["Player.AccountAge"] = 365,
	["Humanoid.Health"] = 100, ["Humanoid.MaxHealth"] = 100, ["Humanoid.WalkSpeed"] = 16, ["Humanoid.JumpPower"] = 50,
	["Humanoid.JumpHeight"] = 7.2, ["Workspace.Gravity"] = 196.2, ["Camera.FieldOfView"] = 70,
	["DataModel.JobId"] = "7f3c1e52-9a4b-4d1c-8f60-2b5d9e7a1c34", ["DataModel.GameId"] = 3085257211,
	["DataModel.CreatorId"] = 1, ["DataModel.PlaceVersion"] = 1204, ["Players.MaxPlayers"] = 12,
	["BasePart.Transparency"] = 0, ["GuiObject.Visible"] = true, ["BasePart.CanCollide"] = true, ["ScreenGui.Enabled"] = true,
}

local EXECUTOR = [[
appendfile checkcaller checkclosure clearconsole cleardrawcache cloneref compareinstances consoleclear consolecreate
consoledestroy consoleinput consoleprint consolesettitle createconsole debug.getconstants debug.getconstant
debug.getproto debug.getprotos debug.getregistry debug.getstack debug.getupvalue debug.getupvalues debug.setconstant
debug.setstack debug.setupvalue delfile delfolder dumpstring fireclickdetector fireproximityprompt firesignal
firetouchinterest getactors getcallbackvalue getcallingscript getconnections getcustomasset getfflag getgc
gethiddenproperty gethui getinstances getloadedmodules getmodules getnilinstances getobjects getproperties
getrawmetatable getreg getrenderproperty getrenv getrunningscripts getscriptbytecode getscriptclosure
getscriptfunction getscripthash getscripts getsenv getsimulationradius getspecialinfo getthreadidentity
getthreadcontext getidentity hookfunction hookmetamethod identifyexecutor getexecutorname isexecutorclosure
isfile isfolder islclosure iscclosure isnetworkowner isourclosure isreadonly isrbxactive isgameactive
isrenderobj isscriptable keypress keyrelease keytap listfiles loadfile lz4compress lz4decompress makefolder
makereadonly makewriteable messagebox mouse1click mouse1press mouse1release mouse2click mouse2press
mouse2release mousemoveabs mousemoverel mousescroll newcclosure newlclosure queue_on_teleport queueonteleport
readfile replaceclosure request http_request rconsoleclear rconsoleclose rconsolecreate rconsoledestroy rconsoleinput
rconsolename rconsoleprint rconsolesettitle replicatesignal restorefunction run_on_actor saveinstance setclipboard
setfflag setfpscap getfpscap sethiddenproperty setidentity setrawmetatable setrbxclipboard setreadonly
setrenderproperty setscriptable setsimulationradius setthreadcontext setthreadidentity toclipboard writefile
decompile getnamecallmethod setnamecallmethod clonefunction gethwid isluau base64encode base64_encode base64decode
base64_decode saveplace joinactor is_synapse_function create_comm_channel get_comm_channel getfunctionhash
WebSocket.connect crypt.encrypt crypt.decrypt crypt.generatekey crypt.generatebytes crypt.hash crypt.base64encode
crypt.base64decode crypt.base64.encode crypt.base64.decode crypt.random syn.request syn.protect_gui
syn.unprotect_gui syn.queue_on_teleport syn.is_beta syn.secure_call syn.set_thread_identity syn.get_thread_identity
syn.crypt.encrypt syn.crypt.decrypt syn.crypt.hash fluxus.request http.request cache.invalidate cache.iscached cache.replace
Drawing.new Drawing.clear actors.getactors
]]

-- stands in for a download that did not happen: long enough to pass sanity checks
local MISSING_BODY = "return {} -- " .. ("x"):rep(2048)

local META_ARITH = {
	__add = { "+", function(a, b) return a + b end }, __sub = { "-", function(a, b) return a - b end },
	__mul = { "*", function(a, b) return a * b end }, __div = { "/", function(a, b) return a / b end },
	__mod = { "%", function(a, b) return a % b end }, __pow = { "^", function(a, b) return a ^ b end },
	__idiv = { "//", function(a, b) return a // b end },
}

local function quote(s)
	if #s > 40000 then
		s = s:sub(1, 40000)
	end
	if utf8.len(s) then
		s = s:gsub('[%c"\\\127]', function(c)
			if c == "\n" then return "\\n" elseif c == "\t" then return "\\t" elseif c == "\r" then return "\\r" end
			if c == '"' or c == "\\" then return "\\" .. c end
			return fmt("\\%03d", c:byte())
		end)
	else
		s = s:gsub('[^\32-\126]', function(c) return fmt("\\%03d", c:byte()) end):gsub('"', '\\"')
	end
	return '"' .. s .. '"'
end
M.quote = quote

local function isName(s)
	return ntype(s) == "string" and s:match("^[%a_][%w_]*$") ~= nil and (not RESERVED[s] or s:match("^[gwspetmni]") ~= nil and not ({ ["then"] = 1, ["true"] = 1, ["while"] = 1, ["in"] = 1, ["if"] = 1, ["nil"] = 1, ["not"] = 1 })[s])
end

local function number(n)
	if n ~= n then return "(0 / 0)" elseif n == nmath.huge then return "math.huge" elseif n == -nmath.huge then return "-math.huge" end
	if n % 1 == 0 and nmath.abs(n) < 1e15 then return fmt("%d", n) end
	local single = nstring.unpack("<f", nstring.pack("<f", n)) == n -- datatype components are 32-bit
	for _, f in { "%.7g", "%.15g", "%.16g", "%.17g" } do
		local text = fmt(f, n)
		if ntonumber(text) == n or single and f == "%.7g" then return text end
	end
	return fmt("%.17g", n)
end

local function cleanError(e)
	if ntype(e) ~= "string" then return e end
	return (e:gsub("\n?%[?[Ss]tack [Bb]egin.*$", ""):gsub("\nstack traceback:.*$", ""):gsub('%[string "([^"]*)"%]', "%1"):gsub("^runtime error: ", ""):gsub("^[^\n:]*engine/%a+%.luau:%d+: ", ""))
end
M.cleanError = cleanError

--[[
opts: placeId, executor, executorVersion, fetch(url) -> body|nil, deadline (os.clock),
      codeCache (shared between worlds)
]]
function M.new(opts)
	local W = {
		names = {}, allocated = {}, refs = {}, services = {}, stages = {}, urls = {}, missing = {},
		strings = {}, nstrings = 0, declared = {}, queue = {}, now = 1000, resumes = 0, notes = {},
	}
	local S = setmetatable({}, { __mode = "k" }) -- symbol -> info
	local FN = setmetatable({}, { __mode = "k" }) -- builtin -> name
	local REF = setmetatable({}, { __mode = "k" }) -- script function -> ref
	local execOf = setmetatable({}, { __mode = "k" })
	local env, backing, gtable, shared_ = nil, {}, nil, nil
	W.execOf, W.S, W.backing = execOf, S, backing

	local sym, ser, call, emit, wrapNative, getService, instance, anyOf, constOf
	local METHODS, GLOBALCALL = {}, {}
	local enumItem

	-- executions --------------------------------------------------------------
	function W.newExec(forced)
		return { events = {}, n = 0, forced = forced or {}, decisions = {}, nd = 0, known = {}, count = {}, open = {}, loops = {}, depthAt = {},
			waits = 0, same = 0, silent = 0, mark = 0, last = "" }
	end
	local function cur()
		return execOf[running()] or W.exec
	end
	local function kill()
		local x = cur()
		x.dead = true
		while true do
			yield()
		end
	end
	local function overBudget(x)
		return x.dead or clock() > (x.deadline or opts.deadline)
	end
	local ticks = 0
	local function L()
		ticks += 1
		if ticks % 512 == 0 then
			local x = cur()
			if overBudget(x) then
				if not W.light and not x.escaped and not x.dead then
					-- readable code: leave the busy loop and see what follows it
					x.escaped = ticks
					x.deadline = nmath.min(clock() + 0.5, opts.deadline)
					x.n += 1
					x.events[x.n] = { k = "C", t = "a loop that never ends was left here" }
					return false
				end
				x.timeout = true
				kill()
			end
		end
		return true
	end

	function emit(text, decl, silent)
		local x = cur()
		x.n += 1
		x.events[x.n] = { k = "S", t = text, d = decl, silent = silent }
		if x.n > LIMITS.events then
			x.truncated = true
			kill()
		end
	end
	local function note(text)
		if not W.notes[text] then
			W.notes[text] = true
			W.notes[#W.notes + 1] = text
		end
	end
	W.emit = emit

	local function alloc(hint)
		hint = ntostring(hint or "value"):gsub("[^%w_]", "")
		if hint == "" or hint:match("^%d") then hint = "_" .. hint end
		if RESERVED[hint] then hint = hint .. "_" end
		if #hint > 32 then hint = hint:sub(1, 32) end
		local c = (W.names[hint] or 0) + 1
		local name = c == 1 and hint or hint .. "_" .. c
		while c > 1 and W.names[name] do
			c += 1
			name = hint .. "_" .. c
		end
		W.names[hint] = c
		if c > 1 then W.names[name] = 1 end
		W.allocated[name] = hint
		return name
	end
	W.alloc = alloc

	-- symbols -----------------------------------------------------------------
	local function info(v)
		return ntype(v) == "userdata" and S[v] or nil
	end
	local function real(v) -- concrete stand-in for a symbol
		local i = ntype(v) == "userdata" and S[v]
		if not i then return v end
		if i.val ~= nil then return i.val end
		local t = i.ty
		if t == "number" then return 0 elseif t == "string" then return "" elseif t == "boolean" then return false end
		return v
	end
	local function plain(v, want) -- concrete value of a given primitive type
		local r = real(v)
		if want == "string" then
			if ntype(r) == "string" then return r elseif ntype(r) == "number" then return ntostring(r) end
			return info(v) and "" or r
		elseif want == "number" then
			if ntype(r) == "number" then return r end
			return info(v) and 1 or r
		end
		return r
	end
	local function atom(v) -- expression usable as an operand
		local i = info(v)
		if i then return (i.compound and "(" .. i.expr .. ")") or i.expr end
		local s = ser(v)
		if ntype(v) == "number" and v < 0 or ntype(v) == "string" or ntype(v) == "table" or ntype(v) == "function" then return "(" .. s .. ")" end
		return s
	end
	local function operand(v)
		if info(v) then return atom(v) end
		return ser(v)
	end

	local function result(val, expr, const, compound)
		-- constants fold to real values, anything else stays symbolic
		local t = ntypeof(val)
		if const and (t == "number" or t == "string" or t == "boolean" or t == "nil") then return val end
		if #expr > 110 and not const then -- long formulas get a variable instead of being repeated
			local name = W.alloc("value")
			emit(expr, name, true)
			expr, compound = name, false
		end
		if t == "userdata" or ntype(val) == "userdata" then return sym({ expr = expr, ty = t, val = val, const = const, compound = compound }) end
		return sym({ expr = expr, ty = t, val = val, compound = compound })
	end

	local function isConst(v)
		local i = info(v)
		return not i or i.const
	end

	local index, newindex, iterate
	function sym(i)
		i.props = i.props or {}
		local u = newproxy(true)
		local mt = rawmt(u)
		S[u] = i
		i.u = u
		mt.__index = index
		mt.__newindex = newindex
		mt.__call = function(self, ...) return call(self, ...) end
		mt.__tostring = function()
			local v = i.val
			if ntype(v) == "string" or ntype(v) == "number" or ntype(v) == "boolean" then return ntostring(v) end
			if v ~= nil and not S[v] then return ntostring(v) end
			if i.ty == "EnumItem" or i.ty == "Enum" then return i.expr end
			if i.ty == "Instance" then return plain(index(u, "Name"), "string") end
			return i.expr
		end
		mt.__len = function() return ntype(i.val) == "string" and #i.val or 1 end
		mt.__iter = function(self) return iterate(self, "") end
		mt.__unm = function()
			local ok, v = npcall(function() return -real(u) end)
			return result(ok and v or -1, "-" .. atom(u), i.const, true)
		end
		mt.__concat = function(a, b)
			return result(plain(a, "string") .. plain(b, "string"), operand(a) .. " .. " .. operand(b), isConst(a) and isConst(b), true)
		end
		for name, op in META_ARITH do
			mt[name] = function(a, b)
				local ok, v = npcall(op[2], plain(a, S[a] and S[a].ty == "any" and "number"), plain(b, S[b] and S[b].ty == "any" and "number"))
				return result(ok and v or 1, operand(a) .. " " .. op[1] .. " " .. operand(b), isConst(a) and isConst(b), true)
			end
		end
		mt.__metatable = "The metatable is locked"
		table.freeze(mt)
		return u
	end
	function anyOf(expr, extra)
		local i = extra or {}
		i.expr, i.ty = expr, i.ty or "any"
		return sym(i)
	end

	-- decisions ---------------------------------------------------------------
	local NEG = { [" == "] = " ~= ", [" ~= "] = " == ", [" < "] = " >= ", [" >= "] = " < ", [" > "] = " <= ", [" <= "] = " > " }
	local function decide(expr, default, site, neg)
		local x = cur()
		if x.count[expr] then
			local c = x.count[expr] + 1
			x.count[expr] = c
			if c % 40 == 0 then return not x.known[expr] end -- let `while cond do` finish
			return x.known[expr]
		end
		x.nd += 1
		local value = x.forced[x.nd]
		if value == nil then value = default end
		x.known[expr], x.count[expr] = value, 1
		x.decisions[x.nd] = value
		x.n += 1
		x.events[x.n] = { k = "D", t = expr, v = value, i = x.nd, id = site, neg = neg }
		if site then x.open[site] = true end
		return value
	end
	local function truth(v, site)
		local i = ntype(v) == "userdata" and S[v]
		if not i then return v end
		if i.ty == "boolean" then return decide(i.expr, i.val and true or false, site, i.neg) end
		if i.fork or i.nullable then return decide(i.expr, i.val ~= false, site) and v or false end
		return v
	end
	local function V(v)
		if ntype(v) ~= "userdata" then return v end
		return truth(v)
	end
	local function I(site, v)
		if ntype(v) ~= "userdata" then return v end
		return truth(v, site)
	end
	local function X(site)
		local x = cur()
		if x.open[site] then
			x.open[site] = nil
			x.n += 1
			x.events[x.n] = { k = "X", id = site }
		end
	end

	local function compare(op, a, b, test)
		local ia, ib = ntype(a) == "userdata" and S[a], ntype(b) == "userdata" and S[b]
		if (not ia or ia.const) and (not ib or ib.const) then return test(real(a), real(b)) end
		if op == " == " or op == " ~= " then
			-- the script names the game it wants: pretend to be that one by default
			local wanted, other = ia and ia.adopt and ia or ib and ib.adopt and ib, nil
			if wanted then
				local v = real(wanted == ia and b or a)
				if ntype(v) == ntype(wanted.val) then wanted.val, wanted.adopt = v, nil end
			end
			if a == nil or b == nil then
				local i = ia or ib
				if not i.nullable and not i.fork and i.ty ~= "any" then return op == " ~= " end
				local e = operand(a) .. op .. operand(b)
				return sym({ expr = i.expr, ty = "boolean", val = i.val ~= false, compound = false, isnil = true, neg = nil, eq = op, full = e }), op == " == "
			end
			if ia and ib and ia.unique and ib.unique then return (op == " ~= ") end
			local t1, t2 = ia and ia.ty, ib and ib.ty
			if ia and ib and t1 == "Instance" and t2 == "Instance" and ia.class and ib.class
				and not api.isA(ia.class, ib.class) and not api.isA(ib.class, ia.class) then
				return op == " ~= "
			end
			_ = other
		end
		local ok, v = npcall(test, plain(a, ntype(real(b)) == "number" and "number"), plain(b, ntype(real(a)) == "number" and "number"))
		return sym({ expr = operand(a) .. op .. operand(b), ty = "boolean", val = ok and v or false, compound = true, neg = operand(a) .. NEG[op] .. operand(b) })
	end
	local function eqTest(a, b) return a == b end
	local function E(a, b)
		if ntype(a) ~= "userdata" and ntype(b) ~= "userdata" then return a == b end
		if rawequal(a, b) then return true end
		local v, negate = compare(" == ", a, b, eqTest)
		if negate then -- `x == nil` is the negation of the truth of x
			return not truth(v)
		end
		return v
	end
	local function NE(a, b)
		if ntype(a) ~= "userdata" and ntype(b) ~= "userdata" then return a ~= b end
		if rawequal(a, b) then return false end
		return (compare(" ~= ", a, b, function(p, q) return p ~= q end))
	end
	local function ordered(op, test)
		return function(a, b)
			if ntype(a) ~= "userdata" and ntype(b) ~= "userdata" then return test(a, b) end
			return (compare(op, a, b, test))
		end
	end
	local LT = ordered(" < ", function(a, b) return a < b end)
	local LE = ordered(" <= ", function(a, b) return a <= b end)
	local GT = ordered(" > ", function(a, b) return a > b end)
	local GE = ordered(" >= ", function(a, b) return a >= b end)
	local function N(v)
		if ntype(v) == "userdata" and S[v] then return nmath.clamp(plain(v, "number"), -3, 3) end
		return v
	end

	local function M_(s, name, ...)
		if ntype(s) == "string" then return wrapNative.string[name](s, ...) end
		return s[name](s, ...)
	end
	local function K(t, k)
		if ntype(k) ~= "userdata" or ntype(t) ~= "table" then return t[k] end
		local i = S[k]
		if not i or i.const or i.val == nil or ntype(i.val) == "userdata" then return t[k] end
		local v = t[i.val]
		if v == nil and i.adopt then -- `games[game.PlaceId]`: take the first supported game
			local best
			for key in nnext, t do
				if ntype(key) == ntype(i.val) and (best == nil or key < best) then best = key end
			end
			if best ~= nil then
				i.val, i.adopt = best, nil
				return t[best]
			end
		end
		return v
	end

	-- functions ---------------------------------------------------------------
	local function refOf(f, params, label)
		local r = REF[f]
		if not r then
			local source, line = debug.info(f, "sl")
			r = { id = #W.refs + 1, fn = f, world = W, where = ntostring(source) .. ":" .. ntostring(line) }
			W.refs[r.id] = r
			REF[f] = r
		end
		if params and not r.params then r.params = params end
		if label and not r.label then r.label = label end
		return r
	end
	W.refOf = refOf
	local function fnText(f, params, label)
		if FN[f] then return FN[f] end
		return M.ENTRY .. refOf(f, params, label).id .. M.EXIT
	end
	W.entered = {}
	local function B(id)
		W.entered[id] = true
	end
	local function F(f, name, id, params)
		if ntype(f) == "function" and not FN[f] then
			local r = refOf(f)
			r.source, r.named, r.site = r.source or params, r.named or name, r.site or id
		end
	end
	local function G(f, id, params)
		local r = refOf(f)
		r.source, r.site = r.source or params, r.site or id
		return f
	end

	-- serialisation -----------------------------------------------------------
	local TYPESER = {
		Vector3 = function(v) return fmt("Vector3.new(%s, %s, %s)", number(v.X), number(v.Y), number(v.Z)) end,
		Vector2 = function(v) return fmt("Vector2.new(%s, %s)", number(v.X), number(v.Y)) end,
		Color3 = function(v) return fmt("Color3.fromRGB(%d, %d, %d)", nmath.round(v.R * 255), nmath.round(v.G * 255), nmath.round(v.B * 255)) end,
		UDim = function(v) return fmt("UDim.new(%s, %s)", number(v.Scale), number(v.Offset)) end,
		UDim2 = function(v) return fmt("UDim2.new(%s, %s, %s, %s)", number(v.X.Scale), number(v.X.Offset), number(v.Y.Scale), number(v.Y.Offset)) end,
		CFrame = function(v)
			local c = { v:GetComponents() }
			for k, n in c do c[k] = number(n) end
			return "CFrame.new(" .. concat(c, ", ") .. ")"
		end,
	}
	function ser(v, depth, seen)
		local t = ntype(v)
		if t == "string" then
			return quote(v)
		elseif t == "number" then
			return number(v)
		elseif t == "nil" or t == "boolean" then
			return ntostring(v)
		elseif t == "userdata" then
			local i = S[v]
			if i then return i.full or i.expr end
			local s = TYPESER[ntypeof(v)]
			return s and s(v) or ntostring(v)
		elseif t == "function" then
			return fnText(v)
		elseif t == "table" then
			if v == env or v == backing then return "getfenv()" elseif v == gtable then return "_G" elseif v == shared_ then return "shared" end
			if FN[v] then return FN[v] end
			depth = depth or 1
			seen = seen or {}
			if seen[v] then return "{ --[[ cycle ]] }" end
			if depth > 12 then return "{ --[[ nested too deep ]] }" end
			seen[v] = true
			local parts, n, len = {}, 0, #v
			for k = 1, len do
				n += 1
				parts[n] = ser(rawget(v, k), depth + 1, seen)
			end
			local keys = {}
			for k in nnext, v do
				if not (ntype(k) == "number" and k % 1 == 0 and k >= 1 and k <= len) then keys[#keys + 1] = k end
			end
			ntable.sort(keys, function(a, b)
				local ta, tb = ntype(a), ntype(b)
				if ta ~= tb then return ta < tb end
				if ta == "string" or ta == "number" then return a < b end
				return false
			end)
			for _, k in keys do
				n += 1
				if n > 3000 then
					parts[n] = "--[[ " .. #keys .. " keys in total ]]"
					break
				end
				parts[n] = (isName(k) and k or "[" .. ser(k, depth + 1, seen) .. "]") .. " = " .. ser(rawget(v, k), depth + 1, seen)
			end
			seen[v] = nil
			if n == 0 then return "{}" end
			local flat = concat(parts, ", ")
			if #flat < 100 and not flat:find("[\n\2]") then return "{ " .. flat .. " }" end
			local tab = ("\t"):rep(depth)
			return "{\n" .. tab .. concat(parts, ",\n" .. tab) .. ",\n" .. ("\t"):rep(depth - 1) .. "}"
		elseif t == "buffer" then
			return "buffer.fromstring(" .. quote(nbuffer.tostring(v)) .. ")"
		elseif t == "thread" then
			return "coroutine.running()"
		end
		return ntostring(v)
	end
	W.ser = ser
	local function serArgs(...)
		local n = nselect("#", ...)
		local out = {}
		for k = 1, n do out[k] = ser((nselect(k, ...))) end
		return concat(out, ", ")
	end

	-- typed values from reflection data ----------------------------------------
	local function known(class, name)
		while class do
			local v = KNOWN[class .. "." .. name]
			if v ~= nil then return v end
			class = api.classes[class] and api.classes[class].super
		end
		return nil
	end
	local DEFAULT = {
		Vector3 = function() return rb.Vector3.new(0, 0, 0) end, Vector2 = function() return rb.Vector2.new(0, 0) end,
		CFrame = function() return rb.CFrame.new() end, Color3 = function() return rb.Color3.new(1, 1, 1) end,
		UDim2 = function() return rb.UDim2.new(0, 0, 0, 0) end, UDim = function() return rb.UDim.new(0, 0) end,
		BrickColor = function() return rb.BrickColor.new("Medium stone grey") end, Rect = function() return rb.Rect.new(0, 0, 0, 0) end,
	}
	local function typed(vt, expr, val, extra)
		local i = extra or {}
		i.expr = expr
		local cat, name = vt and vt.Category, vt and vt.Name
		if cat == "Class" then
			i.ty, i.class = "Instance", name
			if i.nullable == nil then i.nullable = true end
		elseif cat == "Enum" and api.enums[name] then
			i.ty, i.val, i.enum = "EnumItem", enumItem(name, api.enums[name].order[1]), name
		elseif name == "bool" then
			i.ty, i.val = "boolean", val == true
		elseif name == "string" or name == "ContentId" or name == "Content" or name == "ProtectedString" then
			i.ty, i.val = "string", ntype(val) == "string" and val or ""
		elseif name == "int" or name == "int64" or name == "float" or name == "double" then
			i.ty, i.val = "number", ntype(val) == "number" and val or 0
		elseif name == "null" or name == "void" then
			return nil
		elseif cat == "DataType" and DEFAULT[name] then
			i.ty, i.val = name, DEFAULT[name]()
		elseif name == "Objects" or name == "Instances" or name == "Array" then
			i.ty, i.elem = "table", name == "Array" and "any" or "Instance"
		elseif name == "Function" then
			i.ty = "function"
		elseif cat == "DataType" then
			i.ty = name == "RBXScriptConnection" and name or name
		else
			i.ty = "any"
		end
		return sym(i)
	end

	function enumItem(enum, item)
		local key = enum .. "." .. item
		W.enumCache = W.enumCache or {}
		local hit = W.enumCache[key]
		if not hit then
			hit = sym({ expr = "Enum." .. key, ty = "EnumItem", const = true, enum = enum, item = item })
			W.enumCache[key] = hit
		end
		return hit
	end

	function constOf(ty, expr, val)
		return sym({ expr = expr, ty = ty, val = val, const = true })
	end

	-- a symbolic parameter of a callback
	local function param(p, name, vararg)
		if p and p.Type then
			local extra = { fork = p.Type.Name == "Variant" or p.Type.Category == "Group" or nil, param = true, compound = vararg }
			return typed(p.Type, name, nil, extra) or anyOf(name, { fork = true })
		end
		return anyOf(name, { fork = true, param = true, compound = vararg })
	end
	W.param = param

	-- method results -----------------------------------------------------------
	local function finish(expr, hint, ret)
		-- a call with a result: declare it, the renderer drops unused names
		local name = alloc(hint)
		emit(expr, name)
		return ntype(ret) == "function" and ret(name) or anyOf(name) -- (gsub hints pass a count along)
	end
	W.finish = finish

	local function funcArgs(...) -- function arguments get explored through the event text
		return serArgs(...)
	end

	local function signalCall(self, i, method, ...)
		local expr = i.expr .. ":" .. method
		if method == "Wait" then
			local m = i.member
			local ps = m and m.Parameters or {}
			if #ps == 0 then
				emit(expr .. "()")
				W.pause(0)
				return 1 / 60
			end
			local names = {}
			for k, p in ps do names[k] = alloc(p.Name) end
			emit(expr .. "()", concat(names, ", "))
			W.pause(0)
			local out = {}
			for k, p in ps do out[k] = param(p, names[k]) end
			return ntable.unpack(out, 1, #ps)
		end
		local f = ...
		if ntype(f) == "function" and not FN[f] then refOf(f, i.member and i.member.Parameters or i.params or {}, i.expr) end
		return finish(expr .. "(" .. funcArgs(...) .. ")", "connection", function(n) return sym({ expr = n, ty = "RBXScriptConnection" }) end)
	end

	local function methodCall(self, i, name, ...)
		if i.ty == "RBXScriptSignal" and (name == "Connect" or name == "Once" or name == "Wait" or name == "ConnectParallel" or name == "connect" or name == "wait") then
			return signalCall(self, i, name == "connect" and "Connect" or name == "wait" and "Wait" or name, ...)
		end
		if METHODS[name] then
			local handled, r = METHODS[name](self, i, ...)
			if handled then return r end
		end
		local base = atom(self)
		if i.ty == "string" and nstring[name] then
			return wrapNative.string[name](self, ...)
		end
		if i.val ~= nil and ntype(i.val) == "userdata" and not S[i.val] then -- datatype method
			local a, const = { ... }, isConst(self)
			for k = 1, nselect("#", ...) do
				const = const and isConst(a[k])
				a[k] = real(a[k])
			end
			local ok, v = npcall(function() return i.val[name](i.val, ntable.unpack(a)) end)
			if ok then return result(v, base .. ":" .. name .. "(" .. serArgs(...) .. ")", const) end
		end
		local member = i.ty == "Instance" and (i.class and api.member(i.class, name) or api.anyMethod[name]) or nil
		local expr = base .. ":" .. name .. "(" .. funcArgs(...) .. ")"
		if member and (member.MemberType == "Function") then
			local rt = member.ReturnType
			if rt and rt.Name == "bool" and (name:match("^Is") or name:match("^Has")) then return typed(rt, expr, false) end
			if rt and (rt.Name == "null" or rt.Name == "void") then
				emit(expr)
				if name == "InvokeServer" then W.pause(0) end
				return nil
			end
			local hint = name:gsub("^Get", ""):gsub("Async$", "")
			if rt and rt.Category == "Class" and rt.Name ~= "Instance" then hint = rt.Name:sub(1, 1):lower() .. rt.Name:sub(2) end
			if name:find("^Invoke") then hint = "reply" end
			return finish(expr, hint, function(n) return typed(rt, n) end)
		end
		if name == "FireServer" or name == "FireClient" or name == "FireAllClients" or name == "Fire" then
			emit(expr)
			return nil
		end
		return finish(expr, (name:gsub("^Get", ""):gsub("^Create", ""):gsub("^Add", "")))
	end

	function call(self, ...)
		local i = S[self]
		if i.builtin then return i.builtin(...) end
		if i.parent then
			local first = ...
			if rawequal(first, i.parent) then
				return methodCall(i.parent, S[i.parent], i.member_, nselect(2, ...))
			end
			local pi = S[i.parent]
			if pi.ty == "Instance" and info(first) and S[first].ty == "Instance" then -- game.HttpGet(game, ...), game.GetService(game, ...)
				return methodCall(first, S[first], i.member_, nselect(2, ...))
			end
			if pi.ty == "Instance" and pi.class and (first == nil or not info(first)) and api.member(pi.class, i.member_) then
				nerror("Expected ':' not '.' calling member function " .. i.member_, 0)
			end
		end
		return finish(atom(self) .. "(" .. funcArgs(...) .. ")", (i.hint or i.expr:match("([%a_][%w_]*)$") or "result"):gsub("^get", ""):gsub("^Create", ""))
	end

	function instance(class, expr, extra)
		local i = extra or {}
		i.ty, i.class, i.expr = "Instance", class, expr
		return sym(i)
	end

	local function childName(expr, name)
		return isName(name) and expr .. "." .. name or expr .. "[" .. quote(name) .. "]"
	end

	function index(self, key)
		local i = S[self]
		local ki = info(key)
		if ki then
			if ki.const == nil or i.ty ~= "Instance" then
				return anyOf(atom(self) .. "[" .. ki.expr .. "]", { nullable = true, ty = i.ty == "Instance" and "Instance" or i.elem or "any" })
			end
			key = real(key)
		end
		local hit = i.props[key]
		if hit ~= nil then return hit end
		local base = atom(self)
		if ntype(key) ~= "string" then
			local v = anyOf(base .. "[" .. ser(key) .. "]", { nullable = true, ty = i.elem or "any" })
			i.props[key] = v
			return v
		end
		local v
		local t = i.ty
		if t == "Instance" then
			local class = i.class
			local m = class and api.member(class, key)
			if not class or not api.classes[class] or class == "Instance" then m = m or nil end
			if m and m.MemberType == "Property" then
				if key == "ClassName" then return class end
				local vt = m.ValueType
				if class == "DataModel" and vt and api.classes[vt.Name] and api.classes[vt.Name].service then return getService(vt.Name) end
				if key == "Name" then
					local n = known(class, "Name") or i.name or class
					if i.created or i.unique then return n end
					v = sym({ expr = base .. ".Name", ty = "string", val = n })
				elseif key == "Parent" and i.created then
					return nil
				else
					local kv = known(class, key)
					v = typed(m.ValueType, childName(base, key), kv, { created = nil })
					if S[v] and S[v].ty == "Instance" then
						S[v].name = key
						if key == "LocalPlayer" or key == "CurrentCamera" or key == "PrimaryPart" then S[v].nullable = false end
						if key == "Character" then S[v].class = "Model" end
						if key == "Parent" and S[v].class == "Instance" then S[v].class = nil end
					end
				end
			elseif m and m.MemberType == "Event" then
				v = sym({ expr = base .. "." .. key, ty = "RBXScriptSignal", member = m })
			elseif m and m.MemberType == "Callback" then
				v = anyOf(base .. "." .. key)
			elseif m or METHODS[key] or ((not class or not api.classes[class]) and (api.anyMethod[key] or key == "FireServer" or key == "InvokeServer")) then
				v = sym({ expr = base .. "." .. key, ty = "function", parent = self, member_ = key })
			elseif (not class or class == "Instance") and api.anyEvent[key] then
				v = sym({ expr = base .. "." .. key, ty = "RBXScriptSignal", member = api.anyEvent[key] })
			elseif class == "DataModel" then
				if key == "Workspace" then return getService("Workspace") end
				if api.classes[key] and api.classes[key].service then return getService(key) end
				nerror(key .. ' is not a valid member of DataModel "Game"', 0)
			elseif i.created then
				nerror(fmt('%s is not a valid member of %s "%s"', key, class, plain(index(self, "Name"), "string")), 0)
			elseif class == nil and (key == "Name" or key == "ClassName") then
				v = sym({ expr = base .. "." .. key, ty = "string", val = key == "Name" and (i.name or "Instance") or "Instance" })
			elseif class == nil and key == "Parent" then
				v = sym({ expr = base .. ".Parent", ty = "Instance", nullable = true })
			else
				v = sym({ expr = childName(base, key), ty = "Instance", class = CHILD_CLASS[key], name = key, nullable = nil })
				local kind = W.propertyOf and not class and W.propertyOf[key]
				if kind then v = typed(kind.ValueType, childName(base, key), nil) end
			end
		elseif t == "EnumItem" then
			local item = i.item
			if not item and info(i.val) then item = S[i.val].item end
			if key == "Name" then v = i.item or sym({ expr = base .. ".Name", ty = "string", val = item or "" })
			elseif key == "Value" then v = i.item and api.enums[i.enum].items[item] or sym({ expr = base .. ".Value", ty = "number", val = 0 })
			elseif key == "EnumType" then return index(W.Enum, i.enum)
			else nerror(fmt("%s is not a valid member of \"%s\"", key, i.expr), 0) end
		elseif t == "string" then
			if not nstring[key] then nerror("attempt to index string with '" .. key .. "'", 0) end
			v = sym({ expr = base .. "." .. key, ty = "function", parent = self, member_ = key })
		elseif t == "RBXScriptSignal" or t == "RBXScriptConnection" then
			if key == "Connected" then v = sym({ expr = base .. ".Connected", ty = "boolean", val = true })
			else v = sym({ expr = base .. "." .. key, ty = "function", parent = self, member_ = key }) end
		elseif i.val ~= nil and ntype(i.val) == "userdata" and not S[i.val] then
			local ok, r = npcall(function() return i.val[key] end)
			if not ok then nerror(fmt("%s is not a valid member of %s", key, t), 0) end
			if ntype(r) == "function" then v = sym({ expr = base .. "." .. key, ty = "function", parent = self, member_ = key })
			else v = result(r, base .. "." .. key, i.const) end
		else
			v = sym({ expr = childName(base, key), ty = "any", parent = self, member_ = key, fork = i.fork, nullable = i.json })
		end
		if v ~= nil then i.props[key] = v end
		return v
	end

	function newindex(self, key, value)
		local i = S[self]
		local k = real(key)
		if i.const and i.ty ~= "any" then nerror(fmt("%s cannot be assigned to", ntostring(k)), 0) end
		local target = ntype(k) == "string" and not (info(key) and not S[key].const) and childName(atom(self), k) or atom(self) .. "[" .. ser(key) .. "]"
		if ntype(value) == "function" and not FN[value] then
			local m = i.class and ntype(k) == "string" and api.member(i.class, k)
			refOf(value, m and m.Parameters, target)
		end
		if i.ty == "Instance" and ntype(k) == "string" then
			local m = i.class and api.member(i.class, k)
			if not m and i.created and i.class and not (info(key) and not S[key].const) then
				nerror(fmt('%s is not a valid member of %s "%s"', k, i.class, plain(index(self, "Name"), "string")), 0)
			end
		end
		emit(target .. " = " .. ser(value))
		i.props[k] = value
	end

	-- iterating a symbol yields one representative element
	function iterate(self, wrapper)
		local i = S[self]
		local x = cur()
		local seen, elem = false, i.elem
		local e = i.expr:lower()
		local hint = e:find("player") and "player" or e:find("child") and "child" or e:find("descendant") and "descendant" or "item"
		return function()
			if seen then
				if x.loops[#x.loops] == self then
					ntable.remove(x.loops)
					x.n += 1
					x.events[x.n] = { k = "/" }
				end
				return nil
			end
			seen = true
			local k, v = alloc(wrapper == "ipairs" and "i" or (i.ty == "table" or elem) and "index" or "key"), alloc(hint)
			local src = wrapper == "" and i.expr or wrapper .. "(" .. i.expr .. ")"
			x.n += 1
			x.events[x.n] = { k = "O", t = fmt("for %s, %s in %s do", k, v, src) }
			x.loops[#x.loops + 1] = self
			local value
			if elem == "Instance" then
				value = instance(hint == "player" and "Player" or nil, v, { name = v })
			else
				value = anyOf(v, { fork = true })
			end
			if i.ty == "table" or elem or wrapper == "ipairs" then return 1, value end
			return sym({ expr = k, ty = "string", val = k }), value
		end
	end
	local function Z(id)
		local x = cur()
		x.depthAt[id] = #x.loops
	end
	local function Y(id)
		local x = cur()
		while #x.loops > (x.depthAt[id] or 0) do
			ntable.remove(x.loops)
			x.n += 1
			x.events[x.n] = { k = "/" }
		end
	end

	-- scheduler (virtual time) ---------------------------------------------------
	local function schedule(co, at, ...)
		W.queue[#W.queue + 1] = { co = co, at = at, seq = #W.queue + W.resumes, args = ntable.pack(...) }
	end
	function W.pause(t)
		local x = cur()
		-- a thread that keeps repeating itself is parked, not killed by a timeout
		local seg = {}
		for k = x.mark + 1, x.n do seg[#seg + 1] = x.events[k].t or x.events[k].k end
		x.mark = x.n
		local text = concat(seg, "\n"):gsub("_%d+", "")
		if text == x.last then x.same += 1 else x.same, x.last = 0, text end
		local visible = text:gsub("[^\n]*wait%([^\n]*", ""):find("%S") ~= nil
		if x.same > (visible and LIMITS.repeats or LIMITS.silent) then
			x.parked = true
			kill()
		end
		local at = W.now + nmath.max(ntonumber(t) or 0, 1 / 60)
		schedule(running(), at)
		return yield()
	end
	local function finished(co, ok, ...)
		local x = execOf[co]
		if x and x.co == co and costatus(co) == "dead" then
			if ok then
				x.ret = ntable.pack(...)
			else
				x.err = cleanError((...))
			end
			x.done = true
		end
	end
	-- Downloads are asynchronous in the host, so they are done by the engine's own
	-- thread: the request travels up through every script coroutine as a yield.
	local FETCH = {}
	local function fetch(url)
		return yield(FETCH, url)
	end
	local function step(co, ...)
		local r = ntable.pack(coresume(co, ...))
		while r[1] and rawequal(r[2], FETCH) do
			local body
			if running() == opts.thread then body = opts.fetch(r[3]) else body = fetch(r[3]) end
			r = ntable.pack(coresume(co, body))
		end
		return ntable.unpack(r, 1, r.n)
	end
	W.fetch = opts.fetch and function(url)
		local ok, body = npcall(fetch, url)
		return ok and body or nil
	end
	function W.resume(co, ...)
		finished(co, step(co, ...))
	end
	--- Run queued threads until `x` is done or nothing is left to run.
	function W.drain(x)
		while #W.queue > 0 and not (x and (x.done or x.dead)) do
			local best = 1
			for k, q in W.queue do
				local b = W.queue[best]
				if q.at < b.at or (q.at == b.at and q.seq < b.seq) then best = k end
			end
			local q = ntable.remove(W.queue, best)
			W.now = nmath.max(W.now, q.at)
			W.resumes += 1
			if W.resumes > LIMITS.resumes or clock() > opts.deadline then
				W.exhausted = true
				return
			end
			local owner = execOf[q.co]
			if costatus(q.co) == "suspended" and not (owner and owner.dead) then
				W.resume(q.co, ntable.unpack(q.args, 1, q.args.n))
			end
		end
	end

	--- Start `f` as its own traced thread.
	local function start(x, f, ...)
		local co = cocreate(f)
		x.co, x.mark = co, 0
		execOf[co] = x
		return co
	end
	W.start = start

	local function spawnThread(kind, dt, target, ...)
		if ntype(target) == "thread" then
			if dt then schedule(target, W.now + dt, ...) else W.resume(target, ...) end
			return target
		end
		if info(target) then
			emit(kind .. "(" .. (dt and kind == "task.delay" and number(dt) .. ", " or "") .. ser(target) .. ")")
			return cocreate(function() end)
		end
		if ntype(target) ~= "function" then nerror("invalid argument #1 to 'spawn' (function or thread expected)", 0) end
		local extra = nselect("#", ...) > 0 and ", " .. serArgs(...) or ""
		if FN[target] then
			emit(fmt("%s(%s%s%s)", kind, dt and kind ~= "task.defer" and number(dt) .. ", " or "", FN[target], extra))
			return cocreate(function() end)
		end
		local live = W.newExec()
		local r = refOf(target, {})
		if not r.live then
			r.live, r.args = live, ntable.pack(...)
		end
		live.deadline = clock() + nmath.max(0.05, ((cur().deadline or opts.deadline) - clock()) * 0.25)
		emit(fmt("%s(%s%s%s)", kind, dt and kind ~= "task.defer" and number(dt) .. ", " or "", fnText(target), extra))
		local co = start(live, target, ...)
		if dt then schedule(co, W.now + dt, ...) else W.resume(co, ...) end
		return co
	end

	-- builtins --------------------------------------------------------------------
	local function builtin(name, f)
		FN[f] = name
		return f
	end
	local function anySym(...)
		for k = 1, nselect("#", ...) do
			local v = nselect(k, ...)
			if ntype(v) == "userdata" and S[v] then return true end
		end
		return false
	end
	-- pure library function: symbolic arguments give a symbolic result
	local function pure(name, f, first)
		return builtin(name, function(...)
			local a, b, c = ...
			if ntype(a) ~= "userdata" and ntype(b) ~= "userdata" and ntype(c) ~= "userdata" then return f(...) end
			if not anySym(...) then return f(...) end
			local p, const, n = { ... }, true, nselect("#", ...)
			for k = 1, n do
				const = const and isConst(p[k])
				local want = first == "string" and k > 1 and nil or first
				p[k] = info(p[k]) and plain(p[k], ntype(real(p[k])) == "userdata" and want or nil) or p[k]
			end
			local r = ntable.pack(npcall(f, ntable.unpack(p, 1, n)))
			local expr = name .. "(" .. serArgs(...) .. ")"
			if not r[1] then return anyOf(expr) end
			if r.n <= 2 then return result(r[2], expr, const) end
			for k = 2, r.n do r[k] = result(r[k], k == 2 and expr or fmt("(select(%d, %s))", k - 1, expr), const) end
			return ntable.unpack(r, 2, r.n)
		end)
	end
	local function capture(s)
		-- decrypted text often only ever exists as an intermediate value
		if ntype(s) == "string" and #s >= 4 and #s <= 2000 and W.nstrings < LIMITS.captured and not W.strings[s] and utf8.len(s)
			and not s:find("[%z\1-\8\14-\31]") and s:find("%a%a%a") then
			W.nstrings += 1
			W.strings[s] = W.nstrings
		end
		return s
	end

	local lib = { string = {}, math = {}, table = {}, bit32 = {}, utf8 = {}, buffer = {}, os = {}, coroutine = {}, debug = {}, task = {}, vector = nil }
	wrapNative = lib
	for name, f in nstring do
		if ntype(f) == "function" then lib.string[name] = pure("string." .. name, f, "string") end
	end
	local nchar, ngsub = nstring.char, nstring.gsub
	lib.string.char = builtin("string.char", function(...)
		if ntype((...)) == "userdata" then return nchar(plain((...), "number")) end
		local s = nchar(...)
		return #s >= 4 and capture(s) or s
	end)
	lib.string.gsub = builtin("string.gsub", function(s, p, r, n)
		if ntype(s) == "userdata" or ntype(p) == "userdata" or ntype(r) == "userdata" then
			local v, c = ngsub(plain(s, "string"), plain(p, "string"), info(r) and plain(r, "string") or r, n)
			return result(v, "string.gsub(" .. serArgs(s, p, r) .. ")", false), c
		end
		local v, c = ngsub(s, p, r, n)
		return capture(v), c
	end)
	lib.string.dump = nil
	for name, f in nmath do
		lib.math[name] = ntype(f) == "function" and pure("math." .. name, f, "number") or f
	end
	local rng = 0x2545F491
	local function rand()
		rng = bit32.band(rng * 1103515245 + 12345, 0x7fffffff)
		return rng / 0x80000000
	end
	lib.math.random = builtin("math.random", function(a, b)
		a, b = plain(a, "number"), plain(b, "number")
		if a == nil then return rand() end
		if b == nil then a, b = 1, a end
		if b < a then nerror("invalid argument #2 to 'random' (interval is empty)", 0) end
		return nmath.floor(a + rand() * (b - a + 1))
	end)
	lib.math.randomseed = builtin("math.randomseed", function() end)
	for name, f in bit32 do lib.bit32[name] = pure("bit32." .. name, f, "number") end
	for name, f in utf8 do lib.utf8[name] = ntype(f) == "function" and pure("utf8." .. name, f) or f end
	for name, f in nbuffer do lib.buffer[name] = pure("buffer." .. name, f) end
	lib.buffer.tostring = builtin("buffer.tostring", function(b) return capture(nbuffer.tostring(b)) end)
	for name, f in ntable do
		lib.table[name] = builtin("table." .. name, function(t, ...)
			if ntype(t) == "userdata" and S[t] then
				if name == "insert" or name == "remove" or name == "sort" or name == "clear" then
					emit("table." .. name .. "(" .. serArgs(t, ...) .. ")")
					return nil
				end
				return anyOf("table." .. name .. "(" .. serArgs(t, ...) .. ")")
			end
			return f(t, ...)
		end)
	end
	lib.table.unpack = builtin("table.unpack", function(t, a, b)
		if ntype(t) == "userdata" and S[t] then return index(t, 1) end
		return ntable.unpack(t, a, b)
	end)
	lib.table.concat = builtin("table.concat", function(t, sep, a, b)
		if ntype(t) == "userdata" then return result("", "table.concat(" .. serArgs(t, sep) .. ")") end
		local ok, s = npcall(concat, t, sep, a, b)
		if ok then return #s >= 4 and capture(s) or s end
		local parts, exprs, found = {}, {}, false
		for k = a or 1, b or #t do
			found = found or info(t[k]) ~= nil
			parts[#parts + 1], exprs[#exprs + 1] = plain(t[k], "string"), ser(t[k])
		end
		if not found then nerror(cleanError(s), 0) end
		return result(concat(parts, plain(sep, "string") or ""), "table.concat({ " .. concat(exprs, ", ") .. " }" .. (sep and ", " .. ser(sep) or "") .. ")")
	end)
	lib.table.sort = builtin("table.sort", function(t, f)
		if ntype(t) == "userdata" then return emit("table.sort(" .. serArgs(t, f) .. ")") end
		local ok, e = npcall(ntable.sort, t, f and function(a, b)
			local r = f(a, b)
			if info(r) then return real(r) and true or false end
			return r
		end)
		if not ok and not f and tostring(e):find("userdata") then
			npcall(ntable.sort, t, function(a, b) return ntostring(real(a)) < ntostring(real(b)) end)
			return
		end
		if not ok and not tostring(e):find("invalid order function") then nerror(cleanError(e), 0) end
	end)
	lib.table.find = builtin("table.find", function(t, v, at)
		if info(t) then return sym({ expr = "table.find(" .. serArgs(t, v) .. ")", ty = "number", val = 1, nullable = true, fork = true }) end
		if info(v) and not S[v].const then
			for k = at or 1, #t do
				if rawequal(t[k], v) then return k end
			end
			return sym({ expr = "table.find(" .. serArgs(t, v) .. ")", ty = "number", val = 1, nullable = true, fork = true })
		end
		return ntable.find(t, v, at)
	end)

	lib.os.clock = builtin("os.clock", function() return W.now + ticks * 1e-7 end)
	lib.os.time = builtin("os.time", function(t) return t and os.time(t) or 1798000000 + nmath.floor(W.now) end)
	lib.os.date = builtin("os.date", function(f, t) return os.date(plain(f, "string"), plain(t, "number") or 1798000000 + nmath.floor(W.now)) end)
	lib.os.difftime = builtin("os.difftime", function(a, b) return a - (b or 0) end)

	-- coroutines share the trace of whoever created them
	lib.coroutine = {
		create = builtin("coroutine.create", function(f)
			local co = cocreate(f)
			execOf[co] = cur()
			return co
		end),
		wrap = builtin("coroutine.wrap", function(f)
			local co = cocreate(f)
			execOf[co] = cur()
			return function(...)
				local r = ntable.pack(step(co, ...))
				if not r[1] then nerror(cleanError(r[2]), 0) end
				return ntable.unpack(r, 2, r.n)
			end
		end),
		resume = builtin("coroutine.resume", function(co, ...)
			local r = ntable.pack(step(co, ...))
			if not r[1] then r[2] = cleanError(r[2]) end
			return ntable.unpack(r, 1, r.n)
		end),
		yield = builtin("coroutine.yield", function(...) return yield(...) end),
		running = builtin("coroutine.running", function() return running() end),
		status = builtin("coroutine.status", function(co) return costatus(co) end),
		isyieldable = builtin("coroutine.isyieldable", function() return true end),
		close = builtin("coroutine.close", function(co) return coroutine.close(co) end),
	}

	local function wait_(name)
		return builtin(name, function(t)
			emit(name .. "(" .. (t == nil and "" or ser(t)) .. ")")
			local n = plain(t, "number")
			W.pause(n)
			return ntype(n) == "number" and nmath.max(n, 1 / 60) or 1 / 60
		end)
	end
	lib.task = {
		wait = wait_("task.wait"),
		spawn = builtin("task.spawn", function(f, ...) return spawnThread("task.spawn", nil, f, ...) end),
		defer = builtin("task.defer", function(f, ...) return spawnThread("task.defer", 0, f, ...) end),
		delay = builtin("task.delay", function(t, f, ...) return spawnThread("task.delay", plain(t, "number") or 0, f, ...) end),
		cancel = builtin("task.cancel", function(co)
			emit("task.cancel(" .. ser(co) .. ")")
			for k = #W.queue, 1, -1 do
				if W.queue[k].co == co then ntable.remove(W.queue, k) end
			end
		end),
		synchronize = builtin("task.synchronize", function() emit("task.synchronize()") end),
		desynchronize = builtin("task.desynchronize", function() emit("task.desynchronize()") end),
	}

	local dinfo = debug.info
	lib.debug = {
		traceback = builtin("debug.traceback", function(a, b)
			local msg = ntype(a) == "thread" and b or a
			return (msg and ntostring(plain(msg, "string")) .. "\n" or "") .. "Script:1\n"
		end),
		info = builtin("debug.info", function(a, b, c)
			local thread, target, what = nil, a, b
			if ntype(a) == "thread" then thread, target, what = a, b, c end
			if ntype(target) == "function" and FN[target] or info(target) then
				local short = (FN[target] or ""):match("[^.]*$")
				local out = {}
				for k = 1, #what do
					local ch = what:sub(k, k)
					if ch == "s" then out[#out + 1] = "[C]" elseif ch == "l" then out[#out + 1] = -1 elseif ch == "n" then out[#out + 1] = short
					elseif ch == "f" then out[#out + 1] = target elseif ch == "a" then out[#out + 1] = 0 out[#out + 1] = true end
				end
				return ntable.unpack(out)
			end
			if thread then return dinfo(thread, target, what) end
			if ntype(target) == "number" then target += 1 end
			local r = ntable.pack(npcall(dinfo, target, what))
			if not r[1] then nerror("invalid argument #1 to 'info'", 0) end
			for k = 2, r.n do
				if ntype(r[k]) == "string" then r[k] = r[k]:gsub('^%[string "(.*)"%]$', "%1") end
			end
			return ntable.unpack(r, 2, r.n)
		end),
		profilebegin = builtin("debug.profilebegin", function() end),
		profileend = builtin("debug.profileend", function() end),
		setmemorycategory = builtin("debug.setmemorycategory", function() end),
		resetmemorycategory = builtin("debug.resetmemorycategory", function() end),
		getmemorycategory = builtin("debug.getmemorycategory", function() return "Default" end),
	}
	lib.debug.getinfo = builtin("debug.getinfo", function(f)
		local target = ntype(f) == "number" and f + 1 or f
		if FN[target] or info(target) then return { source = "=[C]", short_src = "[C]", what = "C", currentline = -1, name = FN[target], nups = 0, numparams = 0, is_vararg = 1, func = target } end
		local s, l, n, a, v, fn = dinfo(target, "slnaf")
		return { source = "=" .. ntostring(s), short_src = ntostring(s), what = "Lua", currentline = l, name = n, nups = 0, numparams = a, is_vararg = v and 1 or 0, func = fn }
	end)

	-- type inspection --
	local TYPE_AS = { number = "number", string = "string", boolean = "boolean", ["function"] = "function", table = "table" }
	local function typeName(v, precise)
		local i = info(v)
		if not i then return nil end
		if i.ty == "any" then
			return sym({ expr = (precise and "typeof(" or "type(") .. i.expr .. ")", ty = "string", val = "table" })
		end
		return TYPE_AS[i.ty] or (precise and i.ty or "userdata")
	end
	backing.type = builtin("type", function(...)
		if nselect("#", ...) == 0 then nerror("missing argument #1", 0) end
		local v = ...
		return typeName(v, false) or ntype(v)
	end)
	backing.typeof = builtin("typeof", function(v)
		return typeName(v, true) or ntype(v)
	end)
	backing.tostring = builtin("tostring", function(v)
		local i = info(v)
		if not i then
			return ntostring(v)
		end
		if i.ty == "string" then return v end
		if i.const or i.unique then return ntostring(v) end
		return sym({ expr = "tostring(" .. i.expr .. ")", ty = "string", val = ntostring(v) })
	end)
	backing.tonumber = builtin("tonumber", function(v, base)
		local i = info(v)
		if not i then return ntonumber(v, base) end
		if i.ty == "number" then return v end
		return sym({ expr = "tonumber(" .. serArgs(v, base) .. ")", ty = "number", val = ntonumber(plain(v, "string")) or 1, nullable = true })
	end)

	-- output, errors --
	for _, name in { "print", "warn", "printidentity" } do
		backing[name] = builtin(name, function(...) emit(name .. "(" .. serArgs(...) .. ")") end)
	end
	backing.error = builtin("error", function(e, level)
		if ntype(e) == "string" then
			local x = cur()
			x.lastError = e
			if level == 0 then nerror(e, 0) end
			nerror(e, (ntonumber(level) or 1) + 1)
		end
		nerror(info(e) and plain(e, "string") or e, 0)
	end)
	backing.assert = builtin("assert", function(...)
		local v, m = ...
		if nselect("#", ...) == 0 then nerror("missing argument #1", 0) end
		local i = info(v)
		if i and i.ty == "boolean" then i.val = true end -- a guard: carry on by default
		if not truth(v) then nerror(m == nil and "assertion failed!" or plain(m, "string"), 0) end
		return ...
	end)
	local function after(ok, ...)
		if ok then return true, ... end
		local e = ...
		if ntype(e) == "userdata" and not S[e] then e = ntostring(e) end -- raised by the host
		return false, cleanError(e)
	end
	backing.pcall = builtin("pcall", function(f, ...)
		if info(f) then return true, f(...) end
		return after(npcall(f, ...))
	end)
	backing.ypcall = backing.pcall
	backing.xpcall = builtin("xpcall", function(f, h, ...)
		if info(f) then return true, f(...) end
		return xpcall(f, function(e) return h(cleanError(e)) end, ...)
	end)

	-- tables and iteration --
	local function realTable(t)
		if t == env then return backing end
		return t
	end
	backing.next = builtin("next", function(t, k)
		if info(t) then
			S[t].iter = k ~= nil and S[t].iter or iterate(t, "pairs")
			return S[t].iter()
		end
		return nnext(realTable(t), k)
	end)
	backing.pairs = builtin("pairs", function(t)
		if info(t) then return iterate(t, "pairs"), t, nil end
		if t == nil then nerror("invalid argument #1 to 'pairs' (table expected, got nil)", 0) end
		return pairs(realTable(t))
	end)
	backing.ipairs = builtin("ipairs", function(t)
		if info(t) then return iterate(t, "ipairs"), t, 0 end
		if t == nil then nerror("invalid argument #1 to 'ipairs' (table expected, got nil)", 0) end
		return ipairs(t)
	end)
	backing.select = builtin("select", function(n, ...) return nselect(plain(n, "number"), ...) end)
	backing.unpack = lib.table.unpack
	backing.rawget = builtin("rawget", function(t, k)
		if info(t) then return index(t, k) end
		return rawget(realTable(t), k)
	end)
	backing.rawset = builtin("rawset", function(t, k, v)
		if info(t) then newindex(t, k, v) return t end
		if t == env then t[k] = v return t end
		return rawset(t, k, v)
	end)
	backing.rawequal = builtin("rawequal", function(a, b) return rawequal(a, b) end)
	backing.rawlen = builtin("rawlen", function(t) return info(t) and 1 or rawlen(t) end)
	backing.newproxy = builtin("newproxy", function(m) return newproxy(m and true or false) end)
	backing.setmetatable = builtin("setmetatable", function(t, m)
		if info(t) then nerror("invalid argument #1 to 'setmetatable' (table expected, got userdata)", 0) end
		return setmetatable(t, m)
	end)
	backing.getmetatable = builtin("getmetatable", function(t)
		if info(t) or ntype(t) == "string" then return "The metatable is locked" end
		if t == env then return nil end
		return rawmt(t)
	end)
	backing.collectgarbage = builtin("collectgarbage", function(o) return o == "count" and 2048 or 0 end)
	backing.gcinfo = builtin("gcinfo", function() return 2048 end)
	backing.time = builtin("time", function() return sym({ expr = "time()", ty = "number", val = W.now - 900 }) end)
	backing.tick = builtin("tick", function() return sym({ expr = "tick()", ty = "number", val = 1798000000 + W.now }) end)
	backing.elapsedTime = builtin("elapsedTime", function() return sym({ expr = "elapsedTime()", ty = "number", val = W.now }) end)
	backing.wait = wait_("wait")
	backing.spawn = builtin("spawn", function(f) spawnThread("spawn", nil, f) end)
	backing.Spawn = backing.spawn
	backing.delay = builtin("delay", function(t, f) spawnThread("delay", plain(t, "number") or 0, f) end)
	backing.version = builtin("version", function() return "0.700.0.7000000" end)
	backing.settings = builtin("settings", function() return anyOf("settings()") end)
	backing.UserSettings = builtin("UserSettings", function() return anyOf("UserSettings()") end)
	backing._VERSION = "Luau"
	for name, t in lib do backing[name] = t end
	if ntype(vector) == "table" then
		local vlib = {}
		for name, f in vector do vlib[name] = f end
		backing.vector = vlib
	end

	-- environments --
	local envOf = setmetatable({}, { __mode = "k" })
	backing.getfenv = builtin("getfenv", function(f)
		if ntype(f) == "function" and envOf[f] then return envOf[f] end
		return env
	end)
	backing.setfenv = builtin("setfenv", function(f, t)
		if ntype(f) == "function" and not FN[f] then
			envOf[f] = t
			setfenv(f, t)
			return f
		end
		if ntype(f) == "number" and f >= 1 then npcall(setfenv, f + 1, t) end
		return f
	end)
	backing.loadstring = builtin("loadstring", function(source, chunk)
		return W.load(source, chunk)
	end)
	backing.load = backing.loadstring
	backing.require = builtin("require", function(m)
		local i = info(m)
		return finish("require(" .. ser(m) .. ")", i and i.name or "module")
	end)

	-- code loading -----------------------------------------------------------------
	local function compile(source, name)
		local cache = opts.codeCache
		local entry = cache[source]
		if not entry then
			entry = {}
			local okO, eO = npcall(luau.compile, source)
			if not okO then
				entry.err = cleanError(ntostring(eO)):gsub("^%s*:(%d+)", name .. ":%1")
			else
				local ok, code, light, tokens = npcall(rewrite.rewrite, source, opts.fast)
				if ok then
					entry.light, entry.tokens = light, tokens
					if npcall(luau.compile, rewrite.PRELUDE .. code) then
						entry.code = rewrite.PRELUDE .. code
					elseif npcall(luau.compile, code) then
						entry.code = code -- main chunk is at the local limit: hooks resolve as globals
					end
				end
				if not entry.code then
					entry.code, entry.raw = source, true
					note("operators could not be instrumented in one chunk; it ran natively")
				end
			end
			cache[source] = entry
		end
		if entry.err then return nil, entry.err, entry end
		local ok, f = npcall(luau.load, entry.code, { debugName = "=" .. name, environment = {}, injectGlobals = false, codegenEnabled = false })
		if not ok then return nil, cleanError(ntostring(f)), entry end
		setfenv(f, env) -- the exact table, so nothing from the host is copied in
		return f, nil, entry
	end
	W.compile = compile

	function W.load(source, chunk)
		local i = info(source)
		if i then
			if ntype(i.body) == "string" and not i.library then
				source = i.body
			else
				local name = i.url and i.url:gsub("[?#].*$", ""):match("([%a][%w_%-]*)%.?%a*/?$")
				return sym({ expr = "loadstring(" .. i.expr .. ")", ty = "function", hint = name and name ~= "main" and name ~= "source" and name or "library" }), nil
			end
		end
		if ntype(source) ~= "string" then
			if ntype(source) == "function" then return source end
			nerror("invalid argument #1 to 'loadstring' (string expected, got " .. ntype(source) .. ")", 0)
		end
		if source:sub(1, 1) == "\27" then
			W.stages[#W.stages + 1] = { source = source, bytecode = true }
			note("the script loaded raw bytecode")
			return nil, "bytecode is not supported"
		end
		local f, err, entry = compile(source, ntype(chunk) == "string" and chunk:gsub("^[=@]", ""):sub(1, 60) or "Script")
		if not W.stageSeen then W.stageSeen = {} end
		if #source > 60 and not W.stageSeen[source] then
			W.stageSeen[source] = true
			W.stages[#W.stages + 1] = { source = source, light = entry.light, err = err, url = i and i.url }
		end
		if not f then
			return nil, err
		end
		return f
	end

	-- instances ------------------------------------------------------------------------
	function getService(name)
		local s = W.services[name]
		if s then return s end
		local c = api.classes[name]
		if not c or not c.service then nerror("'" .. ntostring(name) .. "' is not a valid Service name", 0) end
		local expr = name == "Workspace" and "workspace" or name
		s = instance(name, expr, { name = name, unique = true })
		W.services[name] = s
		S[s].props.Parent = backing.game
		if name ~= "Workspace" then
			W.names[name] = nmath.max(W.names[name] or 0, 1)
			W.declared[#W.declared + 1] = name
		end
		return s
	end
	METHODS.GetService = function(self, i, name)
		if i.class ~= "DataModel" then return false end
		return true, getService(plain(name, "string"))
	end
	METHODS.FindService = METHODS.GetService
	METHODS.IsLoaded = function(self, i)
		return true, sym({ expr = atom(self) .. ":IsLoaded()", ty = "boolean", val = true })
	end
	METHODS.IsA = function(self, i, class)
		class = plain(class, "string")
		if i.created or i.unique then return true, api.isA(i.class, class) end
		return true, sym({ expr = atom(self) .. ":IsA(" .. quote(class) .. ")", ty = "boolean", val = i.class ~= nil and api.isA(i.class, class) })
	end
	local function find(method, byClass)
		return function(self, i, name, second)
			local n = plain(name, "string")
			if i.created and i.created ~= "clone" and ntype(n) == "string" then
				local kid = i.kids and i.kids[n]
				if kid then return true, kid end
				if method ~= "WaitForChild" then return true, nil end
			end
			local cacheKey = method .. ":" .. n
			local expr = atom(self) .. ":" .. method .. "(" .. ser(name) .. (second ~= nil and ", " .. ser(second) or "") .. ")"
			local x = cur()
			x.found = x.found or {}
			local hit = x.found[self] and x.found[self][cacheKey]
			if hit then return true, hit end
			local v = finish(expr, n == "" and "child" or n, function(var)
				return instance(byClass and n or CHILD_CLASS[n], var, { name = byClass and nil or n, nullable = method ~= "WaitForChild" or second ~= nil })
			end)
			x.found[self] = x.found[self] or {}
			x.found[self][cacheKey] = v
			return true, v
		end
	end
	for _, m in { "FindFirstChild", "WaitForChild", "FindFirstAncestor", "FindFirstDescendant" } do METHODS[m] = find(m) end
	for _, m in { "FindFirstChildOfClass", "FindFirstChildWhichIsA", "FindFirstAncestorOfClass", "FindFirstAncestorWhichIsA" } do METHODS[m] = find(m, true) end
	local function list(method, hint, elem)
		return function(self, i)
			if i.created and i.created ~= "clone" and method ~= "GetPlayers" then
				local out = {}
				for _, k in i.kidList or {} do out[#out + 1] = k end
				return true, out
			end
			return true, sym({ expr = atom(self) .. ":" .. method .. "()", ty = "table", elem = elem or "Instance" })
		end
	end
	METHODS.GetPlayers = list("GetPlayers")
	METHODS.GetChildren = list("GetChildren")
	METHODS.GetDescendants = list("GetDescendants")
	METHODS.Clone = function(self, i)
		return true, finish(atom(self) .. ":Clone()", (i.name or i.class or "clone"), function(n)
			local props = {}
			for k, v in i.props do
				if k ~= "Parent" and not (S[v] and (S[v].parent or S[v].ty == "RBXScriptSignal")) then props[k] = v end
			end
			return instance(i.class, n, { name = i.name, created = i.created and "clone", props = props })
		end)
	end
	METHODS.GetPropertyChangedSignal = function(self, i, name)
		return true, sym({ expr = atom(self) .. ":GetPropertyChangedSignal(" .. ser(name) .. ")", ty = "RBXScriptSignal", params = {} })
	end
	METHODS.GetAttributeChangedSignal = function(self, i, name)
		return true, sym({ expr = atom(self) .. ":GetAttributeChangedSignal(" .. ser(name) .. ")", ty = "RBXScriptSignal", params = {} })
	end
	METHODS.GetAttribute = function(self, i, name)
		local a = i.attributes and i.attributes[real(name)]
		if a ~= nil then return true, a end
		return true, anyOf(atom(self) .. ":GetAttribute(" .. ser(name) .. ")", { nullable = true, fork = true })
	end
	METHODS.SetAttribute = function(self, i, name, value)
		emit(atom(self) .. ":SetAttribute(" .. serArgs(name, value) .. ")")
		i.attributes = i.attributes or {}
		i.attributes[real(name)] = value
		return true
	end
	METHODS.GetFullName = function(self, i)
		return true, sym({ expr = atom(self) .. ":GetFullName()", ty = "string", val = plain(index(self, "Name"), "string") })
	end
	-- HTTP
	local LIBRARY = { "rayfield", "sirius%.menu", "orion", "fluent", "linoria", "kavo", "obsidian", "windui", "mercury", "venyx", "wally", "uilib", "ui%-lib", "material" }
	local function download(url, expr)
		url = plain(url, "string")
		if url ~= "" and not W.urls[url] then
			W.urls[url] = true
			W.urls[#W.urls + 1] = url
		end
		local library = false
		for _, p in LIBRARY do
			if url:lower():find(p) then library = true end
		end
		local body = not library and url ~= "" and W.fetch and W.fetch(url) or nil
		return sym({ expr = expr, ty = "string", val = body or MISSING_BODY, body = body, library = library, url = url })
	end
	METHODS.HttpGet = function(self, i, url)
		return true, download(url, atom(self) .. ":HttpGet(" .. ser(url) .. ")")
	end
	METHODS.HttpGetAsync = METHODS.HttpGet
	METHODS.GetAsync = function(self, i, url)
		if i.class ~= "HttpService" then return false end
		return true, download(url, "HttpService:GetAsync(" .. ser(url) .. ")")
	end
	METHODS.JSONEncode = function(self, i, v)
		local found = false
		local function strip(t, depth)
			if info(t) then
				found = true
				return plain(t, "string")
			elseif ntype(t) == "table" and depth < 20 then
				local o = {}
				for k, x in nnext, t do o[info(k) and plain(k, "string") or k] = strip(x, depth + 1) end
				return o
			elseif ntype(t) == "function" or ntype(t) == "userdata" or ntype(t) == "thread" then
				return nil
			end
			return t
		end
		local ok, s = npcall(serde.encode, "json", strip(v, 0))
		if not found and ok then return true, s end
		return true, sym({ expr = "HttpService:JSONEncode(" .. ser(v) .. ")", ty = "string", val = ok and s or "{}" })
	end
	METHODS.JSONDecode = function(self, i, s)
		local text = real(s)
		if ntype(text) == "string" and text ~= "" then
			local ok, v = npcall(serde.decode, "json", text)
			if ok and not (info(s) and not S[s].body) then return true, v end
			if not info(s) then nerror("Can't parse JSON", 0) end
		end
		return true, finish("HttpService:JSONDecode(" .. ser(s) .. ")", "data", function(n) return anyOf(n, { json = true }) end)
	end
	METHODS.GenerateGUID = function(self, i, braces)
		local g = "7F3C1E52-9A4B-4D1C-8F60-2B5D9E7A1C34"
		return true, braces == false and g or "{" .. g .. "}"
	end
	METHODS.GetTagged = list("GetTagged")
	METHODS.GetPlayerFromCharacter = function(self, i, c)
		return true, finish(atom(self) .. ":GetPlayerFromCharacter(" .. ser(c) .. ")", "player", function(n) return instance("Player", n, { nullable = true }) end)
	end
	METHODS.GetMouse = function(self, i)
		return true, finish(atom(self) .. ":GetMouse()", "mouse", function(n) return instance("PlayerMouse", n) end)
	end
	METHODS.GetNetworkPing = function(self) return true, sym({ expr = atom(self) .. ":GetNetworkPing()", ty = "number", val = 0.05 }) end
	-- parent tracking keeps FindFirstChild honest on objects the script built
	local setProperty = newindex
	newindex = function(self, key, value)
		setProperty(self, key, value)
		if real(key) == "Parent" and info(value) then
			local p = S[value]
			p.kids, p.kidList = p.kids or {}, p.kidList or {}
			p.kids[plain(index(self, "Name"), "string") or ""] = self
			p.kidList[#p.kidList + 1] = self
		end
	end

	backing.game = instance("DataModel", "game", { name = "Game", unique = true })
	S[backing.game].props.PlaceId = sym({ expr = "game.PlaceId", ty = "number", val = opts.placeId, adopt = true })
	for _, key in { "GameId", "CreatorId" } do
		S[backing.game].props[key] = sym({ expr = "game." .. key, ty = "number", val = KNOWN["DataModel." .. key], adopt = true })
	end
	backing.Game = backing.game
	backing.workspace = getService("Workspace")
	backing.Workspace = backing.workspace
	backing.script = instance("LocalScript", "script", { name = "LocalScript" })
	backing.plugin = nil

	local function make(name, creator)
		return function(class, parent)
			local c = plain(class, "string")
			local rec = api.classes[c]
			if not rec or not rec.creatable then nerror(fmt('Unable to create an Instance of type "%s"', ntostring(c)), 0) end
			return finish(name .. "(" .. (parent ~= nil and serArgs(class, parent) or ser(class)) .. ")", c, function(n) return instance(c, n, { created = true, name = c, unique = true }) end)
		end
	end
	backing.Instance = { new = builtin("Instance.new", make("Instance.new")), fromExisting = builtin("Instance.fromExisting", function(o)
		return finish("Instance.fromExisting(" .. ser(o) .. ")", "copy", function(n) return instance(S[o].class, n) end)
	end) }

	-- datatypes ---------------------------------------------------------------------------
	-- native form of an argument, looking inside tables; second result: all constant
	local function nativeArg(v, depth)
		if info(v) then return real(v), S[v].const == true end
		if ntype(v) == "table" and depth < 4 then
			local out, const = {}, true
			for k, x in nnext, v do
				local r, c = nativeArg(x, depth + 1)
				out[k], const = r, const and c
			end
			return out, const
		end
		return v, true
	end
	local function datatype(name)
		local native = rb[name]
		local t = {}
		return setmetatable(t, {
			__index = function(_, key)
				local ok, m = false, nil
				if native then ok, m = npcall(function() return native[key] end) end
				if native and (not ok or m == nil) then return nil end
				local full = name .. "." .. ntostring(key)
				if native and ntype(m) ~= "function" then
					local v = result(m, full, true)
					rawset(t, key, v)
					return v
				end
				local f = builtin(full, function(...)
					local n, const = nselect("#", ...), true
					local a = { ... }
					for k = 1, n do
						local v, c = nativeArg(a[k], 0)
						a[k], const = v, const and c
					end
					local expr = full .. "(" .. serArgs(...) .. ")"
					if native then
						local r = ntable.pack(npcall(m, ntable.unpack(a, 1, n)))
						if r[1] then return result(r[2], expr, const) end
						return sym({ expr = expr, ty = name, val = DEFAULT[name] and DEFAULT[name]() })
					end
					-- mutable parameter objects need a variable, the rest are plain constants
					if name:find("Params$") then return finish(expr, name, function(v) return sym({ expr = v, ty = name }) end) end
					local fields = name == "TweenInfo" and { "Time", "EasingStyle", "EasingDirection", "RepeatCount", "Reverses", "DelayTime" }
					local props = {}
					if fields then
						local given = { ... }
						local usual = { 1, enumItem("EasingStyle", "Quad"), enumItem("EasingDirection", "Out"), 0, false, 0 }
						for k, field in fields do props[field] = if given[k] == nil then usual[k] else given[k] end
					end
					return sym({ expr = expr, ty = name, props = props })
				end)
				rawset(t, key, f)
				return f
			end,
		})
	end
	for _, name in { "Vector3", "Vector2", "CFrame", "Color3", "UDim", "UDim2", "BrickColor", "NumberRange", "NumberSequence", "ColorSequence", "NumberSequenceKeypoint",
		"ColorSequenceKeypoint", "Rect", "Ray", "Region3", "Vector3int16", "Vector2int16", "Region3int16", "PhysicalProperties", "Faces", "Axes", "TweenInfo", "RaycastParams",
		"OverlapParams", "DateTime", "Font", "PathWaypoint", "DockWidgetPluginGuiInfo", "CatalogSearchParams", "FloatCurveKey", "RotationCurveKey", "Content", "SharedTable" } do
		backing[name] = datatype(name)
	end
	backing.Random = { new = builtin("Random.new", function(seed)
		local r = {}
		r.NextNumber = function(_, a, b) return (plain(a, "number") or 0) + rand() * ((plain(b, "number") or 1) - (plain(a, "number") or 0)) end
		r.NextInteger = function(_, a, b) return lib.math.random(a, b) end
		r.Shuffle = function() end
		r.Clone = function(self) return self end
		return r
	end) }
	W.Enum = sym({ expr = "Enum", ty = "Enums", const = true })
	backing.Enum = W.Enum
	setmetatable(S[W.Enum].props, { __index = function(t, name)
		local e = api.enums[name]
		if not e then
			if name == "GetEnums" then return nil end
			nerror(fmt('%s is not a valid member of "Enum"', ntostring(name)), 0)
		end
		local en = sym({ expr = "Enum." .. name, ty = "Enum", const = true })
		setmetatable(S[en].props, { __index = function(p, item)
			if item == "GetEnumItems" then
				return function()
					local out = {}
					for k, n in e.order do out[k] = enumItem(name, n) end
					return out
				end
			elseif item == "FromName" then
				return function(_, n) return e.items[n] and enumItem(name, n) or nil end
			elseif item == "FromValue" then
				return function(_, v)
					for n, value in e.items do
						if value == v then return enumItem(name, n) end
					end
				end
			end
			if not e.items[item] then nerror(fmt('%s is not a valid member of "Enum.%s"', ntostring(item), name), 0) end
			return enumItem(name, item)
		end })
		rawset(t, name, en)
		return en
	end })

	-- executor -----------------------------------------------------------------------------
	local function setPath(path, value)
		local t = backing
		local parts = path:split(".")
		for k = 1, #parts - 1 do
			if ntype(t[parts[k]]) ~= "table" then t[parts[k]] = {} end
			t = t[parts[k]]
		end
		if t[parts[#parts]] == nil then t[parts[#parts]] = value end
	end
	local G_ = GLOBALCALL
	local files = {}
	G_.identifyexecutor = function() return opts.executor, opts.executorVersion end
	G_.getexecutorname = G_.identifyexecutor
	G_.checkcaller = function() return sym({ expr = "checkcaller()", ty = "boolean", val = false }) end
	G_.getnamecallmethod = function() return sym({ expr = "getnamecallmethod()", ty = "string", val = "FireServer" }) end
	G_.newcclosure = function(f)
		if ntype(f) == "function" and not FN[f] then refOf(f).cclosure = true end
		return f
	end
	G_.newlclosure = function(f) return f end
	G_.clonefunction = function(f)
		if ntype(f) ~= "function" then return f end
		local copy = function(...) return f(...) end
		if FN[f] then FN[copy] = FN[f] end
		return copy
	end
	G_.cloneref = function(o) return o end
	G_.compareinstances = function(a, b) return rawequal(a, b) end
	G_.iscclosure = function(f) return FN[f] ~= nil or info(f) ~= nil or (REF[f] ~= nil and REF[f].cclosure == true) end
	G_.islclosure = function(f) return not G_.iscclosure(f) end
	G_.isexecutorclosure = function(f) return FN[f] == nil and info(f) == nil end
	G_.isourclosure, G_.checkclosure, G_.is_synapse_function = G_.isexecutorclosure, G_.isexecutorclosure, G_.isexecutorclosure
	G_.isreadonly = function(t) return ntype(t) == "table" and ntable.isfrozen(t) end
	G_.getthreadidentity = function() return 8 end
	G_.getidentity, G_.getthreadcontext = G_.getthreadidentity, G_.getthreadidentity
	G_.isluau = function() return true end
	G_.getfpscap = function() return 60 end
	G_.gethwid = function() return sym({ expr = "gethwid()", ty = "string", val = "00000000-0000-0000-0000-000000000000" }) end
	G_.gethui = function() return instance("Folder", "gethui()", { name = "HUI", unique = true }) end
	G_.isrbxactive = function() return sym({ expr = "isrbxactive()", ty = "boolean", val = true }) end
	G_.isgameactive = G_.isrbxactive
	G_.getrenv = function() return backing.__renv end
	G_.writefile = function(p, d)
		emit("writefile(" .. serArgs(p, d) .. ")")
		files[plain(p, "string")] = d
	end
	G_.appendfile = function(p, d)
		emit("appendfile(" .. serArgs(p, d) .. ")")
		local k = plain(p, "string")
		files[k] = (files[k] or "") .. d
	end
	G_.makefolder = function(p)
		emit("makefolder(" .. ser(p) .. ")")
		files[plain(p, "string")] = true
	end
	G_.delfile = function(p)
		emit("delfile(" .. ser(p) .. ")")
		files[plain(p, "string")] = nil
	end
	G_.isfile = function(p)
		if files[plain(p, "string")] ~= nil and not info(p) then return files[p] ~= true end
		return sym({ expr = "isfile(" .. ser(p) .. ")", ty = "boolean", val = false })
	end
	G_.isfolder = function(p)
		if files[plain(p, "string")] ~= nil and not info(p) then return files[p] == true end
		return sym({ expr = "isfolder(" .. ser(p) .. ")", ty = "boolean", val = false })
	end
	G_.readfile = function(p)
		local d = files[plain(p, "string")]
		if d ~= nil and d ~= true then return d end
		return sym({ expr = "readfile(" .. ser(p) .. ")", ty = "string", val = "" })
	end
	G_.listfiles = function(p) return sym({ expr = "listfiles(" .. ser(p) .. ")", ty = "table", elem = "any" }) end
	G_.loadfile = function(p) return W.load(G_.readfile(p)) end
	for _, name in { "getgc", "getinstances", "getnilinstances", "getscripts", "getloadedmodules", "getrunningscripts", "getconnections", "getmodules", "getactors", "getreg" } do
		local elem = (name == "getgc" or name == "getreg" or name == "getconnections") and "any" or "Instance"
		G_[name] = function(...) return sym({ expr = name .. "(" .. serArgs(...) .. ")", ty = "table", elem = elem }) end
	end
	local b64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	local function b64enc(s)
		s = plain(s, "string")
		return ((s:gsub(".", function(x)
			local r, b = "", x:byte()
			for k = 8, 1, -1 do r ..= (b % 2 ^ k - b % 2 ^ (k - 1) > 0 and "1" or "0") end
			return r
		end) .. "0000"):gsub("%d%d%d?%d?%d?%d?", function(x)
			if #x < 6 then return "" end
			local c = ntonumber(x, 2) + 1
			return b64:sub(c, c)
		end) .. ({ "", "==", "=" })[#s % 3 + 1])
	end
	local function b64dec(s)
		s = plain(s, "string"):gsub("[^%w%+/]", "")
		local out, acc, bits = {}, 0, 0
		for k = 1, #s do
			acc = acc * 64 + (b64:find(s:sub(k, k), 1, true) - 1)
			bits += 6
			if bits >= 8 then
				bits -= 8
				out[#out + 1] = nchar(acc // 2 ^ bits)
				acc %= 2 ^ bits
			end
		end
		return capture(concat(out))
	end
	for _, n in { "base64encode", "base64_encode", "crypt.base64encode", "crypt.base64.encode" } do G_[n] = b64enc end
	for _, n in { "base64decode", "base64_decode", "crypt.base64decode", "crypt.base64.decode" } do G_[n] = b64dec end
	local function httpRequest(name)
		return function(o)
			local url = ntype(o) == "table" and (o.Url or o.url) or nil
			local body
			if url then
				local u = plain(url, "string")
				if not W.urls[u] then
					W.urls[u] = true
					W.urls[#W.urls + 1] = u
				end
				local method = plain(o.Method or o.method or "GET", "string")
				if W.fetch and ntype(method) == "string" and method:upper() == "GET" then body = W.fetch(u) end
			end
			return finish(name .. "(" .. ser(o) .. ")", "response", function(n)
				local r = anyOf(n)
				local p = S[r].props
				p.StatusCode = sym({ expr = n .. ".StatusCode", ty = "number", val = 200 })
				p.Success = sym({ expr = n .. ".Success", ty = "boolean", val = true })
				p.Body = sym({ expr = n .. ".Body", ty = "string", val = body or "", body = body, url = url })
				return r
			end)
		end
	end
	for _, n in { "request", "http_request", "syn.request", "http.request", "fluxus.request" } do G_[n] = httpRequest(n) end
	local function original(name)
		return function(n) return sym({ expr = n, ty = "function", original = name }) end
	end
	G_.hookfunction = function(target, hook)
		if ntype(hook) == "function" and not FN[hook] then refOf(hook) end
		return finish("hookfunction(" .. serArgs(target, hook) .. ")", "old", original("hookfunction"))
	end
	G_.replaceclosure = G_.hookfunction
	G_.hookmetamethod = function(object, name, hook)
		if ntype(hook) == "function" and not FN[hook] then
			local ps = { { Name = "self", Type = { Category = "Class", Name = "Instance" } } }
			if plain(name, "string") ~= "__namecall" then ps[2] = { Name = "key", Type = { Category = "Primitive", Name = "string" } } end
			if plain(name, "string") == "__newindex" then ps[3] = { Name = "value" } end
			refOf(hook, ps)
		end
		return finish("hookmetamethod(" .. serArgs(object, name, hook) .. ")", "old", original("hookmetamethod"))
	end
	for path in EXECUTOR:gmatch("%S+") do
		local special = G_[path]
		setPath(path, builtin(path, special or function(...)
			local void = path:match("^set") or path:match("^mouse") or path:match("^key") or path:match("^fire") or path:match("^rconsole") or path:match("^console")
			if void then
				emit(path .. "(" .. serArgs(...) .. ")")
				return nil
			end
			return finish(path .. "(" .. serArgs(...) .. ")", (path:match("[^.]*$"):gsub("^get", "")))
		end))
	end

	-- global table: assignments are part of the dump
	local function tracked(name, store)
		return setmetatable({}, {
			__index = store,
			__newindex = function(_, k, v)
				if ntype(v) == "function" and not FN[v] then refOf(v, nil, name and name .. "." .. ntostring(k) or ntostring(k)) end
				local target = isName(k) and (name and name .. "." .. k or k) or (name or "getfenv()") .. "[" .. ser(k) .. "]"
				emit(target .. " = " .. ser(v))
				store[k] = v
			end,
			__iter = function() return nnext, store end,
		})
	end
	setmetatable(backing, { __index = function(_, k)
		if ntype(k) == "string" and not W.missing[k] then
			W.missing[k] = true
			W.missing[#W.missing + 1] = k
		end
		return nil
	end })
	env = tracked(nil, backing)
	local genv = tracked("getgenv()", backing)
	FN[genv] = "getgenv()"
	backing.getgenv = builtin("getgenv", function() return genv end)
	gtable, shared_ = tracked("_G", {}), tracked("shared", {})
	backing._G, backing.shared = gtable, shared_
	local renv = {}
	for _, k in { "print", "warn", "error", "pcall", "xpcall", "type", "typeof", "tostring", "tonumber", "pairs", "ipairs", "next", "select", "game", "workspace", "script", "Instance",
		"string", "table", "math", "task", "coroutine", "os", "debug", "bit32", "utf8", "buffer", "Enum", "Vector3", "CFrame", "require", "wait", "spawn", "delay", "_G", "shared" } do
		renv[k] = backing[k]
	end
	rawset(backing, "__renv", nil)
	backing.getrenv = builtin("getrenv", function() return renv end)
	W.env = env

	local hooks = { V, I, X, E, NE, LT, LE, GT, GE, N, L, Z, Y, F, G, B, K, M_ }
	backing.__catlog_rt = function() return ntable.unpack(hooks) end
	for k, name in { "__cV", "__cI", "__cX", "__cE", "__cNE", "__cLT", "__cLE", "__cGT", "__cGE", "__cN", "__cL", "__cZ", "__cY", "__cF", "__cG", "__cB", "__cK", "__cM" } do backing[name] = hooks[k] end
	W.info, W.real, W.builtins = info, real, FN
	return W
end

return M
