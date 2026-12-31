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
local simulate = require("./simulate")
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

-- Services present in a client before any script asks for them; the others are created by GetService.
local RUNNING_SERVICE = {}
for w in ([[Workspace Players Lighting ReplicatedStorage ReplicatedFirst StarterGui StarterPack StarterPlayer SoundService Chat
	TextChatService Teams RunService UserInputService ContextActionService GuiService TweenService CollectionService HttpService
	MarketplaceService TeleportService LocalizationService Debris PhysicsService CoreGui CorePackages RobloxReplicatedStorage
	ContentProvider InsertService VirtualInputManager VirtualUser GamepadService HapticService VRService TextService
	ProximityPromptService LogService ScriptContext Stats NetworkClient PathfindingService AnalyticsService AssetService
	BadgeService FriendService GroupService SocialService PolicyService MaterialService VoiceChatService Selection
	KeyframeSequenceProvider AnimationClipProvider AvatarEditorService MemStorageService PermissionsService
	NotificationService SharedTableRegistry StudioData Geometry TimerService TouchInputService TestService]]):gmatch("%S+") do
	RUNNING_SERVICE[w] = true
end

-- Values the environment pretends to have. Conditions on them are explored
-- both ways, so they only decide which path is the default one.
local KNOWN = {
	["Player.Name"] = "Player1", ["Player.DisplayName"] = "Player1", ["Player.UserId"] = 1, ["Player.AccountAge"] = 365,
	["Humanoid.Health"] = 100, ["Humanoid.MaxHealth"] = 100, ["Humanoid.WalkSpeed"] = 16, ["Humanoid.JumpPower"] = 50,
	["Humanoid.JumpHeight"] = 7.2, ["Workspace.Gravity"] = 196.2, ["Camera.FieldOfView"] = 70, ["Camera.NearPlaneZ"] = -0.1, ["Camera.ViewportSize"] = rb.Vector2.new(1920, 1080), ["Lighting.ClockTime"] = 14,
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
Drawing.new Drawing.clear actors.getactors filtergc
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
		strings = {}, nstrings = 0, upvalues = setmetatable({}, { __mode = "k" }), stores = {}, meta = setmetatable({}, { __mode = "k" }), locked = setmetatable({}, { __mode = "k" }), texts = {}, vectors = {}, declared = {}, queue = {}, now = 1000, resumes = 0, notes = {},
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
	-- `W.TICKS` loop turns in packed code, which counts them itself (see rewrite.luau)
	local function budget(turns)
		ticks += turns
		do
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
	local pending = 0
	local function L(turns)
		if turns then return budget(turns) end
		pending += 1
		if pending < 512 then return true end
		pending = 0
		return budget(512)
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

	local result
	function result(val, expr, const, compound)
		-- constants fold to real values, anything else stays symbolic
		local t = ntypeof(val)
		if const and (t == "number" or t == "string" or t == "boolean" or t == "nil") then return val end
		if t == "table" and const then -- e.g. the Keypoints of a sequence
			local out = {}
			for k, v in val do out[k] = result(v, fmt("%s[%s]", expr, ntostring(k)), true) end
			return out
		end
		if #expr > 110 and not const then -- long formulas get a variable instead of being repeated
			local name = W.alloc("value")
			emit(expr, name, true)
			expr, compound = name, false
		end
		if t == "Vector3" and const and W.light then
			local key = fmt("%.9g,%.9g,%.9g", val.X + 0, val.Y + 0, val.Z + 0):gsub("%-0,", "0,"):gsub("%-0$", "0")
			local hit = W.vectors[key]
			if not hit then
				hit = sym({ expr = #expr > 60 and ser(val) or expr, ty = t, val = val, const = true, compound = compound })
				W.vectors[key] = hit
			end
			return hit
		end
		if t == "userdata" or ntype(val) == "userdata" then return sym({ expr = expr, ty = t, val = val, const = const, compound = compound }) end
		return sym({ expr = expr, ty = t, val = val, compound = compound })
	end

	local function isConst(v)
		local i = info(v)
		return not i or i.const
	end

	local index, newindex, iterate
	local sim = nil
	-- one set of metamethods for every symbol of this world
	local shared = {
		__call = function(self, ...) return call(self, ...) end,
		__tostring = function(u)
			local i = S[u]
			local v = i.val
			if ntype(v) == "string" or ntype(v) == "number" or ntype(v) == "boolean" then return ntostring(v) end
			if i.ty == "UDim2" and v ~= nil then return fmt("{%s, %s}, {%s, %s}", ntostring(v.X.Scale), ntostring(v.X.Offset), ntostring(v.Y.Scale), ntostring(v.Y.Offset)) end
			if v ~= nil and not S[v] then return ntostring(v) end
			if i.ty == "EnumItem" or i.ty == "Enum" then return i.expr end
			if i.ty == "Instance" then return plain(index(u, "Name"), "string") end
			return i.expr
		end,
		__len = function(u)
			local i = S[u]
			return (ntype(i.val) == "string" or ntype(i.val) == "table") and #i.val or i.len or 1
		end,
		__iter = function(self) return iterate(self, "") end,
		__unm = function(u)
			local ok, v = npcall(function() return -real(u) end)
			return result(ok and v or -1, "-" .. atom(u), S[u].const, true)
		end,
		__concat = function(a, b)
			return result(plain(a, "string") .. plain(b, "string"), operand(a) .. " .. " .. operand(b), isConst(a) and isConst(b), true)
		end,
		__metatable = "The metatable is locked",
	}
	for name, op in META_ARITH do
		shared[name] = function(a, b)
			local ok, v = npcall(op[2], plain(a, S[a] and S[a].ty == "any" and "number"), plain(b, S[b] and S[b].ty == "any" and "number"))
			return result(ok and v or 1, operand(a) .. " " .. op[1] .. " " .. operand(b), isConst(a) and isConst(b), true)
		end
	end
	function sym(i)
		i.props = i.props or {}
		local u = newproxy(true)
		local mt = rawmt(u)
		S[u] = i
		i.u = u
		mt.__index, mt.__newindex = index, newindex
		for name, f in shared do mt[name] = f end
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
		if i.ty == "boolean" then
			local yes = decide(i.expr, i.val and true or false, site, i.neg)
			if yes and i.learn then i.learn() end
			return yes
		end
		if i.fork or i.nullable then return decide(i.expr, i.val ~= false and i.default ~= false, site) and v or false end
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
				return sym({ expr = i.expr, ty = "boolean", val = i.val ~= false and i.default ~= false, compound = false, isnil = true, neg = nil, eq = op, full = e }), op == " == "
			end
			-- `(a == b) == true`, the way a VM tests a comparison
			local flag, truthy = ia and ia.ty == "boolean" and not ib and ia or ib and ib.ty == "boolean" and not ia and ib or nil, nil
			if flag then truthy = if flag == ia then b else a end
			if flag and ntype(truthy) == "boolean" then
				if truthy == (op == " == ") then return flag.u end
				return sym({ expr = flag.neg or "not (" .. flag.expr .. ")", ty = "boolean", val = not flag.val, compound = true, neg = flag.expr })
			end
			-- values of different types are never equal; a VM compares every callee with its own helpers
			local function kindOf(v, i)
				if not i then return ntype(v) end
				if i.ty == "Instance" and not i.class then return nil end -- `v.Transparency` of an unknown object
				return i.ty ~= "any" and i.ty ~= "nil" and i.ty or nil
			end
			local ka, kb = kindOf(a, ia), kindOf(b, ib)
			if ka and kb and (ka ~= kb or ka == "function" and not (ia and ib)) then return op == " ~= " end
			if not ia and FN[a] or not ib and FN[b] then return op == " ~= " end -- nobody compares a value of the game with `getfenv` but a VM
			if ia and ib and ia.unique and ib.unique then return (op == " ~= ") end
			if ia and ib and ia.ty == "function" and ib.ty == "function" and ia.member_ and ib.member_ then return (ia.member_ == ib.member_) == (op == " == ") end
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
	-- in packed code the third argument says that the result is used as a condition
	local function E(a, b, test)
		if ntype(a) ~= "userdata" and ntype(b) ~= "userdata" then return a == b end
		if rawequal(a, b) then return true end
		local v, negate = compare(" == ", a, b, eqTest)
		if negate then -- `x == nil` is the negation of the truth of x
			return not truth(v)
		end
		return if test then V(v) else v
	end
	local function Sy(v) return ntype(v) == "userdata" end
	local function NE(a, b, test)
		if ntype(a) ~= "userdata" and ntype(b) ~= "userdata" then return a ~= b end
		if rawequal(a, b) then return false end
		local v = compare(" ~= ", a, b, function(p, q) return p ~= q end)
		return if test then V(v) else v
	end
	-- written out four times: a VM calls these for every instruction
	local function lt(a, b) return a < b end
	local function le(a, b) return a <= b end
	local function gt(a, b) return a > b end
	local function ge(a, b) return a >= b end
	local function LT(a, b, test)
		if ntype(a) ~= "userdata" and ntype(b) ~= "userdata" then return a < b end
		local v = compare(" < ", a, b, lt)
		return if test then V(v) else v
	end
	local function LE(a, b, test)
		if ntype(a) ~= "userdata" and ntype(b) ~= "userdata" then return a <= b end
		local v = compare(" <= ", a, b, le)
		return if test then V(v) else v
	end
	local function GT(a, b, test)
		if ntype(a) ~= "userdata" and ntype(b) ~= "userdata" then return a > b end
		local v = compare(" > ", a, b, gt)
		return if test then V(v) else v
	end
	local function GE(a, b, test)
		if ntype(a) ~= "userdata" and ntype(b) ~= "userdata" then return a >= b end
		local v = compare(" >= ", a, b, ge)
		return if test then V(v) else v
	end
	local function N(v)
		if ntype(v) == "userdata" and S[v] then return nmath.clamp(plain(v, "number"), -3, 3) end
		return v
	end

	local function M_(s, name, ...)
		if ntype(s) == "string" then return wrapNative.string[name](s, ...) end
		return s[name](s, ...)
	end
	local MAX_KEYS = 200
	-- `t[k]` with a key only the game knows: every entry is a path of its own,
	-- so `games[game.PlaceId]` and `commands[message]` show all of them
	local function K(t, k)
		if ntype(k) ~= "userdata" or ntype(t) ~= "table" then return t[k] end
		local i = S[k]
		if not i or i.const or ntype(i.val) == "userdata" or i.val == nil and i.ty ~= "string" and i.ty ~= "any" then return t[k] end
		local v = rawget(t, k)
		if v == nil and i.val ~= nil then v = t[i.val] end
		if v ~= nil or rawmt(t) or rawlen(t) > 0 then return v end
		local keys, kind, same, mixed = {}, i.val == nil and "string" or ntype(i.val), nil, false
		for key, value in nnext, t do
			if ntype(key) == kind then
				keys[#keys + 1] = key
				if same == nil then same = value elseif same ~= value then mixed = true end
			end
		end
		if #keys == 0 then return nil end
		ntable.sort(keys)
		local first = i.adopt and keys[1] or nil -- the script names the games it wants: be in one by default
		i.adopt = nil
		if #keys > 1 and not mixed and ntype(same) ~= "table" and ntype(same) ~= "function" then
			-- a list of allowed ids: one question, showing the whole list
			return decide("(" .. ser(t) .. ")[" .. operand(k) .. "]", first ~= nil) and same or nil
		end
		for n = 1, nmath.min(#keys, MAX_KEYS) do
			local key = keys[n]
			if decide(operand(k) .. " == " .. ser(key), key == first, nil, operand(k) .. " ~= " .. ser(key)) then
				if first then i.val = key end
				return t[key]
			end
		end
		return nil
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
			local parts, n, len = {}, 0, rawlen(v)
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
		Ray = function() return rb.Ray.new(rb.Vector3.new(0, 10, 0), rb.Vector3.new(0, 0, -1)) end, NumberRange = function() return rb.NumberRange.new(0, 0) end,
		NumberSequence = function() return rb.NumberSequence.new(0) end, ColorSequence = function() return rb.ColorSequence.new(rb.Color3.new(1, 1, 1)) end,
		PhysicalProperties = function() return rb.PhysicalProperties.new(0.7, 0.3, 0.5) end, Region3 = function() return rb.Region3.new(rb.Vector3.new(0, 0, 0), rb.Vector3.new(1, 1, 1)) end,
	}
	local function typed(vt, expr, val, extra)
		local i = extra or {}
		i.expr = expr
		local cat, name = vt and vt.Category, vt and vt.Name
		if name and name:sub(-1) == "?" then
			name = name:sub(1, -2)
			if i.nullable == nil then i.nullable = true end
		end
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
			i.ty, i.val = name, ntypeof(val) == name and val or DEFAULT[name]()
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
			local o = i.owner and S[i.owner]
			if W.light and o and o.tween and o.tween.ends and o.tween.ends < nmath.huge then
				emit(expr .. "()")
				W.pause(nmath.max(o.tween.ends - W.now, 0) + 0.001)
				return o.props.PlaybackState
			end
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
		return finish(expr .. "(" .. funcArgs(...) .. ")", "connection", function(n)
			local out = sym({ expr = n, ty = "RBXScriptConnection" })
			sim.connect(i, out, f, method == "Once")
			return out
		end)
	end

	-- the host refuses plain tables and functions where it wants a string, without looking inside them
	local PRIMITIVE = { string = "string", int = "number", int64 = "number", float = "number", double = "number", bool = "bool" }
	local function misfit(vt, v)
		local t = ntype(v)
		if not vt or v == nil or t == "userdata" and S[v] then return nil end
		local want = vt.Category == "Primitive" and PRIMITIVE[vt.Name] or vt.Category == "Class" and "Object" or nil
		if want == "Object" or want and (t == "table" or t == "function" or t == "userdata" or t == "thread") then return want end
		return nil
	end
	-- values a property of this type can never hold
	local function badValue(vt, v)
		local want = misfit(vt, v)
		if want or v == nil or not vt then return want end
		local t = ntype(v)
		if vt.Category == "DataType" and DEFAULT[vt.Name] and (t ~= "userdata" or ntypeof(v) == "userdata" and not S[v]) then return vt.Name end
		if vt.Category == "Primitive" and PRIMITIVE[vt.Name] == "number" and (t == "boolean" or t == "string" and not ntonumber(v)) then return "number" end
		return nil
	end
	local function hasTag(member, tag) return member.Tags ~= nil and ntable.find(member.Tags, tag) ~= nil end
	local function checkArgs(member, ...)
		local first = member and member.Parameters and member.Parameters[1]
		if first and nselect("#", ...) == 0 and first.Default == nil and first.Type and first.Type.Name:sub(-1) ~= "?" and first.Type.Name ~= "Tuple" and first.Type.Name ~= "Variant" then
			nerror("Argument 1 missing or nil", 0)
		end
		for k, p in member and member.Parameters or {} do
			if k > nselect("#", ...) then break end
			local want = misfit(p.Type, (nselect(k, ...)))
			if want then nerror(fmt("Unable to cast %s to %s", ntype((nselect(k, ...))) == "table" and "Dictionary" or "value", want), 0) end
		end
	end

	local RISKY = { InvokeServer = true, InvokeClient = true, HttpGet = true, HttpPost = true, JSONDecode = true, GetObjects = true, LoadLibrary = true, Teleport = true }
	local function methodCall(self, i, name, ...)
		if RISKY[name] or ntype(name) == "string" and name:sub(-5) == "Async" then W.risks += 1 end
		if i.ty == "RBXScriptSignal" and (name == "Connect" or name == "Once" or name == "Wait" or name == "ConnectParallel" or name == "connect" or name == "wait") then
			return signalCall(self, i, name == "connect" and "Connect" or name == "wait" and "Wait" or name, ...)
		end
		if i.ty == "Instance" then checkArgs(i.class and api.member(i.class, name) or api.anyMethod[name], ...) end
		if METHODS[name] then
			local r = ntable.pack(METHODS[name](self, i, ...))
			if r[1] then return ntable.unpack(r, 2, r.n) end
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
			if name == "ToHex" and i.ty == "Color3" then return result(i.val:ToHex():lower(), base .. ":ToHex()", const) end
			if name == "FuzzyEq" and ntypeof(a[1]) == ntypeof(i.val) and (i.ty == "Vector3" or i.ty == "Vector2" or i.ty == "CFrame") then
				local eps = ntonumber(a[2]) or 1e-5
				local p = i.ty == "CFrame" and { i.val:GetComponents() } or { i.val.X, i.val.Y, i.ty == "Vector3" and i.val.Z or 0 }
				local q = i.ty == "CFrame" and { a[1]:GetComponents() } or { a[1].X, a[1].Y, i.ty == "Vector3" and a[1].Z or 0 }
				local same = true
				for k, x in p do same = same and nmath.abs(x - q[k]) <= eps * (1 + nmath.abs(x)) end
				return result(same, base .. ":FuzzyEq(" .. serArgs(...) .. ")", const)
			end
			local r = ntable.pack(npcall(function() return i.val[name](i.val, ntable.unpack(a)) end))
			if r[1] then
				local expr = base .. ":" .. name .. "(" .. serArgs(...) .. ")"
				if r.n == 2 then return result(r[2], expr, const) end
				if not const then -- several results: declare them together
					local names = {}
					for k = 2, r.n do names[k - 1] = alloc(name:gsub("^Get", ""):gsub("^To", "") .. k - 1) end
					emit(expr, concat(names, ", "))
					for k = 2, r.n do r[k] = result(r[k], names[k - 1]) end
				end
				return ntable.unpack(r, 2, r.n)
			end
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

	local defaults = opts.codeCache
	local function nativeDefault(class, key)
		local id = "\0" .. class .. "." .. key
		if defaults[id] == nil then
			local ok, v = npcall(function() return rb.Instance.new(class)[key] end)
			defaults[id] = { ok and ntypeof(v) ~= "Instance" and v or nil }
			if ok and v == false then defaults[id][1] = false end
		end
		return defaults[id][1]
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
		if i.since and i.created == true and W.light then -- unanchored parts fall
			local v = sim.read(self, i, key)
			if v ~= nil then return v end
		end
		if key == "DistributedGameTime" and i.class == "Workspace" and W.light and hit == nil then return W.now - 900 end -- a clock guards watch advance
		if hit ~= nil then return hit end
		if i.shared or i.curve or i.font or i.closed then return nil end
		if i.created == true and ntype(key) == "string" then
			local v = sim.read(self, i, key)
			if v ~= nil then return v end
		end
		local base = atom(self)
		if ntype(key) ~= "string" then
			if ntype(i.val) == "table" and i.val[key] ~= nil then return result(i.val[key], base .. "[" .. ser(key) .. "]") end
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
				if key == "Parent" and class == "DataModel" then return nil end
				if key == "ClassName" then
					if i.created or i.unique then return class end
					v = sym({ expr = base .. ".ClassName", ty = "string", val = class })
					i.props[key] = v
					return v
				end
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
					if i.created == true then -- the documented default
						if key == "CustomPhysicalProperties" then return nil end
						local native = nativeDefault(class, key)
						if native ~= nil then
							local free = W.light and i.props.Parent == nil and key ~= "Text"
							if ntypeof(native) == "EnumItem" then
								local enumName = ntostring(native.EnumType):gsub("^Enum%.", "")
								v = free and enumItem(enumName, native.Name) or sym({ expr = childName(base, key), ty = "EnumItem", enum = enumName, val = enumItem(enumName, native.Name) })
							else
								v = result(native, childName(base, key), free)
							end
							i.props[key] = v
							return v
						end
						local vt = m.ValueType
						if vt and (vt.Category == "Class" or vt.Name:sub(-1) == "?") then return nil end
					end
					v = typed(m.ValueType, childName(base, key), kv, { created = nil })
					if S[v] and S[v].ty == "Instance" then
						S[v].name = key
						if key == "LocalPlayer" or key == "CurrentCamera" or key == "PrimaryPart" then S[v].nullable = false end
						if key == "Character" then S[v].class = "Model" end
						if key == "Parent" and S[v].class == "Instance" then S[v].class = nil end
					end
				end
			elseif m and m.MemberType == "Event" then
				v = sym({ expr = base .. "." .. key, ty = "RBXScriptSignal", member = m, owner = self, key = key })
			elseif m and m.MemberType == "Callback" then
				v = anyOf(base .. "." .. key)
			elseif m or METHODS[key] or ((not class or not api.classes[class]) and (api.anyMethod[key] or key == "FireServer" or key == "InvokeServer")) then
				v = sym({ expr = base .. "." .. key, ty = "function", parent = self, member_ = key })
			elseif (not class or class == "Instance") and api.anyEvent[key] then
				v = sym({ expr = base .. "." .. key, ty = "RBXScriptSignal", member = api.anyEvent[key] })
			elseif class == "DataModel" then
				if key == "Workspace" then return getService("Workspace") end
				if api.classes[key] and api.classes[key].service then return getService(key) end
				nerror(key .. ' is not a valid member of DataModel "Ugc"', 0)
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
			if key == "Connected" and i.handler then return i.handler.live end
			if key == "Connected" then v = sym({ expr = base .. ".Connected", ty = "boolean", val = true })
			else v = sym({ expr = base .. "." .. key, ty = "function", parent = self, member_ = key }) end
		elseif i.val ~= nil and ntype(i.val) == "userdata" and not S[i.val] then
			local ok, r = npcall(function() return i.val[key] end)
			if not ok or r == nil then nerror(fmt("%s is not a valid member of %s", key, t), 0) end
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
		if i.shared then
			local t = ntype(value)
			if i.shared.frozen then nerror("Cannot modify a frozen SharedTable", 0) end
			if t == "function" or t == "thread" or t == "userdata" and not S[value] then nerror("Unsupported value type " .. t .. " for a SharedTable", 0) end
			i.props[k] = t == "table" and backing.SharedTable.new(value) or value
			emit(atom(self) .. (isName(k) and "." .. k or "[" .. ser(key) .. "]") .. " = " .. ser(value))
			return
		end
		if i.curve then
			local cubic = rawequal(i.props.Interpolation, enumItem("KeyInterpolationMode", "Cubic"))
			if k == "RightTangent" and not cubic and value ~= nil then nerror("RightTangent can only be set on keys with cubic interpolation", 0) end
			if k ~= "Interpolation" and k ~= "RightTangent" and k ~= "LeftTangent" then nerror(ntostring(k) .. " cannot be assigned to", 0) end
			if k == "Interpolation" and not rawequal(value, enumItem("KeyInterpolationMode", "Cubic")) then i.props.RightTangent = nil end
		end
		if i.font then
			local ok = false
			if k == "Bold" then
				i.props.Weight, i.props.Bold, ok = enumItem("FontWeight", value and "Bold" or "Regular"), value, true
			elseif k == "Weight" and info(value) then
				i.props.Weight, ok = value, true
				i.props.Bold = api.enums.FontWeight.items[S[value].item or "Regular"] >= 600
			elseif k == "Style" and info(value) then i.props.Style, ok = value, true end
			if not ok then nerror(ntostring(k) .. " cannot be assigned to", 0) end
			emit(atom(self) .. "." .. k .. " = " .. ser(value))
			return
		end
		if i.const and i.ty ~= "any" then nerror(fmt("%s cannot be assigned to", ntostring(k)), 0) end
		local target = ntype(k) == "string" and not (info(key) and not S[key].const) and childName(atom(self), k) or atom(self) .. "[" .. ser(key) .. "]"
		if ntype(value) == "function" and not FN[value] then
			local m = i.class and ntype(k) == "string" and api.member(i.class, k)
			refOf(value, m and m.Parameters, target)
		end
		if i.ty == "Instance" and ntype(k) == "string" then
			local m = i.class and api.member(i.class, k)
			if m and m.MemberType == "Property" then
				if badValue(m.ValueType, value) then
					nerror(fmt("Unable to assign property %s. %s expected, got %s", k, m.ValueType.Name, ntype(value)), 0)
				end
				local vt, vi = m.ValueType, info(value)
				if vt.Category == "Class" and vi and vi.ty == "Instance" and vi.created and vi.class and api.classes[vt.Name] and not api.isA(vi.class, vt.Name) then
					nerror(fmt("Unable to assign property %s. %s expected, got %s", k, vt.Name, vi.class), 0)
				end
				if hasTag(m, "ReadOnly") then nerror(fmt("Unable to assign property %s. Property is read only", k), 0) end
			end
			if k == "Parent" and i.created then
				if i.locked then
					nerror(fmt("The Parent property of %s is locked, current parent: NULL, new parent %s", plain(index(self, "Name"), "string"), info(value) and plain(index(value, "Name"), "string") or "NULL"), 0)
				end
				local up = value
				while info(up) do
					if rawequal(up, self) then
						local name = plain(index(self, "Name"), "string")
						nerror(rawequal(value, self) and fmt("Attempt to set %s as its own parent", name) or fmt("Attempt to set parent of %s to %s would result in circular reference", name, plain(index(value, "Name"), "string")), 0)
					end
					up = S[up].props.Parent
				end
			end
			if not m and (i.created or i.unique) and i.class and i.name ~= "HUI" and not (info(key) and not S[key].const) then
				nerror(fmt('%s is not a valid member of %s "%s"', k, i.class, plain(index(self, "Name"), "string")), 0)
			end
		end
		emit(target .. " = " .. ser(value))
		i.props[k] = value
	end

	-- iterating a symbol yields one representative element
	function iterate(self, wrapper)
		local i = S[self]
		if i.shared then
			local k
			return function()
				local v
				k, v = nnext(i.props, k)
				return k, v
			end
		end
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
				value = instance(hint == "player" and "Player" or nil, v, { name = v, param = true })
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
		local seg, visible = {}, false
		for k = x.mark + 1, x.n do
			local line = x.events[k].t or x.events[k].k
			seg[#seg + 1] = line
			visible = visible or not line:find("wait(", 1, true) and line:find("%S") ~= nil
		end
		x.mark = x.n
		local text = concat(seg, "\n"):gsub("_%d+", "")
		if text == x.last then x.same += 1 else x.same, x.last = 0, text end
		if x.same > (visible and LIMITS.repeats or LIMITS.silent) then
			x.parked = true
			kill()
		end
		local at = W.now + nmath.max(ntonumber(t) or 0, 1 / 60)
		sim.frames(at - W.now)
		schedule(running(), at)
		return yield()
	end
	local CAUGHT = {}
	local function finished(co, ok, ...)
		local x = execOf[co]
		if x and x.co == co and costatus(co) == "dead" then
			if ok and rawequal((...), CAUGHT) then
				if nselect(2, ...) then
					x.ret = ntable.pack(nselect(3, ...))
				else
					x.err = cleanError((nselect(3, ...)))
				end
			elseif ok then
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
			if q.ghost and (W.exec.done or W.exec.dead) then continue end
			if costatus(q.co) == "suspended" and not (owner and owner.dead) then
				W.resume(q.co, ntable.unpack(q.args, 1, q.args.n))
			end
		end
	end

	--- Start `f` as its own traced thread.
	local function start(x, f, ...)
		-- caught inside the thread: the host describes the whole stack of a dead one, seconds of work after an overflow
		local co = cocreate(function(...) return CAUGHT, npcall(f, ...) end)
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
		if ntype(s) == "string" and #s > 2000 and #W.texts < 40 and s:find("function", 1, true) and s:find("end", 1, true) and not W.texts[s] then
			W.texts[s] = true
			W.texts[#W.texts + 1] = s
		end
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
	-- searches in unknown text can fail: both outcomes are explored
	for _, name in { "find", "match" } do
		local native = nstring[name]
		lib.string[name] = builtin("string." .. name, function(...)
			local s, p, at, flag = ...
			if ntype(s) ~= "userdata" and ntype(p) ~= "userdata" and ntype(at) ~= "userdata" then return native(...) end
			local ok, hit = npcall(native, plain(s, "string"), plain(p, "string"), plain(at, "number"), real(flag))
			local expr = "string." .. name .. "(" .. serArgs(...) .. ")"
			local groups = 1
			if real(flag) ~= true then
				groups = select(2, (plain(p, "string") or ""):gsub("%%.", ""):gsub("%[[^%]]*%]", ""):gsub("%(", ""))
				if name == "find" then groups += 2 end
			elseif name == "find" then
				groups = 2
			end
			local default = ok and hit ~= nil
			local ty, val = name == "find" and "number" or "string", nil
			if name == "find" then val = default and hit or 1 else val = ntype(hit) == "string" and hit or "1" end
			if groups <= 1 or name == "find" and groups == 2 then
				return sym({ expr = expr, ty = ty, val = val, nullable = true, fork = true, default = default }), name == "find" and sym({ expr = "(select(2, " .. expr .. "))", ty = "number", val = 1, nullable = true }) or nil
			end
			local names, out = {}, {}
			for k = 1, groups do names[k] = alloc(name == "find" and k <= 2 and ({ "from", "to" })[k] or "part") end
			emit(expr, concat(names, ", "))
			for k = 1, groups do
				local number = name == "find" and k <= 2
				out[k] = sym({ expr = names[k], ty = number and "number" or "string", val = number and 1 or "1", nullable = true, fork = true, default = k == 1 and default or nil })
			end
			return ntable.unpack(out)
		end)
	end
	-- The calls a decoder makes by the million, on plain values. Anything unusual takes the general way.
	local function quick(library, name, f)
		local slow = lib[library][name]
		FN[slow] = nil
		lib[library][name] = builtin(library .. "." .. name, f(slow))
	end
	quick("string", "byte", function(slow) return function(...)
		local s, i, j = ...
		if j == nil and ntype(s) == "string" and ntype(i) == "number" then return string.byte(s, i) end
		return slow(...)
	end end)
	quick("string", "sub", function(slow) return function(...)
		local s, i, j = ...
		if ntype(s) == "string" and ntype(i) == "number" and ntype(j) == "number" then return string.sub(s, i, j) end
		return slow(...)
	end end)
	local nchar, ngsub = nstring.char, nstring.gsub
	lib.string.char = builtin("string.char", function(...)
		local a, b = ...
		if b == nil and ntype(a) == "number" and nselect("#", ...) == 1 then return string.char(a) end
		if ntype(a) == "userdata" then return nchar(plain(a, "number")) end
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
	quick("math", "floor", function(slow) return function(...)
		local a = ...
		if ntype(a) == "number" then return math.floor(a) end
		return slow(...)
	end end)
	for name, f in { bxor = function(a, b) return bit32.bxor(a, b) end, band = function(a, b) return bit32.band(a, b) end, bor = function(a, b) return bit32.bor(a, b) end,
		lshift = function(a, b) return bit32.lshift(a, b) end, rshift = function(a, b) return bit32.rshift(a, b) end } do
		quick("bit32", name, function(slow) return function(...)
			local a, b, c = ...
			if c == nil and ntype(a) == "number" and ntype(b) == "number" then return f(a, b) end
			return slow(...)
		end end)
	end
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
	lib.table.pack = builtin("table.pack", function(...) return ntable.pack(...) end)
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

	lib.os.clock = builtin("os.clock", function()
		local at = W.now + (ticks + pending) * 1e-7
		ticks += 1 -- two readings are never equal
		return at
	end)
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
			local took = ntype(n) == "number" and nmath.max(n, 1 / 60) or 1 / 60
			if name == "wait" then return took, W.now end
			return took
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
	W.chunks = {}
	-- Frame `level` as the script would see it: runs of engine frames look like one C function.
	local function frame(level)
		local at, native, inC = 0, 3, false
		while true do
			local f, s, l, n, a, v = dinfo(native, "fslna")
			if not f then return nil end
			native += 1
			local own = W.chunks[s] == true
			if own or not inC then at += 1 end
			inC = not own
			if at == level then
				if own then return { f = f, s = s, l = l, n = n, a = a, v = v } end
				-- nothing of the script below: that is the engine starting the thread
				repeat
					s = dinfo(native, "s")
					native += 1
					if s == nil then return nil end
				until W.chunks[s] == true
				return { f = backing.pcall, s = "[C]", l = -1, n = "pcall", a = 0, v = true }
			end
		end
	end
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
			if ntype(target) == "number" then
				if ntype(what) ~= "string" then nerror("missing argument #2 to 'info' (string expected)", 0) end
				local fr = target >= 1 and frame(target) or target == 0 and { f = lib.debug.info, s = "[C]", l = -1, n = "info", a = 0, v = true } or nil
				if not fr then return end
				local out, n = {}, 0
				for k = 1, #what do
					local ch = what:sub(k, k)
					n += 1
					out[n] = fr[ch]
					if ch == "a" then n += 1 out[n] = fr.v end
				end
				return ntable.unpack(out, 1, n)
			end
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
		local target = f
		if ntype(f) == "number" then
			local fr = f >= 1 and frame(f)
			if not fr then return nil end
			target = fr.f
		end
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
		if i.ty == "Vector3" and not precise then return "vector" end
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
	--[[
	A call that can fail at run time (network, files, remotes) gets a symbolic
	result, so what the script does on failure is explored as well. The trace of
	the protected function becomes a `pcall(function() ... end)` block.
	]]
	local function guard(x, from, risks, names, always)
		if x ~= cur() or x.n == from or x.n - from > 40 or not always and W.risks == risks then return nil end
		local depth = 0
		for k = from + 1, x.n do
			local kind = x.events[k].k
			if kind == "O" then depth += 1 elseif kind == "/" then depth -= 1 end
			if depth < 0 then return nil end
		end
		if depth ~= 0 then return nil end
		local list = {}
		for k, hint in names do list[k] = alloc(hint) end
		ntable.insert(x.events, from + 1, { k = "O", t = "pcall(function()", d = concat(list, ", "), close = true })
		x.n += 2
		x.events[x.n] = { k = "/" }
		if x.mark > from then x.mark += 1 end
		return ntable.unpack(list)
	end
	W.risks = 0
	backing.pcall = builtin("pcall", function(f, ...)
		if info(f) then return true, f(...) end
		local x = cur()
		local from, risks = x.n, W.risks
		local r = ntable.pack(after(npcall(f, ...)))
		if r[1] == true then
			local name = guard(x, from, risks, { "success" })
			if name then r[1] = sym({ expr = name, ty = "boolean", val = true }) end
		end
		return ntable.unpack(r, 1, r.n)
	end)
	backing.ypcall = backing.pcall
	backing.xpcall = builtin("xpcall", function(f, h, ...)
		if info(f) then return true, f(...) end
		local x = cur()
		local from, risks = x.n, W.risks
		local r = ntable.pack(xpcall(f, function(e) return h(cleanError(e)) end, ...))
		if r[1] == true and ntype(h) == "function" and not FN[h] then
			local name, message = guard(x, from, risks, { "success", "err" }, not W.light or x.n - from <= 12)
			if name and not decide(name, true) then
				return false, h(sym({ expr = message, ty = "string", val = "Script:1: error" }))
			end
		end
		return ntable.unpack(r, 1, r.n)
	end)

	-- tables and iteration --
	local function realTable(t)
		if t == env then return backing end
		return W.stores[t] or t
	end
	local function noTable(t, name)
		local i = info(t)
		if i and i.ty == "Instance" and (i.unique or i.created) then nerror(fmt("invalid argument #1 to '%s' (table expected, got Instance)", name), 0) end
	end
	backing.next = builtin("next", function(t, k)
		noTable(t, "next")
		if info(t) then
			S[t].iter = k ~= nil and S[t].iter or iterate(t, "pairs")
			return S[t].iter()
		end
		return nnext(realTable(t), k)
	end)
	backing.pairs = builtin("pairs", function(t)
		noTable(t, "pairs")
		if info(t) then return iterate(t, "pairs"), t, nil end
		if t == nil then nerror("invalid argument #1 to 'pairs' (table expected, got nil)", 0) end
		return pairs(realTable(t))
	end)
	backing.ipairs = builtin("ipairs", function(t)
		noTable(t, "ipairs")
		if info(t) then return iterate(t, "ipairs"), t, 0 end
		if t == nil then nerror("invalid argument #1 to 'ipairs' (table expected, got nil)", 0) end
		return ipairs(t)
	end)
	backing.select = builtin("select", function(n, ...) return nselect(plain(n, "number"), ...) end)
	backing.unpack = lib.table.unpack
	backing.rawget = builtin("rawget", function(t, k)
		local i = info(t)
		if i then
			if i.ty ~= "any" and i.ty ~= "table" then nerror("invalid argument #1 to 'rawget' (table expected, got " .. (i.ty == "Instance" and "Instance" or "userdata") .. ")", 0) end
			return index(t, k)
		end
		return rawget(realTable(t), k)
	end)
	backing.rawset = builtin("rawset", function(t, k, v)
		if info(t) then
			if S[t].ty ~= "any" and S[t].ty ~= "table" then nerror("invalid argument #1 to 'rawset' (table expected, got userdata)", 0) end
			newindex(t, k, v)
			return t
		end
		if t == env or W.stores[t] then t[k] = v return t end
		return rawset(t, k, v)
	end)
	backing.rawequal = builtin("rawequal", function(a, b)
		local ia, ib = info(a), info(b)
		if ia and ib and ia.ty == "Vector3" and ib.ty == "Vector3" and ia.const and ib.const then return ia.val == ib.val end
		return rawequal(a, b)
	end)
	backing.rawlen = builtin("rawlen", function(t)
		local i = info(t)
		if i and i.ty ~= "any" and i.ty ~= "table" and i.ty ~= "string" then nerror("table or string expected", 0) end
		return i and 1 or rawlen(t)
	end)
	backing.newproxy = builtin("newproxy", function(m) return newproxy(m and true or false) end)
	backing.setmetatable = builtin("setmetatable", function(t, m)
		if info(t) then nerror("invalid argument #1 to 'setmetatable' (table expected, got userdata)", 0) end
		local out = setmetatable(t, m)
		W.meta[t] = m
		return out
	end)
	backing.getmetatable = builtin("getmetatable", function(t)
		if info(t) or ntype(t) == "string" then return "The metatable is locked" end
		if t == env then return nil end
		return rawmt(t)
	end)
	backing.collectgarbage = builtin("collectgarbage", function(o)
		if o ~= "count" then nerror("collectgarbage called with invalid option; use 'count'", 0) end
		return 2048
	end)
	backing.gcinfo = builtin("gcinfo", function() return 2048 end)
	backing.time = builtin("time", function() return sym({ expr = "time()", ty = "number", val = W.now - 900 }) end)
	backing.tick = builtin("tick", function() return sym({ expr = "tick()", ty = "number", val = 1798000000 + W.now }) end)
	backing.elapsedTime = builtin("elapsedTime", function() return sym({ expr = "elapsedTime()", ty = "number", val = W.now }) end)
	backing.wait = wait_("wait")
	backing.spawn = builtin("spawn", function(f) spawnThread("spawn", nil, f) end)
	backing.Spawn = backing.spawn
	backing.delay = builtin("delay", function(t, f) spawnThread("delay", plain(t, "number") or 0, f) end)
	backing.version = builtin("version", function() return "0.700.0.7000000" end)
	backing.settings = builtin("settings", function() return instance("GlobalSettings", "settings()", { name = "Settings", unique = true }) end)
	backing.UserSettings = builtin("UserSettings", function() return instance("UserSettings", "UserSettings()", { name = "Settings", unique = true }) end)
	backing._VERSION = "Luau"
	for name, t in lib do backing[name] = t end
	do -- the vector library works on the same values as Vector3
		local V3 = rb.Vector3
		local vlib = {}
		local function each(f)
			return function(v) return V3.new(f(v.X), f(v.Y), f(v.Z)) end
		end
		local function both(f)
			return function(v, ...)
				for _, w in { ... } do v = V3.new(f(v.X, w.X), f(v.Y, w.Y), f(v.Z, w.Z)) end
				return v
			end
		end
		local ops = {
			create = function(x, y, z) return V3.new(x, y, z or 0) end, magnitude = function(v) return v.Magnitude end, normalize = function(v) return v.Unit end,
			cross = function(a, b) return a:Cross(b) end, dot = function(a, b) return a:Dot(b) end, floor = each(nmath.floor), ceil = each(nmath.ceil), abs = each(nmath.abs), sign = each(nmath.sign),
			max = both(nmath.max), min = both(nmath.min), angle = function(a, b, axis)
				local angle = a:Angle(b)
				return axis and a:Cross(b):Dot(axis) < 0 and -angle or angle
			end,
			clamp = function(v, lo, hi) return both(nmath.min)(both(nmath.max)(v, lo), hi) end, lerp = function(a, b, t) return a:Lerp(b, t) end,
		}
		for name, f in ops do
			vlib[name] = builtin("vector." .. name, function(...)
				local a, const, n = { ... }, true, nselect("#", ...)
				for k = 1, n do
					const = const and isConst(a[k])
					a[k] = real(a[k])
				end
				local ok, v = npcall(f, ntable.unpack(a, 1, n))
				if not ok then nerror(fmt("invalid argument #1 to '%s'", name), 0) end
				return result(v, "vector." .. name .. "(" .. serArgs(...) .. ")", const)
			end)
		end
		vlib.zero, vlib.one = constOf("Vector3", "vector.zero", V3.new(0, 0, 0)), constOf("Vector3", "vector.one", V3.new(1, 1, 1))
		backing.vector = vlib
	end

	-- environments --
	local envOf = setmetatable({}, { __mode = "k" })
	backing.getfenv = builtin("getfenv", function(f)
		if ntype(f) == "function" and envOf[f] then return envOf[f] end
		if f ~= nil and ntype(f) ~= "function" and not info(f) then
			local level = ntonumber(f)
			if ntype(f) == "table" or ntype(f) == "boolean" or not level then nerror(fmt("invalid argument #1 to 'getfenv' (number expected, got %s)", ntype(f)), 0) end
			if level < 0 then nerror("invalid argument #1 to 'getfenv' (level must be non-negative)", 0) end
			if level > 1 and not frame(level) then nerror("invalid argument #1 to 'getfenv' (invalid level)", 0) end
		end
		return env
	end)
	backing.setfenv = builtin("setfenv", function(f, t)
		if ntype(f) == "function" and FN[f] then nerror("'setfenv' cannot change environment of given object", 0) end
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
		if i and i.ty == "Instance" and i.created and i.class ~= "ModuleScript" then nerror("Attempted to call require with invalid argument(s).", 0) end
		if m == nil then nerror("Attempted to call require with invalid argument(s).", 0) end
		W.risks += 1
		return finish("require(" .. ser(m) .. ")", i and i.name or "module")
	end)

	-- code loading -----------------------------------------------------------------
	local function compile(source, name)
		local cache = opts.codeCache
		local original = source
		local entry = cache[source]
		local options = { debugName = "=" .. name, environment = {}, injectGlobals = false, codegenEnabled = false }
		local function maker(code)
			local ok, make = npcall(luau.load, "return function(...) " .. code .. "\nend", options)
			return ok and make or false
		end
		if not entry then
			entry = {}
			local function instrument()
				local ok, code, light, tokens = npcall(rewrite.rewrite, source, opts.fast, nil, opts.deep)
				if not ok then return false end
				entry.light, entry.tokens = light, tokens
				-- loaded right away: compiling it only to see whether it does would double the work
				entry.make = {}
				local made = maker(rewrite.PRELUDE .. code)
				if made or npcall(luau.compile, rewrite.PRELUDE .. code) then
					entry.code, entry.make[name] = rewrite.PRELUDE .. code, made
					return true
				end
				return false, code
			end
			-- Compiling the original of a big stage costs as much as its rewritten form, which would not load
			-- either; short ones may be probes for exact syntax errors.
			local done, code = false, nil
			if #source > 50000 or npcall(luau.compile, source) then done, code = instrument() end
			if not done then
				local okO, eO = npcall(luau.compile, source)
				if not okO and #source > 200 then -- payloads written for Lua 5.3 (short ones may be version probes)
					local ok, converted = npcall(rewrite.rewrite, source, false, true)
					if ok and npcall(luau.compile, converted) then
						okO, source, entry.converted = true, converted, converted
						note("a stage uses Lua 5.3 bitwise operators; Roblox would refuse it, it was translated to bit32")
						done, code = instrument()
					end
				end
				if not okO then
					entry.err = cleanError(ntostring(eO)):gsub("^%s*:(%d+)", name .. ":%1")
				elseif not done then
					if code and npcall(luau.compile, code) then
						-- main chunk is at the local limit: hooks resolve as globals, and so must the loop counter
						entry.code = code:gsub(rewrite.TICK, " do "):gsub("__cL%(512%)", "__cL()")
					end
					if not entry.code then
						entry.code, entry.raw = source, true
						note("operators could not be instrumented in one chunk; it ran natively")
					end
				end
			end
			cache[original] = entry
		end
		if entry.err then return nil, entry.err, entry end
		W.chunks[name] = true
		-- the code is loaded once and shared; every world gets its own closure of it
		entry.make = entry.make or {}
		if entry.make[name] == nil then entry.make[name] = maker(entry.code) end
		local ok, f = true, nil
		if entry.make[name] then f = entry.make[name]() else ok, f = npcall(luau.load, entry.code, options) end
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
		if entry.light then W.light = true end
		if not W.stageSeen then W.stageSeen = {} end
		if #source > 60 and not W.stageSeen[source] then
			W.stageSeen[source] = true
			W.stages[#W.stages + 1] = { source = entry.converted or source, light = entry.light, err = err, url = i and i.url }
		end
		if not f then
			return nil, err
		end
		return f
	end

	-- instances ------------------------------------------------------------------------
	function getService(name)
		if ntype(name) ~= "string" then nerror("Argument 1 missing or nil", 0) end
		local s = W.services[name]
		if s then return s end
		local c = api.classes[name]
		if not c or not c.service then nerror("'" .. (ntype(name) == "string" and name or ntype(name)) .. "' is not a valid Service name", 0) end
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
	-- FindService only sees services that exist: those of a running client, and those asked for with GetService
	METHODS.FindService = function(self, i, name)
		if i.class ~= "DataModel" then return false end
		local n = plain(name, "string")
		local c = ntype(n) == "string" and api.classes[n]
		if c and c.service and not W.services[n] and not RUNNING_SERVICE[n] then return true, nil end
		return true, getService(n)
	end
	METHODS.IsLoaded = function(self, i)
		return true, sym({ expr = atom(self) .. ":IsLoaded()", ty = "boolean", val = true })
	end
	METHODS.IsA = function(self, i, class)
		class = plain(class, "string")
		if ntype(class) ~= "string" then nerror(class == nil and "Argument 1 missing or nil" or "Unable to cast value to string", 0) end
		if i.created or i.unique then return true, api.isA(i.class, class) end
		return true, sym({ expr = atom(self) .. ":IsA(" .. quote(class) .. ")", ty = "boolean", val = i.class ~= nil and api.isA(i.class, class), learn = i.param and function()
			-- from here on it is known to be one: its members get their real types
			if (not i.class or i.class == "Instance") and api.classes[class] then
				i.class = class
				for k, v in i.props do
					if S[v] and S[v].ty == "Instance" and not S[v].class then i.props[k] = nil end
				end
			end
		end or nil })
	end
	local function find(method, byClass)
		return function(self, i, name, second)
			local n = plain(name, "string")
			if i.class == "DataModel" and not byClass and not info(name) and ntype(n) == "string" and api.classes[n] and api.classes[n].service then return true, getService(n) end
			if i.created and i.created ~= "clone" and ntype(n) == "string" and not method:find("Ancestor") then
				local function look(list)
					for _, kid in list or {} do
						local k = S[kid]
						if byClass and (method:find("IsA") and api.isA(k.class, n) or k.class == n) or not byClass and plain(index(kid, "Name"), "string") == n then return kid end
						if second == true or method == "FindFirstDescendant" then
							local deep = look(k.kidList)
							if deep then return deep end
						end
					end
					return nil
				end
				local kid = look(i.kidList)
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
		return function(self, i, ...)
			if i.created and i.created ~= "clone" and method ~= "GetPlayers" then
				local out = {}
				local function add(l)
					for _, k in l or {} do
						out[#out + 1] = k
						if method == "GetDescendants" then add(S[k].kidList) end
					end
				end
				add(i.kidList)
				return true, out
			end
			return true, sym({ expr = atom(self) .. ":" .. method .. "(" .. serArgs(...) .. ")", ty = "table", elem = elem or "Instance", len = i.class == "DataModel" and 40 or nil })
		end
	end
	METHODS.GetPlayers = list("GetPlayers")
	METHODS.GetChildren = list("GetChildren")
	METHODS.GetDescendants = list("GetDescendants")
	local function copyProps(i)
		local props = {}
		for k, v in i.props do
			if k ~= "Parent" and not (S[v] and (S[v].parent or S[v].ty == "RBXScriptSignal")) then props[k] = v end
		end
		return props
	end
	local function cloneOf(i, expr)
		local own = i.created == true
		local copy = instance(i.class, expr, { name = i.name, created = own or i.created and "clone", unique = own or nil, props = copyProps(i),
			attributes = i.attributes and ntable.clone(i.attributes), tags = i.tags and ntable.clone(i.tags) })
		if own and i.kidList then -- the children come along
			local list = {}
			for k, kid in i.kidList do
				local name = plain(index(kid, "Name"), "string")
				list[k] = cloneOf(S[kid], isName(name) and expr .. "." .. name or expr .. "[" .. quote(name) .. "]")
				S[list[k]].props.Parent, S[list[k]].wasIn = copy, copy
			end
			S[copy].kidList = list
		end
		return copy
	end
	METHODS.Clone = function(self, i)
		if real(i.props.Archivable) == false then return true, nil end
		return true, finish(atom(self) .. ":Clone()", (i.name or i.class or "clone"), function(n) return cloneOf(i, n) end)
	end
	METHODS.GetPropertyChangedSignal = function(self, i, name)
		local n = plain(name, "string")
		if i.class and api.classes[i.class] and not info(name) and i.class ~= "Instance" then
			local m = ntype(n) == "string" and api.member(i.class, n)
			if not m or m.MemberType ~= "Property" then nerror(ntostring(n) .. " is not a valid property name.", 0) end
		end
		return true, sym({ expr = atom(self) .. ":GetPropertyChangedSignal(" .. ser(name) .. ")", ty = "RBXScriptSignal", params = {}, owner = self, key = "prop:" .. ntostring(n) })
	end
	METHODS.GetAttributeChangedSignal = function(self, i, name)
		return true, sym({ expr = atom(self) .. ":GetAttributeChangedSignal(" .. ser(name) .. ")", ty = "RBXScriptSignal", params = {}, owner = self, key = "attr:" .. ntostring(plain(name, "string")) })
	end
	METHODS.GetAttribute = function(self, i, name)
		local a = i.attributes and i.attributes[real(name)]
		if a ~= nil or i.created == true then return true, a end
		return true, anyOf(atom(self) .. ":GetAttribute(" .. ser(name) .. ")", { nullable = true, fork = true })
	end
	METHODS.SetAttribute = function(self, i, name, value)
		local t = ntype(value)
		if t == "function" or t == "thread" or t == "table" or t == "userdata" and not S[value] then nerror(t .. " is not a supported attribute type", 0) end
		emit(atom(self) .. ":SetAttribute(" .. serArgs(name, value) .. ")")
		i.attributes = i.attributes or {}
		i.attributes[real(name)] = value
		sim.attribute(i, plain(name, "string"), value)
		return true
	end
	METHODS.GetAttributes = function(self, i)
		if i.created ~= true then return false end
		return true, ntable.clone(i.attributes or {})
	end
	-- what an object the script built knows about itself
	local function ancestry(self) -- ancestors, and whether the chain is fully known
		local out, v = {}, S[self].props.Parent
		while v ~= nil do
			if not info(v) or #out > 100 then return out, false end
			out[#out + 1] = v
			if S[v].created ~= true then return out, S[v].class == "DataModel" end
			v = S[v].props.Parent
		end
		return out, S[self].created == true
	end
	local function under(child, parent)
		local list, complete = ancestry(child)
		for _, a in list do
			if rawequal(a, parent) then return true end
		end
		if complete then return false end
		return nil
	end
	METHODS.IsDescendantOf = function(self, i, other)
		if not info(other) then return false end
		local r = under(self, other)
		return r ~= nil, r
	end
	METHODS.IsAncestorOf = function(self, i, other)
		if not info(other) then return false end
		local r = under(other, self)
		return r ~= nil, r
	end
	METHODS.GetFullName = function(self, i)
		local name = plain(index(self, "Name"), "string")
		local list = ancestry(self)
		for _, a in list do
			if S[a].class ~= "DataModel" then name = plain(index(a, "Name"), "string") .. "." .. name end
		end
		if i.class == "DataModel" or i.unique and not i.created then return true, name end
		if i.created == true and (#list == 0 or S[list[#list]].created == true) then return true, name end
		return true, sym({ expr = atom(self) .. ":GetFullName()", ty = "string", val = name })
	end
	local function detach(self)
		local p = info(S[self].wasIn)
		local at = p and ntable.find(p.kidList, self)
		if at then ntable.remove(p.kidList, at) end
		S[self].wasIn = nil
	end
	METHODS.Destroy = function(self, i)
		detach(self)
		i.props.Parent = nil
		if i.created == true then
			local function lock(o)
				o.locked = true
				local kids = o.kidList
				o.kidList = nil
				for _, k in kids or {} do
					S[k].props.Parent, S[k].wasIn = nil, nil
					lock(S[k])
				end
			end
			lock(i)
		end
		return false
	end
	local function tagged(target, tag, on)
		local t = S[target]
		t.tags = t.tags or {}
		local at = ntable.find(t.tags, tag)
		if on and not at then ntable.insert(t.tags, tag) elseif on == false and at then ntable.remove(t.tags, at) end
		return at ~= nil
	end
	local function tagMethod(f)
		return function(self, i, a, b)
			if i.class == "CollectionService" then
				if not info(a) then return false end
				return f(a, plain(b, "string"))
			end
			return f(self, plain(a, "string"))
		end
	end
	METHODS.AddTag = tagMethod(function(o, tag) tagged(o, tag, true) return false end)
	METHODS.RemoveTag = tagMethod(function(o, tag) tagged(o, tag, false) return false end)
	METHODS.HasTag = tagMethod(function(o, tag)
		if S[o].created ~= true then return false end
		return true, tagged(o, tag)
	end)
	METHODS.GetTags = tagMethod(function(o)
		if S[o].created ~= true then return false end
		return true, ntable.clone(S[o].tags or {})
	end)
	local function partsOf(i, out)
		for _, k in i.kidList or {} do
			local ki = S[k]
			if ki.class and api.isA(ki.class, "BasePart") then
				local cf = real(ki.props.CFrame)
				out[#out + 1] = { cf = ntypeof(cf) == "CFrame" and cf or rb.CFrame.new(), size = real(ki.props.Size) }
			end
			partsOf(ki, out)
		end
		return out
	end
	-- the box around a model the script built, in the orientation of its primary part
	local function box(i)
		local parts = partsOf(i, {})
		local primary = info(i.props.PrimaryPart)
		local base = primary and (real(primary.props.CFrame) or rb.CFrame.new())
		if ntypeof(base) ~= "CFrame" then base = parts[1] and parts[1].cf or rb.CFrame.new() end
		if #parts == 0 then return base, rb.Vector3.new(0, 0, 0), base end
		local lo, hi = { nmath.huge, nmath.huge, nmath.huge }, { -nmath.huge, -nmath.huge, -nmath.huge }
		for _, p in parts do
			local size = ntypeof(p.size) == "Vector3" and p.size or rb.Vector3.new(4, 1.2, 2)
			local x, y, z, a, b, c, d, e, f, g, h, j = base:ToObjectSpace(p.cf):GetComponents()
			local row = { { x, a, b, c }, { y, d, e, f }, { z, g, h, j } }
			for k, m in row do
				local half = (nmath.abs(m[2]) * size.X + nmath.abs(m[3]) * size.Y + nmath.abs(m[4]) * size.Z) / 2
				lo[k], hi[k] = nmath.min(lo[k], m[1] - half), nmath.max(hi[k], m[1] + half)
			end
		end
		local center = base * rb.CFrame.new((lo[1] + hi[1]) / 2, (lo[2] + hi[2]) / 2, (lo[3] + hi[3]) / 2)
		return center, rb.Vector3.new(hi[1] - lo[1], hi[2] - lo[2], hi[3] - lo[3]), base, primary ~= nil
	end
	local function fixed(v) return result(v, ser(v), true) end
	METHODS.GetPivot = function(self, i)
		if i.created ~= true then return false end
		if i.class == "Model" then
			local center, _, base, primary = box(i)
			return true, i.props.WorldPivot or fixed(primary and base or center)
		end
		local cf = i.props.CFrame
		if cf ~= nil then return true, cf end
		return false
	end
	METHODS.PivotTo = function(self, i, target)
		local to = real(target)
		if i.created == true and ntypeof(to) == "CFrame" and isConst(target) then
			if i.class == "Model" then
				local center, _, base, primary = box(i)
				local from = real(i.props.WorldPivot) or primary and base or center
				local function move(o)
					for _, k in o.kidList or {} do
						local cf = real(S[k].props.CFrame)
						if ntypeof(cf) ~= "CFrame" and S[k].class and api.isA(S[k].class, "BasePart") then cf = rb.CFrame.new() end
						if ntypeof(cf) == "CFrame" then
							cf = to * from:Inverse() * cf
							S[k].props.CFrame, S[k].props.Position = fixed(cf), fixed(cf.Position)
						end
						move(S[k])
					end
				end
				move(i)
				i.props.WorldPivot = not primary and target or nil
			else
				i.props.CFrame, i.props.Position = target, fixed(to.Position)
			end
		end
		return false
	end
	METHODS.MoveTo = function(self, i, target) return false end
	METHODS.GetBoundingBox = function(self, i)
		if i.created ~= true then return false end
		local cf, size = box(i)
		return true, fixed(cf), fixed(size)
	end
	METHODS.GetExtentsSize = function(self, i)
		if i.created ~= true then return false end
		local _, size = box(i)
		return true, fixed(size)
	end
	-- easing curves, as TweenService computes them
	local PI = nmath.pi
	local function bounce(t)
		if t < 1 / 2.75 then return 7.5625 * t * t end
		if t < 2 / 2.75 then t -= 1.5 / 2.75 return 7.5625 * t * t + 0.75 end
		if t < 2.5 / 2.75 then t -= 2.25 / 2.75 return 7.5625 * t * t + 0.9375 end
		t -= 2.625 / 2.75
		return 7.5625 * t * t + 0.984375
	end
	local EASE = { -- the "In" half of every style
		Linear = function(t) return t end, Sine = function(t) return 1 - nmath.cos(t * PI / 2) end,
		Quad = function(t) return t ^ 2 end, Cubic = function(t) return t ^ 3 end, Quart = function(t) return t ^ 4 end, Quint = function(t) return t ^ 5 end,
		Exponential = function(t) return t <= 0 and 0 or t >= 1 and 1 or 2 ^ (10 * (t - 1)) end, Circular = function(t) return 1 - nmath.sqrt(1 - t * t) end,
		Back = function(t) return t * t * (2.70158 * t - 1.70158) end, Bounce = function(t) return 1 - bounce(1 - t) end,
		Elastic = function(t) return (t <= 0 or t >= 1) and t or -(2 ^ (10 * (t - 1))) * nmath.sin((t - 1 - 0.075) * 2 * PI / 0.3) end,
	}
	METHODS.GetValue = function(self, i, alpha, style, direction)
		if i.class ~= "TweenService" then return false end
		local si, di = info(style), info(direction)
		local ease = EASE[si and si.item or style or "Quad"]
		local way = di and di.item or direction or "Out"
		local t = plain(alpha, "number")
		if not ease or ntype(t) ~= "number" then return false end
		t = nmath.clamp(t, 0, 1)
		local v
		if way == "In" then v = ease(t) elseif way == "Out" then v = 1 - ease(1 - t)
		elseif t < 0.5 then v = ease(t * 2) / 2 else v = 1 - ease(2 - t * 2) / 2 end
		return true, result(v, atom(self) .. ":GetValue(" .. serArgs(alpha, style, direction) .. ")", isConst(alpha))
	end
	METHODS.GetTouchingParts = function(self, i) return i.created == true, {} end
	METHODS.GetMass = function(self, i)
		local size = real(i.props.Size)
		local v = ntypeof(size) == "Vector3" and size.X * size.Y * size.Z * 0.7 or 5.6
		return true, result(v, atom(self) .. ":GetMass()", i.created == true)
	end
	METHODS.GetTextSize = function(self, i, text, size, ...)
		local n, h = #(plain(text, "string") or ""), plain(size, "number") or 14
		return true, result(rb.Vector2.new(nmath.ceil(n * h * 0.55), h), atom(self) .. ":GetTextSize(" .. serArgs(text, size, ...) .. ")", isConst(text) and isConst(size))
	end
	METHODS.UrlEncode = function(self, i, text)
		local out = plain(text, "string"):gsub("[^%w]", function(c) return fmt("%%%02X", c:byte()) end)
		if not info(text) then return true, out end
		return true, sym({ expr = "HttpService:UrlEncode(" .. ser(text) .. ")", ty = "string", val = out })
	end
	METHODS.UrlDecode = function(self, i, text)
		local out = plain(text, "string"):gsub("%%(%x%x)", function(h) return nchar(ntonumber(h, 16)) end)
		return true, out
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
		local g = ("xxxxxxxx-xxxx-4xxx-8xxx-xxxxxxxxxxxx"):gsub("x", function() return fmt("%X", nmath.floor(rand() * 16)) end)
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
		local k = real(key)
		local before = S[self].props[k]
		if k == "Parent" then
			setProperty(self, key, value)
			sim.written(self, k, value, before)
			local p = info(S[self].wasIn)
			local at = p and ntable.find(p.kidList, self)
			if at then ntable.remove(p.kidList, at) end
			S[self].wasIn = info(value) and value or nil
			if info(value) then
				p = S[value]
				p.kidList = p.kidList or {}
				p.kidList[#p.kidList + 1] = self
			end
			return
		end
		setProperty(self, key, value)
		local i = S[self]
		if i.created and i.ty == "Instance" then
			local v = real(value)
			if k == "CFrame" and ntypeof(v) == "CFrame" then
				i.props.Position = result(v.Position, i.expr .. ".Position", isConst(value))
			elseif k == "Position" and ntypeof(v) == "Vector3" then
				local cf = rb.CFrame.new(v)
				i.props.CFrame = result(cf, ser(cf), isConst(value))
			end
		end
		sim.written(self, k, value, before)
	end

	sim = simulate({ W = W, S = S, METHODS = METHODS, info = info, real = real, plain = plain, result = result, sym = sym, isConst = isConst, emit = emit, finish = finish,
		ser = ser, serArgs = serArgs, atom = atom, alloc = alloc, enumItem = enumItem, instance = instance, index = index, deadline = opts.deadline })
	backing.game = instance("DataModel", "game", { name = "Ugc", unique = true })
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
			if ntype(c) ~= "string" then nerror("Argument 1 missing or nil", 0) end
			local rec = api.classes[c]
			if not rec or not rec.creatable then nerror(fmt('Unable to create an Instance of type "%s"', ntostring(c)), 0) end
			return finish(name .. "(" .. (parent ~= nil and serArgs(class, parent) or ser(class)) .. ")", c, function(n)
				local out = instance(c, n, { created = true, name = c, unique = true })
				sim.add(out)
				if info(parent) then -- Instance.new(class, parent)
					S[out].props.Parent, S[out].wasIn = parent, parent
					S[parent].kidList = S[parent].kidList or {}
					ntable.insert(S[parent].kidList, out)
				end
				return out
			end)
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
	-- what the host library lacks or gets wrong
	local function look(at, dir, up)
		dir = dir.Magnitude > 0 and dir.Unit or rb.Vector3.new(0, 0, -1)
		local right = dir:Cross(up or rb.Vector3.new(0, 1, 0))
		if right.Magnitude < 1e-6 then right = dir.Y > 0 and rb.Vector3.new(0, 0, -1):Cross(dir) or rb.Vector3.new(1, 0, 0) end
		right = right.Unit
		return rb.CFrame.fromMatrix(at, right, right:Cross(dir), dir * -1)
	end
	local FIXED = { CFrame = {
		lookAt = function(at, target, up) return look(at, target - at, up) end,
		lookAlong = look,
		new = function(...)
			local at, target = ...
			if nselect("#", ...) == 2 and ntypeof(target) == "Vector3" then return look(at, target - at) end
			return rb.CFrame.new(...)
		end,
	} }
	local function datatype(name)
		local native = rb[name]
		local t = {}
		return setmetatable(t, {
			__index = function(_, key)
				local ok, m = false, nil
				if native then ok, m = npcall(function() return native[key] end) end
				if FIXED[name] and FIXED[name][key] then ok, m = true, FIXED[name][key] end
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
					if name:find("Params$") then
						return finish(expr, name, function(v)
							local out = sym({ expr = v, ty = name })
							local p = S[out].props
							if name ~= "CatalogSearchParams" then
								p.CollisionGroup, p.RespectCanCollide, p.FilterDescendantsInstances = "Default", false, {}
								p.FilterType, p.BruteForceAllSlow = enumItem("RaycastFilterType", "Exclude"), false
								if name == "RaycastParams" then p.IgnoreWater = false else p.MaxParts = 0 end
							end
							return out
						end)
					end
					if name == "Path2DControlPoint" then
						local at, left, right = ...
						local zero = result(rb.UDim2.new(0, 0, 0, 0), "UDim2.new(0, 0, 0, 0)", true)
						return sym({ expr = expr, ty = name, props = { Position = at or zero, LeftTangent = left or zero, RightTangent = right or zero } })
					end
					if name:find("CurveKey$") then
						local time, value, mode = ...
						return sym({ expr = expr, ty = name, curve = true, props = { Time = time or 0, Value = value or 0, Interpolation = mode or enumItem("KeyInterpolationMode", "Cubic") } })
					end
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
		"OverlapParams", "PathWaypoint", "DockWidgetPluginGuiInfo", "CatalogSearchParams", "FloatCurveKey", "RotationCurveKey", "ValueCurveKey", "Path2DControlPoint", "AdReward", "ScopedInstanceIdentity" } do
		backing[name] = datatype(name)
	end
	-- fonts
	local function font(family, weight, style, expr)
		local w, st = info(weight), info(style)
		if family == nil then nerror("Argument 1 missing or nil", 0) end
		return sym({ expr = expr, ty = "Font", font = true, props = { Family = family, Weight = weight or enumItem("FontWeight", "Regular"), Style = style or enumItem("FontStyle", "Normal"),
			Bold = w ~= nil and w.item ~= nil and api.enums.FontWeight.items[w.item] >= 600 } }), st
	end
	backing.Font = {
		new = builtin("Font.new", function(family, w, st) return (font(family, w, st, "Font.new(" .. serArgs(family, w, st) .. ")")) end),
		fromName = builtin("Font.fromName", function(name, w, st)
			local n = plain(name, "string")
			if ntype(n) ~= "string" or not info(name) and not n:find("^[%w_%-]+$") then nerror("Font name must only contain alphanumeric characters, underscores and dashes", 0) end
			return (font(result("rbxasset://fonts/families/" .. n .. ".json", '"rbxasset://fonts/families/" .. ' .. ser(name) .. ' .. ".json"', isConst(name)), w, st, "Font.fromName(" .. serArgs(name, w, st) .. ")"))
		end),
		fromId = builtin("Font.fromId", function(id, w, st)
			return (font(result("rbxassetid://" .. fmt("%d", plain(id, "number")), '"rbxassetid://" .. ' .. ser(id), isConst(id)), w, st, "Font.fromId(" .. serArgs(id, w, st) .. ")"))
		end),
		fromEnum = builtin("Font.fromEnum", function(e)
			local i = info(e)
			local ok, f = npcall(function() return rb.Font.fromEnum(rb.Enum.Font[i.item]) end)
			if not ok then
				if i and not i.item then return (font("", nil, nil, "Font.fromEnum(" .. ser(e) .. ")")) end
				nerror("Font.fromEnum: unsupported font " .. ntostring(i and i.item), 0)
			end
			return (font(f.Family, enumItem("FontWeight", f.Weight.Name), enumItem("FontStyle", f.Style.Name), "Font.fromEnum(" .. ser(e) .. ")"))
		end),
	}
	-- content references: equal when they point at the same thing
	local contents = {}
	local function content(uri, expr, const)
		if const and contents[uri] then return contents[uri] end
		local out = sym({ expr = expr, ty = "Content", closed = true, const = const, props = { SourceType = enumItem("ContentSourceType", uri == "" and "None" or "Uri"), Uri = uri ~= "" and result(uri, expr .. ".Uri", const) or nil } })
		if const then contents[uri] = out end
		return out
	end
	backing.Content = {
		none = content("", "Content.none", true),
		fromUri = builtin("Content.fromUri", function(uri)
			if ntype(plain(uri, "string")) ~= "string" then nerror("invalid argument #1 to 'fromUri' (string expected)", 0) end
			return content(plain(uri, "string"), "Content.fromUri(" .. ser(uri) .. ")", isConst(uri))
		end),
		fromAssetId = builtin("Content.fromAssetId", function(id)
			if ntype(plain(id, "number")) ~= "number" then nerror("invalid argument #1 to 'fromAssetId' (number expected)", 0) end
			return content("rbxassetid://" .. fmt("%d", plain(id, "number")), "Content.fromAssetId(" .. ser(id) .. ")", isConst(id))
		end),
		fromObject = builtin("Content.fromObject", function(o)
			return sym({ expr = "Content.fromObject(" .. ser(o) .. ")", ty = "Content", props = { SourceType = enumItem("ContentSourceType", "Object"), Object = o } })
		end),
	}
	local SPEC = { int = "%d", fixed = "%.2f", num = "%s", hex = "%x", HEX = "%X", iso8601 = "%s", shorttime = "%s", datetime = "%s", string = "%s", translate = "%s", [""] = "%s" }
	-- translations: `{1:int}` placeholders of a LocalizationTable
	METHODS.SetEntryValue = function(self, i, key, source, context, locale, text)
		if i.created ~= true then return false end
		for spec in (plain(text, "string") or ""):gmatch("{([^}]*)}") do
			local how = spec:match("^[^:]*:(.*)$") or ""
			if not SPEC[how] then nerror("Invalid format specifier: " .. how, 0) end
		end
		i.entries = i.entries or {}
		i.entries[plain(key, "string") or ""] = { source = source, locale = plain(locale, "string"), text = text }
		return false
	end
	METHODS.GetTranslator = function(self, i, locale)
		if i.created ~= true then return false end
		return true, finish(atom(self) .. ":GetTranslator(" .. serArgs(locale) .. ")", "translator", function(n)
			return instance("Translator", n, { name = "Translator", created = true, unique = true, entries = i.entries or {}, props = { LocaleId = locale } })
		end)
	end
	METHODS.FormatByKey = function(self, i, key, args)
		if not i.entries then return false end
		local e = i.entries[plain(key, "string") or ""]
		if not e then nerror(fmt('LocalizationTable or parent tables do not contain a translation for key "%s" for locale "%s"', ntostring(plain(key, "string")), ntostring(plain(i.props.LocaleId, "string"))), 0) end
		local const = isConst(key) and isConst(e.text)
		local out = plain(e.text, "string"):gsub("{([^}]*)}", function(spec)
			local name, how = spec:match("^([^:]*):?(.*)$")
			local form = SPEC[how]
			if not form then nerror("Invalid format specifier: " .. how, 0) end
			local v = ntype(args) == "table" and (args[ntonumber(name) or name]) or nil
			if v == nil then nerror("Missing argument " .. name, 0) end
			const = const and isConst(v)
			v = real(v)
			if form == "%d" then v = nmath.floor(ntonumber(v) or 0) end
			return fmt(form, form == "%s" and ntostring(v) or v)
		end)
		return true, result(out, atom(self) .. ":FormatByKey(" .. serArgs(key, args) .. ")", const)
	end
	METHODS.Translate = function(self, i, context, text)
		if not i.entries then return false end
		for _, e in i.entries do
			if real(e.source) == real(text) then return true, e.text end
		end
		return false
	end
	-- bindables the script made call straight back into it
	METHODS.Invoke = function(self, i, ...)
		local f = i.created == true and i.props.OnInvoke
		if ntype(f) ~= "function" then return false end
		local function copy(v, seen)
			if ntype(v) ~= "table" then return v end
			if seen[v] then return seen[v] end
			local out = {}
			seen[v] = out
			for k, x in nnext, v do out[k] = copy(x, seen) end
			return out
		end
		local a = ntable.pack(...)
		for k = 1, a.n do a[k] = copy(a[k], {}) end
		local out = ntable.pack(f(ntable.unpack(a, 1, a.n)))
		for k = 1, out.n do out[k] = copy(out[k], {}) end
		return true, ntable.unpack(out, 1, out.n)
	end

	-- SharedTable: a real container, so the script reads back what it stored
	local function sharedTable(from, expr, frozen, deep)
		local props = {}
		for k, v in from do
			if ntype(v) == "table" then v = sharedTable(v, expr .. "." .. ntostring(k), frozen, deep)
			elseif info(v) and S[v].shared and deep then v = sharedTable(S[v].props, expr .. "." .. ntostring(k), frozen, deep)
			elseif ntype(v) == "function" or ntype(v) == "thread" then nerror("Unsupported value type " .. ntype(v) .. " for a SharedTable", 0) end
			props[k] = v
		end
		return sym({ expr = expr, ty = "SharedTable", shared = { frozen = frozen or false }, props = props })
	end
	local function stored(st)
		local i = info(st)
		if not i or not i.shared then nerror("invalid argument #1 (SharedTable expected, got " .. ntype(st) .. ")", 0) end
		return i
	end
	local ST = {}
	ST.new = function(t)
		if t ~= nil and ntype(t) ~= "table" then nerror("invalid argument #1 to 'new' (table expected, got " .. ntype(t) .. ")", 0) end
		return sharedTable(t or {}, "SharedTable.new(" .. (t and ser(t) or "") .. ")")
	end
	ST.isFrozen = function(st) return stored(st).shared.frozen end
	ST.size = function(st)
		local n = 0
		for _ in stored(st).props do n += 1 end
		return n
	end
	ST.clone = function(st, deep) return sharedTable(stored(st).props, "SharedTable.clone(" .. serArgs(st, deep) .. ")", false, deep) end
	ST.cloneAndFreeze = function(st, deep) return sharedTable(stored(st).props, "SharedTable.cloneAndFreeze(" .. serArgs(st, deep) .. ")", true, deep) end
	local function writable(st)
		local i = stored(st)
		if i.shared.frozen then nerror("Cannot modify a frozen SharedTable", 0) end
		return i
	end
	ST.clear = function(st) ntable.clear(writable(st).props) end
	ST.increment = function(st, k, by)
		local i = writable(st)
		local old = i.props[real(k)] or 0
		if ntype(old) ~= "number" then nerror("Cannot increment a non-number value", 0) end
		i.props[real(k)] = old + plain(by, "number")
		return old
	end
	ST.update = function(st, k, f)
		local i = writable(st)
		i.props[real(k)] = f(i.props[real(k)])
	end
	for name, f in ST do ST[name] = builtin("SharedTable." .. name, f) end
	backing.SharedTable = ST

	METHODS.Resize = function(self, i, face, by)
		local side, d = info(face), real(by)
		if i.created ~= true or not side or ntype(d) ~= "number" then return false end
		local size, cf = real(i.props.Size), real(i.props.CFrame)
		if ntypeof(size) ~= "Vector3" then size = rb.Vector3.new(4, 1.2, 2) end
		if ntypeof(cf) ~= "CFrame" then cf = rb.CFrame.new() end
		local n = ({ Right = { 1, 0, 0 }, Top = { 0, 1, 0 }, Back = { 0, 0, 1 }, Left = { -1, 0, 0 }, Bottom = { 0, -1, 0 }, Front = { 0, 0, -1 } })[side.item]
		emit(atom(self) .. ":Resize(" .. serArgs(face, by) .. ")")
		local grown = rb.Vector3.new(size.X + nmath.abs(n[1]) * d, size.Y + nmath.abs(n[2]) * d, size.Z + nmath.abs(n[3]) * d)
		if nmath.min(grown.X, grown.Y, grown.Z) < 0.05 then return true, false end
		cf = cf * rb.CFrame.new(n[1] * d / 2, n[2] * d / 2, n[3] * d / 2)
		i.props.Size, i.props.CFrame, i.props.Position = fixed(grown), fixed(cf), fixed(cf.Position)
		return true, true
	end
	local times = {}
	local function dateTime(ms, expr, const)
		if const and times[ms] then return times[ms] end
		local out = sym({ expr = expr, ty = "DateTime", ms = ms, const = const })
		S[out].props.UnixTimestamp = result(ms // 1000, expr .. ".UnixTimestamp", const)
		S[out].props.UnixTimestampMillis = result(ms, expr .. ".UnixTimestampMillis", const)
		if const then times[ms] = out end
		return out
	end
	backing.DateTime = {
		now = builtin("DateTime.now", function() return dateTime(1798000000000 + nmath.floor(W.now * 1000), "DateTime.now()") end),
		fromUnixTimestamp = builtin("DateTime.fromUnixTimestamp", function(t) return dateTime((plain(t, "number") or 0) * 1000, "DateTime.fromUnixTimestamp(" .. ser(t) .. ")", isConst(t)) end),
		fromUnixTimestampMillis = builtin("DateTime.fromUnixTimestampMillis", function(t) return dateTime(plain(t, "number") or 0, "DateTime.fromUnixTimestampMillis(" .. ser(t) .. ")", isConst(t)) end),
	}
	for _, kind in { "Universal", "Local" } do
		backing.DateTime["from" .. kind .. "Time"] = builtin("DateTime.from" .. kind .. "Time", function(...)
			local a = { ... }
			for k, v in a do a[k] = plain(v, "number") end
			local at = os.time({ year = a[1] or 1970, month = a[2] or 1, day = a[3] or 1, hour = a[4] or 0, min = a[5] or 0, sec = a[6] or 0 })
			return dateTime(at * 1000 + (a[7] or 0), "DateTime.from" .. kind .. "Time(" .. serArgs(...) .. ")", not anySym(...))
		end)
	end
	backing.DateTime.fromIsoDate = builtin("DateTime.fromIsoDate", function(iso)
		local y, mo, d, h, mi, sec, frac = (plain(iso, "string") or ""):match("^(%d%d%d%d)%-(%d%d)%-(%d%d)[T ]?(%d?%d?):?(%d?%d?):?(%d?%d?)%.?(%d*)")
		if not y then return nil end
		y, mo, d, h, mi, sec = ntonumber(y), ntonumber(mo), ntonumber(d), ntonumber(h) or 0, ntonumber(mi) or 0, ntonumber(sec) or 0
		local leap = y % 4 == 0 and (y % 100 ~= 0 or y % 400 == 0)
		local days = { 31, leap and 29 or 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }
		if not days[mo] or d < 1 or d > days[mo] or h > 23 or mi > 59 or sec > 59 then return nil end
		-- days since 1970-01-01 (proleptic Gregorian)
		local yy = mo <= 2 and y - 1 or y
		local era = yy // 400
		local yoe = yy - era * 400
		local doy = (153 * (mo + (mo > 2 and -3 or 9)) + 2) // 5 + d - 1
		local n = era * 146097 + yoe * 365 + yoe // 4 - yoe // 100 + doy - 719468
		local ms = (n * 86400 + h * 3600 + mi * 60 + sec) * 1000 + (ntonumber((frac .. "000"):sub(1, 3)) or 0)
		return dateTime(ms, "DateTime.fromIsoDate(" .. ser(iso) .. ")", isConst(iso))
	end)
	METHODS.FormatUniversalTime = function(self, i, form)
		if not i.ms then return false end
		local t = os.date("!*t", i.ms // 1000)
		local month, day = os.date("!%B", i.ms // 1000), os.date("!%A", i.ms // 1000)
		local h12 = (t.hour + 11) % 12 + 1
		local token = {
			YYYY = t.year, YY = fmt("%02d", t.year % 100), MMMM = month, MMM = month:sub(1, 3), MM = fmt("%02d", t.month), M = t.month,
			DDDD = fmt("%03d", t.yday), DDD = t.yday, DD = fmt("%02d", t.day), D = t.day, dddd = day, ddd = day:sub(1, 3), dd = day:sub(1, 2), d = t.wday - 1,
			HH = fmt("%02d", t.hour), H = t.hour, hh = fmt("%02d", h12), h = h12, mm = fmt("%02d", t.min), m = t.min, ss = fmt("%02d", t.sec), s = t.sec,
			SSS = fmt("%03d", i.ms % 1000), SS = fmt("%02d", i.ms % 1000 // 10), S = i.ms % 1000 // 100, A = t.hour < 12 and "AM" or "PM", a = t.hour < 12 and "am" or "pm", X = i.ms // 1000, x = i.ms, Z = "+00:00", ZZ = "+0000",
			LT = fmt("%d:%02d %s", h12, t.min, t.hour < 12 and "AM" or "PM"), L = fmt("%02d/%02d/%04d", t.month, t.day, t.year), LL = fmt("%s %d, %d", month, t.day, t.year),
		}
		token.LTS = fmt("%d:%02d:%02d %s", h12, t.min, t.sec, token.A)
		token.LLL, token.LLLL = token.LL .. " " .. token.LT, day .. ", " .. token.LL .. " " .. token.LT
		local text, at, out = plain(form, "string") or "", 1, {}
		while at <= #text do
			local literal = text:match("^%[([^%]]*)%]", at)
			if literal then
				out[#out + 1] = literal
				at += #literal + 2
			else
				local hit
				for size = 4, 1, -1 do
					local piece = text:sub(at, at + size - 1)
					if #piece == size and token[piece] ~= nil then hit = piece break end
				end
				out[#out + 1] = hit and ntostring(token[hit]) or text:sub(at, at)
				at += hit and #hit or 1
			end
		end
		return true, result(concat(out), atom(self) .. ":FormatUniversalTime(" .. ser(form) .. ")", i.const)
	end
	METHODS.FormatLocalTime = METHODS.FormatUniversalTime
	-- sets of security capabilities, and handles that point at an instance
	local capabilitySets = {}
	backing.SecurityCapabilities = { new = builtin("SecurityCapabilities.new", function(...)
		local names, set = {}, {}
		for k = 1, nselect("#", ...) do
			local i = info((nselect(k, ...)))
			if not i or i.enum ~= "SecurityCapability" then nerror(fmt("invalid argument #%d to 'new' (SecurityCapability expected)", k), 0) end
			if not set[i.item] then names[#names + 1] = i.item end
			set[i.item] = true
		end
		ntable.sort(names)
		local key = concat(names, ",")
		capabilitySets[key] = capabilitySets[key] or sym({ expr = "SecurityCapabilities.new(" .. serArgs(...) .. ")", ty = "SecurityCapabilities", capabilities = set, const = true })
		return capabilitySets[key]
	end) }
	METHODS.Contains = function(self, i, ...)
		if not i.capabilities then return false end
		for k = 1, nselect("#", ...) do
			local o = info((nselect(k, ...)))
			if o and o.item and not i.capabilities[o.item] then return true, false end
			for name in o and o.capabilities or {} do
				if not i.capabilities[name] then return true, false end
			end
		end
		return true, true
	end
	backing.InstanceHandle = { new = builtin("InstanceHandle.new", function(o)
		return sym({ expr = "InstanceHandle.new(" .. (o == nil and "" or ser(o)) .. ")", ty = "InstanceHandle", handle = { o } })
	end) }
	METHODS.Get = function(self, i)
		if not i.handle then return false end
		return true, i.handle[1]
	end
	backing.stats = builtin("stats", function() return getService("Stats") end)
	METHODS.ToIsoDate = function(self, i)
		if not i.ms then return false end
		return true, result(os.date("!%Y-%m-%dT%H:%M:%SZ", i.ms // 1000), atom(self) .. ":ToIsoDate()", i.const)
	end
	METHODS.ToUniversalTime = function(self, i)
		if not i.ms then return false end
		local d = os.date("!*t", i.ms // 1000)
		return true, { Year = d.year, Month = d.month, Day = d.day, Hour = d.hour, Minute = d.min, Second = d.sec, Millisecond = i.ms % 1000 }
	end
	METHODS.ToLocalTime = METHODS.ToUniversalTime
	backing.Random = { new = builtin("Random.new", function(seed)
		local state = (plain(seed, "number") or 7) % 2147483647
		return sym({ expr = "Random.new(" .. (seed == nil and "" or ser(seed)) .. ")", ty = "Random", rng = function()
			state = (state * 48271 + 11) % 2147483647
			return state / 2147483647
		end })
	end) }
	METHODS.NextNumber = function(self, i, a, b)
		a, b = plain(a, "number") or 0, plain(b, "number") or 1
		return i.rng ~= nil, i.rng and a + i.rng() * (b - a)
	end
	METHODS.NextInteger = function(self, i, a, b)
		a, b = plain(a, "number") or 0, plain(b, "number") or 1
		return i.rng ~= nil, i.rng and nmath.floor(a + i.rng() * (b - a + 1))
	end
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
	-- executors raise for anything that is not a function; protectors probe that with a name such as "loadstring"
	local function closure(f, name)
		if ntype(f) ~= "function" and not info(f) then nerror(fmt("invalid argument #1 to '%s' (function expected, got %s)", name, f == nil and "no value" or ntype(f)), 0) end
		return f
	end
	G_.iscclosure = function(f) return FN[closure(f, "iscclosure")] ~= nil or info(f) ~= nil or (REF[f] ~= nil and REF[f].cclosure == true) end
	G_.islclosure = function(f) return not G_.iscclosure(closure(f, "islclosure")) end
	G_.isexecutorclosure = function(f) return FN[closure(f, "isexecutorclosure")] == nil and info(f) == nil end
	G_.isourclosure, G_.checkclosure, G_.is_synapse_function = G_.isexecutorclosure, G_.isexecutorclosure, G_.isexecutorclosure
	G_.getrawmetatable = function(o)
		local i = info(o)
		if not i then return ntype(o) == "table" and (W.meta[o] or rawmt(o)) or nil end
		return finish("getrawmetatable(" .. ser(o) .. ")", "mt", function(n)
			local props = { __metatable = "The metatable is locked", __type = i.ty }
			for _, k in { "__index", "__newindex", "__namecall", "__tostring", "__eq" } do props[k] = sym({ expr = n .. "." .. k, ty = "function" }) end
			return sym({ expr = n, ty = "table", props = props })
		end)
	end
	-- true when `f` is a script function; the first time the whole script is rewritten to allow it
	local function own(f)
		if ntype(f) ~= "function" or FN[f] then return false end
		if not opts.deep then opts.wantDeep = true end
		return opts.deep == true
	end
	G_["debug.getupvalues"] = function(f)
		if ntype(f) ~= "function" or G_.iscclosure(f) then return {} end
		if own(f) then
			emit("debug.getupvalues(" .. ser(f) .. ")")
			local u = W.upvalues[f]
			local r = u and ntable.pack(u.get()) or { 0 }
			return ntable.move(r, 2, r[1] + 1, 1, {})
		end
		return finish("debug.getupvalues(" .. ser(f) .. ")", "upvalues", function(n) return sym({ expr = n, ty = "table", elem = "any" }) end)
	end
	G_["debug.getupvalue"] = function(f, k)
		if ntype(f) ~= "function" or G_.iscclosure(f) then return nil end
		if own(f) then
			emit("debug.getupvalue(" .. serArgs(f, k) .. ")")
			local u = W.upvalues[f]
			local r = u and ntable.pack(u.get()) or { 0 }
			local at = plain(k, "number")
			if ntype(at) ~= "number" or at < 1 or at > r[1] then nerror("upvalue index out of range", 0) end
			return r[at + 1]
		end
		return finish("debug.getupvalue(" .. serArgs(f, k) .. ")", "upvalue")
	end
	G_["debug.setupvalue"] = function(f, k, v)
		emit("debug.setupvalue(" .. serArgs(f, k, v) .. ")")
		local u = own(f) and W.upvalues[f]
		if u then u.set(plain(k, "number"), v) end
	end
	G_.isreadonly = function(t)
		if ntype(t) ~= "table" then return false end
		if W.locked[t] ~= nil then return W.locked[t] end
		return ntable.isfrozen(t)
	end
	G_.setreadonly = function(t, on)
		emit("setreadonly(" .. serArgs(t, on) .. ")")
		if ntype(t) == "table" then W.locked[t] = on == true end
	end
	G_.makereadonly = function(t)
		emit("makereadonly(" .. ser(t) .. ")")
		if ntype(t) == "table" then W.locked[t] = true end
	end
	G_.makewriteable = function(t)
		emit("makewriteable(" .. ser(t) .. ")")
		if ntype(t) == "table" then W.locked[t] = false end
	end
	G_.setrawmetatable = function(t, m)
		emit("setrawmetatable(" .. serArgs(t, m) .. ")")
		if ntype(t) == "table" then
			npcall(setmetatable, t, m)
			W.meta[t] = m
		end
		return t
	end
	G_.filtergc = function(...)
		return sym({ expr = "filtergc(" .. serArgs(...) .. ")", ty = "table", elem = "any" })
	end
	local identity = 8
	G_.getthreadidentity = function() return identity end
	for _, name in { "setthreadidentity", "setidentity", "setthreadcontext" } do
		G_[name] = function(n)
			emit(name .. "(" .. ser(n) .. ")")
			identity = plain(n, "number") or identity
		end
	end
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
	G_.delfolder = function(p)
		emit("delfolder(" .. ser(p) .. ")")
		local at = plain(p, "string")
		for name in files do
			if name == at or ntype(name) == "string" and name:sub(1, #at + 1) == at .. "/" then files[name] = nil end
		end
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
		W.risks += 1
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
			W.risks += 1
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
		if own(target) and ntype(hook) == "function" then
			local run = W.hook(target, hook)
			if W.light then
				emit("hookfunction(" .. serArgs(target, hook) .. ")")
				return run
			end
		end
		return finish("hookfunction(" .. serArgs(target, hook) .. ")", "old", original("hookfunction"))
	end
	G_.replaceclosure = G_.hookfunction
	G_.restorefunction = function(f)
		emit("restorefunction(" .. ser(f) .. ")")
		if ntype(f) == "function" then W.unhook(f) end
	end
	G_.hookmetamethod = function(object, name, hook)
		if ntype(hook) == "function" and not FN[hook] then
			local ps = { { Name = "self", Type = { Category = "Class", Name = "Instance" } } }
			if plain(name, "string") ~= "__namecall" then ps[2] = { Name = "key", Type = { Category = "Primitive", Name = "string" } } end
			if plain(name, "string") == "__newindex" then ps[3] = { Name = "value" } end
			if plain(name, "string") == "__namecall" then ps[2] = { Name = "..." } end
			refOf(hook, ps)
		end
		return finish("hookmetamethod(" .. serArgs(object, name, hook) .. ")", "old", original("hookmetamethod"))
	end
	setPath("Drawing.Fonts", { UI = 0, System = 1, Plex = 2, Monospace = 3 })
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
		local proxy = setmetatable({}, {
			__index = store,
			__newindex = function(_, k, v)
				if ntype(v) == "function" and not FN[v] then refOf(v, nil, name and name .. "." .. ntostring(k) or ntostring(k)) end
				local target = isName(k) and (name and name .. "." .. k or k) or (name or "getfenv()") .. "[" .. ser(k) .. "]"
				-- a VM that sets the same closure again and again changes nothing worth showing twice
				local old = rawget(store, k)
				if W.light and ntype(v) == "function" and ntype(old) == "function" and REF[v] and REF[old] and REF[v].where == REF[old].where then
					store[k] = v
					return
				end
				-- bookkeeping of a protector's own VM ("_d1881c_f6bf5b7b78bb4383_142b35_") is not script code
				if not (ntype(k) == "string" and k:find("^_") and k:find(("%x"):rep(12)) and ntype(v) == "number") then emit(target .. " = " .. ser(v)) end
				store[k] = v
			end,
			__iter = function() return nnext, store end,
		})
		W.stores[proxy] = store
		return proxy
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
	for _, name in { "string", "math", "table", "bit32", "utf8", "buffer", "os", "coroutine", "task", "vector" } do ntable.freeze(backing[name]) end
	backing.getrenv = builtin("getrenv", function() return renv end)
	W.env = env

	local function T()
		if W.light then return end
		local x = cur()
		x.n += 1
		x.events[x.n] = { k = "C", t = "a loop that freezes the script was skipped here" }
	end
	-- closures the script inspects or hooks itself; needs code rewritten with `deep`
	local hooked, anyHook, target = {}, false, nil
	local function U(f, get, set)
		if get then W.upvalues[f] = { get = get, set = set } end
		return f
	end
	local function H()
		if not anyHook then return false end
		local f = debug.info(2, "f")
		local h = hooked[f]
		if not h then return false end
		if h.bypass then
			h.bypass = false
			return false
		end
		target = h
		return true
	end
	local function Q(...) return target.hook(...) end
	W.hook = function(f, hook)
		local before = hooked[f]
		local h = { hook = hook }
		hooked[f], anyHook = h, true
		return function(...)
			if before then return before.hook(...) end
			h.bypass = true
			return f(...)
		end
	end
	W.unhook = function(f) hooked[f] = nil end
	W.direct = function(f) -- the explorer wants the function itself, not its hook
		if hooked[f] then hooked[f].bypass = true end
	end
	local hooks = { V, I, X, E, NE, LT, LE, GT, GE, N, L, Z, Y, F, G, B, K, M_, T, U, H, Q, Sy }
	backing.__catlog_rt = function() return ntable.unpack(hooks) end
	for k, name in { "__cV", "__cI", "__cX", "__cE", "__cNE", "__cLT", "__cLE", "__cGT", "__cGE", "__cN", "__cL", "__cZ", "__cY", "__cF", "__cG", "__cB", "__cK", "__cM", "__cT", "__cU", "__cH", "__cQ", "__cS" } do backing[name] = hooks[k] end
	W.info, W.real, W.builtins = info, real, FN
	return W
end

return M
