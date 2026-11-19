--!nocheck
--[[
	catlog.luau - CatLog: dynamic deobfuscation runtime (fake Roblox/executor environment).

	This runtime executes the script against a fake Roblox environment made of
	logging proxies and reconstructs readable Luau from observed operations.
	It records behavior rather than recovering the original source.

	harness.build_harness prepends locals before this file, e.g.:
		__SOURCE  : string  - the protected script
		__CONFIG  : table   - options (see CFG below)
]]

local CFG = __CONFIG or {}
local K = {}
-- Recuperacion de payloads (--recover): un obfuscador grande casi nunca ejecuta
-- su payload dentro del harness (lo decodifica y luego aborta por un chequeo de
-- integridad, un bucle que el watchdog corta, o porque espera algo del cliente).
-- Este modo no intenta "entender" al VM: captura los datos que pasa por las
-- primitivas de construccion de strings y los entrega como artefactos aparte.
local RECOVER = CFG.recover and {
	parts = {},        -- trozos decodificados (se concatenan al final)
	n = 0, seen = {},
	loads = {},
}
local REC_MAX = CFG.recover_max or 4 * 1024 * 1024
local recoverFlush = nil   -- lo define la instrumentacion de string.char
-- Ojo: este bloque vive ARRIBA del harness, antes de que exista R/`, asi que usa
-- las funciones nativas de Lua. Corre en el runtime del harness (no en el ENV).
local CODE_HINTS = { "local%%s", "function", "return%%s", "game:", "game%.",
	"Instance%.new", "task%.wait", "task%.spawn", "then%%s", "elseif", "require%(",
	"GetService", "Vector3", "CFrame" }
local REC_CODE = {}          -- trozos que parecen codigo
local REC_BLOBS = {}         -- strings largos (posibles scripts ofuscados enteros)
local function codeScore(s)
	local n = 0
	for i = 1, #CODE_HINTS do
		local _, c = string.gsub(s, CODE_HINTS[i], "")
		if c > 0 then n = n + 1 end
	end
	return n
end
local function recAddSource(s, kind)
	if codeScore(s) >= 4 then
		table.insert(REC_CODE, s)
	elseif #s >= 512 then
		table.insert(REC_BLOBS, s)
	end
end
local function recAdd(s, kind)
	if RECOVER == nil then return end
	if type(s) ~= "string" or #s < (CFG.recover_min or 24) then return end
	if RECOVER.seen[s] then return end
	if RECOVER.n + #s > REC_MAX then return end
	RECOVER.seen[s] = true
	RECOVER.n = RECOVER.n + #s
	table.insert(RECOVER.parts, s)
	if CFG.recover_src then recAddSource(s, kind or "blob") end
end

-- APIs que el executor añade y que NO deben aparecer en getrenv()
local EXEC_APIS = "getgenv,getrenv,getgc,getreg,getrawmetatable,setrawmetatable,hookmetamethod,getnamecallmethod,hookfunction,replaceclosure,clonefunction,cloneref,compareinstances,checkcaller,iscclosure,islclosure,isexecutorclosure,newcclosure,getconnections,firesignal,getinstances,getnilinstances,getscripts,getloadedmodules,getrunningscripts,getsenv,getscriptclosure,getscriptbytecode,getscripthash,setreadonly,isreadonly,gethiddenproperty,sethiddenproperty,isscriptable,setscriptable,setfpscap,setclipboard,request,http_request,identifyexecutor,getexecutorname,protectgui,gethui,queue_on_teleport,crypt,Drawing,WebSocket,writefile,readfile,isfile,isfolder,makefolder,delfolder,listfiles,appendfile,getcustomasset,setthreadidentity,getthreadidentity,getcallbackvalue,setcallbackvalue,getfunctionhash,fireclickdetector,firetouchinterest,setrbxclipboard,getnilinstances,loadstring"
K.MAX_STMTS = CFG.max_stmts or 250000
K.MAX_BLOCK = CFG.max_block or 25000
-- Checks often contain many independent waits; a low global cap cuts them off.
-- Repeating loops are also bounded by the time/statement watchdogs.
K.MAX_WAITS = CFG.max_waits or 2000
K.MAX_DEPTH = CFG.max_depth or 24
-- How many iterator loops (`for ... in ipairs(x) do`) may sit unfinished on the
-- stack at once. A loop body that leaves by `break`/`return` never calls its
-- iterator again and there is no hook a trace can put on a `break`, so that
-- block stays open. Without a bound, a script with a `break` in a loop over a
-- class list nests everything that follows inside that loop: `4k dtc` (4096
-- checks, two such loops each) came out 1250 levels deep, which no Luau
-- compiler accepts. Past the bound the trace closes the deepest open loop and
-- the new one becomes its sibling, which is what actually happened.
K.MAX_ITER = CFG.max_iter or 8
-- Depth the rendered tree may reach (a `then`/`for`/`function` body is one
-- level). Luau gives up on very deep nesting when compiling the result; 40 is
-- far past anything a readable script has.
K.MAX_DEPTH_TREE = CFG.max_tree_depth or 40
K.TIME_BUDGET = CFG.time_budget or 30

-- untouched references to the real globals
local R = {
	type = type, typeof = typeof, tostring = tostring, tonumber = tonumber,
	pairs = pairs, ipairs = ipairs, next = next, select = select,
	rawget = rawget, rawset = rawset, rawequal = rawequal, rawlen = rawlen,
	setmetatable = setmetatable, getmetatable = getmetatable,
	pcall = pcall, xpcall = xpcall, error = error,
	getfenv = getfenv, setfenv = setfenv, loadstring = loadstring,
	newproxy = newproxy, print = print, clock = os.clock,
	unpack = table.unpack, insert = table.insert, concat = table.concat,
	remove = table.remove, fmt = string.format, rep = string.rep,
	gsub = string.gsub, match = string.match, byte = string.byte,
	sub = string.sub, find = string.find, sort = table.sort,
	floor = math.floor, huge = math.huge, max = math.max,
	-- (lo que el runtime y el modulo de executor necesitan de verdad; R solo
	-- llevaba un subconjunto y llamar a una que faltaba daba "call a nil value")
	char = string.char, lower = string.lower, upper = string.upper,
	abs = math.abs, min = math.min, sqrt = math.sqrt, sin = math.sin,
	round = math.round, fmod = math.fmod, tointeger = math.floor,
	ceil = math.ceil, pi = math.pi,
}
local REAL_G = R.getfenv(0)
-- entorno de arranque del chunk (el "juego" para getrenv): se captura antes de
-- que el runtime monte su propio ENV.
local ENV0 = {}
-- getrenv(): entorno del juego tal cual lo ve el script (antes de los shadows
-- de mas abajo). Se rellena al final del montaje.
GAME_ENV = nil
local HARNESS_SRC0 = debug.info(1, "s")

-- native mode: the harness runs inside Roblox itself (Studio). Pure engine
-- objects then get a real twin, so values the engine computes (Path2D curve
-- math, datatype arithmetic, ...) are bit-exact. Output is collected and
-- returned by the chunk instead of printed.
local NATIVE = CFG.native and R.typeof(REAL_G.game) == "Instance"
local OUTBUF = {}
if NATIVE then
	R.print = function(...)
		local t = table.pack(...)
		for i = 1, t.n do t[i] = R.tostring(t[i]) end
		R.insert(OUTBUF, R.concat(t, "\t", 1, t.n))
		-- debug traces can be huge: keep only the tail (print_tail lines)
		if CFG.print_tail and #OUTBUF > 2 * CFG.print_tail then
			OUTBUF = table.move(OUTBUF, #OUTBUF - CFG.print_tail + 1, #OUTBUF, 1, {})
		end
	end
end
local START = R.clock()
-- Script-visible time advances when the mock yields without sleeping; runtime
-- budgets and watchdogs continue to use the real monotonic clock in R.clock.
K.waitElapsed = 0
K.scriptClock = function() return R.clock() + K.waitElapsed end

-- sentinels used to unwind the script
local LOOP = R.setmetatable({}, { __tostring = function() return "<catlog: loop truncated>" end })
local ABORT = R.setmetatable({}, { __tostring = function() return "<catlog: budget exhausted>" end })
local TAMPER = R.setmetatable({}, { __tostring = function() return "<catlog: anti-tamper suppressed>" end })
local ABORT_REASON = nil
K.tamperCount = 0
local TRIGGER, noteTrigger = nil, nil

---------------------------------------------------------------------------
-- output model
--   block = { lines = { stmt... }, waits = {...} }
--   stmt  = { text = "tokenised text" }
--         | { call = "tokenised call", res = proxy }
--         | { header = "tokenised", block = block }
--   Proxies are embedded in text as \1<id>\2, captured functions as \3<id>\4
--   so names can be decided after the run (only values that are actually used
--   get a local).
---------------------------------------------------------------------------
local ROOT = { lines = {}, waits = {} }
local STACK = { ROOT }
local stmtCount = 0

-- proto attribution (for folding repeated helpers, see fold.py): every
-- statement records which script functions (the obfuscator protos) were on the Lua
-- stack when it was emitted, outermost first, as "pid:invocation,...".
-- pf: closure -> proto (filled where the obfuscator makes closures), pid: proto -> id,
-- plast: id -> number of its latest entry (tells invocations apart)
local CHAIN = { pf = nil, pid = nil, plast = nil }
function CHAIN.get()
	local pf, pid, plast = CHAIN.pf, CHAIN.pid, CHAIN.plast
	local parts = {}
	local lvl = 3
	local inner = nil
	while true do
		local f = debug.info(lvl, "f")
		if f == nil then break end
		local proto = pf[f]
		local id = proto and pid[proto]
		if id then
			if id == 1 and #parts > 0 then inner = parts[1] end
			R.insert(parts, 1, id .. ":" .. R.tostring(plast[id]))
		end
		lvl += 1
	end
	-- the function the first proto (the VM root) called last: the script's
	-- main function when the obfuscator's bootstrap and the script share one VM
	-- (not a bootstrap probe helper: after it ran, the root itself emits more)
	CHAIN.seen = CHAIN.seen or {}
	if inner and parts[1] == "1:" .. R.tostring(plast[1]) then
		local c = R.tonumber(R.match(inner, "^(%d+):"))
		CHAIN.rootCallee = c
		CHAIN.seen[c] = CHAIN.seen[c] or "ok"
	elseif #parts == 1 and R.match(parts[1], "^1:") then
		for c in R.next, CHAIN.seen do CHAIN.seen[c] = "probe" end
	end
	return R.concat(parts, ",")
end

local function curBlock()
	return STACK[#STACK]
end


-- Latido y aborto desde CUALQUIER hilo: si el script se va a un task.spawn y
-- ahi dentro se pasa horas en la VM (bit/string), el hilo principal esta
-- dormido y el proceso se queda mudo hasta que lo matan. Estas funciones
-- calientes avisan por su cuenta (barato: una comparacion de reloj).
K.HOT_TICK = 0
local function hotTick()
	local now = R.clock()
	if now - K.HOT_TICK < 0.25 then return end
	K.HOT_TICK = now
	if ABORT_REASON then
		if coroutine.isyieldable() then coroutine.yield(ABORT) end
		R.error(ABORT, 0)
	end
	if now - START > K.TIME_BUDGET then
		ABORT_REASON = "time budget exhausted"
		R.error(ABORT, 0)
	end
	if CFG.heartbeat and now - (CFG._hb or START) > CFG.heartbeat then
		CFG._hb = now
		R.print("\0HB\n" .. R.rep(" ", 16384))
	end
end
K.hotTick = hotTick
K.abortHits = 0
local function checkBudget()
	-- a plugin's end hook running script code after the run (ironbrew1's
	-- capture pushes never-run protos through the VM's closure maker)
	if CHAIN.unlimited then return end
	if ABORT_REASON then
		-- the script's pcall swallowed the abort and it kept going (a loop
		-- around pcall): leave its thread by yielding (runInBlock / the main
		-- runner treat an ABORT yield as the abort)
		K.abortHits += 1
		if K.abortHits > 1 and coroutine.isyieldable() then coroutine.yield(ABORT) end
		R.error(ABORT, 0)
	end
	if stmtCount > K.MAX_STMTS then
		ABORT_REASON = "statement limit reached"
		R.error(ABORT, 0)
	end
	local now = R.clock()
	if now - START > K.TIME_BUDGET then
		ABORT_REASON = "time budget exhausted"
		R.error(ABORT, 0)
	end
	-- Alive signal. The watchdog kills the process when it prints nothing for
	-- N seconds and reads that silence as "stuck in a loop the tracer cannot
	-- see"; a detector walking thousands of checks through proxy calls is
	-- working, not stuck, so this path (called on every proxy call, every
	-- statement and every wrapped library function) also proves the run moves.
	-- Before this, `4k dtc` never printed a heartbeat (hotTick alone did not
	-- fire) and the bot reported "engine stopped before writing a result".
	K.hotTick()
end

local function emit(stmt)
	checkBudget()
	if CHAIN.syncGenv and not CHAIN.syncing then CHAIN.syncGenv() end
	local b = curBlock()
	if b.stopped then
		b.stopped += 1
		if b.stopped > 200 then
			ABORT_REASON = "a stopped loop kept running (its error was caught by the script)"
			R.error(ABORT, 0)
		end
		R.error(LOOP, 0)
	end
	stmtCount += 1
	if CHAIN.pf then stmt.chain = CHAIN.get() end
	closeLeftBlocks(stmt.chain)
	closeFinishedLoops()
	-- A block whose parent is already at the depth bound receives nothing
	-- more: the statements go to the nearest ancestor that can still hold
	-- them. This keeps the tree within what a Luau compiler parses; the
	-- blocks themselves still open and close where they did.
	b = curBlock()
	while (b.depth or 1) > K.MAX_DEPTH_TREE and b.pblock do b = b.pblock end
	R.insert(b.lines, stmt)
	-- flat per-thread tape (see onWait): the loop detector must see through
	-- blocks that never closed (a `for` over a stand-in object left by `break`)
	for i = #STACK, 1, -1 do
		local rb = STACK[i]
		if rb.isRoot or i == 1 then
			rb.tape = rb.tape or {}
			R.insert(rb.tape, { stmt = stmt, block = b })
			break
		end
	end
	if #b.lines > K.MAX_BLOCK then
		R.insert(b.lines, { text = "-- [catlog] block truncated after " .. K.MAX_BLOCK .. " statements" })
		b.stopped = 0
		R.error(LOOP, 0)
	end
	return stmt
end

local function comment(s)
	return emit({ text = "-- " .. s })
end

-- Close the iterator blocks the script left open by `break` or `return`.
-- Called from emit() with the chain of the statement about to be recorded: a
-- block opened by frame F is over as soon as a statement from another frame
-- appears (a real `for` statement always records at least one statement).
-- Scripts with no `CHAIN.get` (the obfuscator never exposed its protos) get no
-- chains, and inFrame() then says nothing about frames: nothing is closed.
---------------------------------------------------------------------------
-- proxies
---------------------------------------------------------------------------
local INFO = R.setmetatable({}, { __mode = "k" })
local BYID = {}
local nextId = 0
local PMT = {} -- shared metamethods, copied into each proxy's own metatable
local isMethodName, methodFn
local METHODP_REF

local function isP(v)
	return R.type(v) == "userdata" and INFO[v] ~= nil
end

-- Metamethod hooks, namecall state and proxy invalidation. Todo en una tabla
-- (HOOKS) porque el chunk de arriba esta en el limite de 200 locales de Luau.
local HOOKS = {
	callHook = setmetatable({}, { __mode = "k" }),  -- hookfunction: closure -> repl
	alias = setmetatable({}, { __mode = "k" }),     -- cloneref: clon -> original
	moduleTable = nil,                              -- getscriptclosure (lo pone el executor)
	conns = {},                                     -- clave de senal -> handlers conectados
	signals = {},                                   -- id de objeto -> senales ya creadas
	capName = setmetatable({}, { __mode = "k" }),   -- captura del script -> global que sustituye
	wantNames = false,                              -- publicar todas las claves de X en ENV
	meta = setmetatable({}, { __mode = "k" }),   -- object -> metamethods as reported
	hooks = setmetatable({}, { __mode = "k" }),  -- object -> actually hooked ones
	nc = {},                                     -- method names being namecalled
	ncHook = nil,                               -- hookmetamethod(game, "__namecall", f)
}
function HOOKS.invalidate(p)
	-- una referencia invalidada deja de ser valida; el proxy se reconstruye la
	-- proxima vez que se pide la instancia (ver "invalidated" en el index/next)
	if isP(p) then INFO[p].invalidated = true end
end
function HOOKS.raw(obj)
	if isP(obj) then
		local mt = {}
		for k, v in R.pairs(PMT) do mt[k] = v end
		return mt
	end
	return R.getmetatable(obj)
end
function HOOKS.set(obj, mt)
	if R.type(mt) ~= "table" then return end
	local cur = HOOKS.meta[obj]
	if cur == nil then cur = HOOKS.raw(obj) or {}; HOOKS.meta[obj] = cur end
	for k, v in R.pairs(mt) do cur[k] = v end
end

local function newP(info)
	nextId += 1
	info.id = nextId
	info.children = {}
	info.props = {}
	local p = R.newproxy(true)
	local mt = R.getmetatable(p)
	for k, f in PMT do
		mt[k] = f
	end
	INFO[p] = info
	BYID[nextId] = p
	return p
end

local function tok(p)
	return "\1" .. INFO[p].id .. "\2"
end

local function isIdent(s)
	return R.type(s) == "string" and R.match(s, "^[%a_][%w_]*$") ~= nil and not ({
		["and"] = 1, ["break"] = 1, ["do"] = 1, ["else"] = 1, ["elseif"] = 1, ["end"] = 1,
		["false"] = 1, ["for"] = 1, ["function"] = 1, ["if"] = 1, ["in"] = 1, ["local"] = 1,
		["nil"] = 1, ["not"] = 1, ["or"] = 1, ["repeat"] = 1, ["return"] = 1, ["then"] = 1,
		["true"] = 1, ["until"] = 1, ["while"] = 1, ["continue"] = 1,
	})[s]
end

local function quote(s)
	local out = R.gsub(s, '[%c"\\\128-\255]', function(c)
		if c == "\n" then return "\\n" end
		if c == "\t" then return "\\t" end
		if c == "\r" then return "\\r" end
		if c == '"' then return '\\"' end
		if c == "\\" then return "\\\\" end
		local b = R.byte(c)
		if b >= 128 then return c end -- keep UTF-8 as-is
		return "\\" .. b
	end)
	return '"' .. out .. '"'
end

local function fmtNumber(n)
	if n ~= n then return "0/0" end
	if n == R.huge then return "math.huge" end
	if n == -R.huge then return "-math.huge" end
	if n == R.floor(n) and n > -1e15 and n < 1e15 then
		return R.fmt("%d", n)
	end
	local s = R.fmt("%.14g", n)
	if R.tonumber(s) ~= n then s = R.fmt("%.17g", n) end
	return s
end

local fmt -- forward
local genvTable -- forward
local GENVNAME = R.setmetatable({}, { __mode = "k" }) -- getgenv()-style table -> label
local captureFunction -- forward
local FNAME = R.setmetatable({}, { __mode = "k" }) -- native-looking function -> source text
local CFUNCS = R.setmetatable({}, { __mode = "k" }) -- functions that must pass as C closures
local CNAME = R.setmetatable({}, { __mode = "k" }) -- their debug.info "n" names
local THREADP = R.setmetatable({}, { __mode = "k" }) -- spawned thread -> proxy used when printing it

-- getfenv(cfunction) returns the calling thread's globals in Roblox, but our
-- stand-ins for C functions are Lua closures whose environment is the harness.
-- So each one is handed out as a trampoline without globals whose environment
-- is set to the script's globals once they exist (same source as the harness,
-- so stack views still collapse it).
K.MKTRAMP = R.loadstring("local impl = ... return function(...) return impl(...) end", "=" .. HARNESS_SRC0)
local TRAMPS = {}
local TRAMP_ENV = nil
local function tramp(impl)
	local t = K.MKTRAMP(impl)
	if TRAMP_ENV then R.setfenv(t, TRAMP_ENV) else R.insert(TRAMPS, t) end
	return t
end

local function keySuffix(k)
	if isIdent(k) then
		return "." .. k
	end
	return "[" .. fmt(k) .. "]"
end

local ENV -- forward

function fmt(v, depth, seen)
	local t = R.type(v)
	if t == "nil" then return "nil" end
	if t == "boolean" then return R.tostring(v) end
	if t == "number" then return fmtNumber(v) end
	if t == "string" then return quote(v) end
	if t == "userdata" then
		if INFO[v] then return tok(v) end
		return "nil --[[userdata]]"
	end
	if t == "function" then
		if FNAME[v] then return FNAME[v] end
		if METHODP_REF and METHODP_REF[v] then return tok(METHODP_REF[v]) end
		return captureFunction(v)
	end
	if t == "table" then
		if v == ENV then return "getfenv()" end
		if GENVNAME[v] then return GENVNAME[v] end
		depth = depth or 0
		seen = seen or {}
		if seen[v] then return "{ --[[cycle]] }" end
		if depth > 6 then return "{ --[[...]] }" end
		seen[v] = true
		local parts = {}
		local n = 0
		for i = 1, 1e9 do
			local x = R.rawget(v, i)
			if x == nil then break end
			n = i
			R.insert(parts, fmt(x, depth + 1, seen))
		end
		local keys = {}
		for k in R.next, v do
			if not (R.type(k) == "number" and k >= 1 and k <= n and k % 1 == 0) then
				R.insert(keys, k)
			end
		end
		-- hash order is lost; use the order people write: title first, callbacks last
		local function rank(k)
			local x = R.rawget(v, k)
			if R.type(x) == "function" then return 4 end
			if k == "Title" or k == "Name" or k == "Text" then return 1 end
			if k == "Desc" or k == "Description" or k == "Content" then return 2 end
			return 3
		end
		R.sort(keys, function(a, b)
			local ta, tb = R.type(a), R.type(b)
			if ta ~= tb then return ta < tb end
			if ta == "string" then
				local ra, rb = rank(a), rank(b)
				if ra ~= rb then return ra < rb end
				return a < b
			end
			if ta == "number" then return a < b end
			return false
		end)
		for _, k in keys do
			local key = isIdent(k) and k or ("[" .. fmt(k, depth + 1, seen) .. "]")
			local x = R.rawget(v, k)
			-- UI library callbacks also get a run with `false` (see captureFunction)
			if k == "Callback" and R.type(x) == "function" then CFG._cbtry = true end
			R.insert(parts, key .. " = " .. fmt(x, depth + 1, seen))
			CFG._cbtry = nil
		end
		seen[v] = nil
		if #parts == 0 then return "{}" end
		local flat = "{ " .. R.concat(parts, ", ") .. " }"
		if #flat <= 100 and not R.find(flat, "\3", 1, true) then return flat end
		local ind = R.rep("\t", depth + 1)
		return "{\n" .. ind .. R.concat(parts, ",\n" .. ind) .. "\n" .. R.rep("\t", depth) .. "}"
	end
	if t == "vector" then
		return "Vector3.new(" .. fmtNumber(v.x) .. ", " .. fmtNumber(v.y) .. ", " .. fmtNumber(v.z) .. ")"
	end
	if t == "buffer" then return "buffer.create(" .. buffer.len(v) .. ")" end
	if t == "thread" and THREADP[v] then return tok(THREADP[v]) end
	return "nil --[[" .. t .. "]]"
end

local function fmtArgs(...)
	local n = R.select("#", ...)
	local parts = {}
	for i = 1, n do
		parts[i] = fmt((R.select(i, ...)))
	end
	return R.concat(parts, ", ")
end

-- proxy constructors ------------------------------------------------------
local function globalP(name, tname)
	return newP({ kind = "name", name = name, tname = tname or "Instance" })
end

local function exprP(text, tname, hint)
	return newP({ kind = "expr", text = text, tname = tname or "Instance", hint = hint })
end

---------------------------------------------------------------------------
-- Roblox API data (gen_roblox.py): enums with values and, per class, which
-- names are methods, events and properties
---------------------------------------------------------------------------
local API = { enums = {}, classes = {} }
do
	local src = __ROBLOX or { enums = "", classes = "" }
	for ename, items in string.gmatch(src.enums, "([%w_]+):([^;]*)") do
		local e = { name = ename, items = {}, byName = {}, byValue = {} }
		for iname, v in string.gmatch(items, "([%w_]+)=(%-?%d+)") do
			local item = { Name = iname, Value = R.tonumber(v) }
			R.insert(e.items, item)
			e.byName[iname] = item
			if e.byValue[item.Value] == nil then e.byValue[item.Value] = item end
		end
		API.enums[ename] = e
	end
	for cname, super, fns, evs, props in string.gmatch(src.classes, "([%w_]+)<([%w_]*)|([^|]*)|([^|]*)|([^;]*)") do
		local c = { super = super ~= "" and super or nil, m = {}, e = {}, p = {} }
		for x in string.gmatch(fns, "[^,]+") do c.m[x] = true end
		for x in string.gmatch(evs, "[^,]+") do c.e[x] = true end
		for x in string.gmatch(props, "[^,]+") do
			local name, vt = R.match(x, "^([^:]+):?(.*)$")
			c.p[name] = vt ~= "" and vt or true
		end
		API.classes[cname] = c
	end
end

local function memberKind(cls, k)
	local guard = 0
	while cls and guard < 32 do
		guard += 1
		local c = API.classes[cls]
		if not c then return nil end
		if c.m[k] then return "method" end
		if c.e[k] then return "event" end
		if c.p[k] then return "prop" end
		cls = c.super
	end
	return nil
end

-- value type of a property ("float", "Vector3", ...) or nil
local function propType(cls, k)
	local guard = 0
	while cls and guard < 32 do
		guard += 1
		local c = API.classes[cls]
		if not c then return nil end
		local v = c.p[k]
		if v then return v ~= true and v or nil end
		cls = c.super
	end
	return nil
end

-- Unknown values must still behave like their type: Luau refuses to compare
-- a userdata with a number before looking at metamethods, so numeric
-- properties and datatype components are plain numbers (plausible defaults).
K.NUMERIC_T = { float = true, double = true, int = true, int64 = true, int32 = true, int16 = true, number = true }
K.NUM_DEFAULT = { Health = 100, MaxHealth = 100, WalkSpeed = 16, JumpPower = 50, JumpHeight = 7.2,
	HipHeight = 2, Gravity = 196.2, FieldOfView = 70, MaxSlopeAngle = 89, TimePosition = 0, Volume = 0.5,
	TimeLength = 1, Speed = 1, Brightness = 1, Range = 16, Size = 1, DistanceFactor = 3.33,
	PreferredTransparency = 1 }
K.BOOL_DEFAULT = { TouchControlsEnabled = true }
K.READONLY = { ["GuiService.PreferredTransparency"] = true }
K.DT_MEMBERS = {
	Vector3 = { X = "n", Y = "n", Z = "n", Magnitude = "n", Unit = "Vector3" },
	Vector2 = { X = "n", Y = "n", Magnitude = "n", Unit = "Vector2" },
	CFrame = { X = "n", Y = "n", Z = "n", Position = "Vector3", p = "Vector3", LookVector = "Vector3",
		RightVector = "Vector3", UpVector = "Vector3", XVector = "Vector3", YVector = "Vector3", ZVector = "Vector3",
		Rotation = "CFrame" },
	UDim2 = { X = "UDim", Y = "UDim", Width = "UDim", Height = "UDim" },
	UDim = { Scale = "n", Offset = "n" },
	Color3 = { R = "n", G = "n", B = "n" },
	NumberRange = { Min = "n", Max = "n" },
	Rect = { Width = "n", Height = "n", Min = "Vector2", Max = "Vector2" },
}

-- class of well-known properties / child names
K.PROP_CLASS = {
	LocalPlayer = "Player", Character = "Model", CurrentCamera = "Camera", PlayerGui = "PlayerGui",
	Backpack = "Backpack", PrimaryPart = "Part", HumanoidRootPart = "Part", Head = "Part", Torso = "Part",
	UpperTorso = "MeshPart", LowerTorso = "MeshPart", PlayerScripts = "PlayerScripts", Terrain = "Terrain",
	leaderstats = "Folder", Animator = "Animator",
}

local function childClass(pi, key)
	if R.type(key) ~= "string" then return nil end
	if K.PROP_CLASS[key] then return K.PROP_CLASS[key] end
	if pi.className and memberKind(pi.className, key) == "prop" then return nil end
	if API.classes[key] and not API.enums[key] then return key end
	return nil
end

local function indexP(parent, key)
	local pi = INFO[parent]
	local c = pi.children[key]
	if c then return c end
	c = newP({ kind = "index", parent = parent, key = key,
		tname = pi.childT or "Instance",
		hint = R.type(key) == "string" and key or nil, ns = pi.ns,
		className = pi.tname == "Instance" and childClass(pi, key) or nil })
	pi.children[key] = c
	return c
end

-- Enum / EnumType / EnumItem objects with the real names and values
local enumRoot -- set once E.Enum exists
local function enumType(name)
	local c = INFO[enumRoot].children[name]
	if c then return c end
	c = indexP(enumRoot, name)
	INFO[c].tname = "Enum"
	INFO[c].enumName = name
	INFO[c].className = nil
	return c
end
local function enumItem(ename, iname)
	local et = enumType(ename)
	local c = INFO[et].children[iname]
	if c then return c end
	local item = API.enums[ename].byName[iname]
	c = indexP(et, iname)
	local info = INFO[c]
	info.tname = "EnumItem"
	info.enumName = ename
	info.className = nil
	info.props.Name = iname
	info.props.Value = item.Value
	info.props.EnumType = et
	return c
end

---------------------------------------------------------------------------
-- native twins (NATIVE only): proxy -> real engine value. Only pure objects
-- get one (datatypes, GUI instances, Path2D); services, remotes and the rest
-- of the game stay fake, so the script cannot reach the real place.
---------------------------------------------------------------------------
local REALV = R.setmetatable({}, { __mode = "k" })
-- raised by a datatypes.luau model for what it doesn't cover (stay symbolic)
CHAIN.DT_UNSUPPORTED = __ROBLOX and __ROBLOX.datatypes and __ROBLOX.datatypes.UNSUPPORTED
local NOREAL = R.setmetatable({}, { __tostring = function() return "<catlog: no native twin>" end })


-- A stateful implementation works on real values, not on proxies: the script
-- may have handed us a string proxy, an instance proxy or a table of them.
local function deepReal(v, depth)
	if isP(v) then
		local r = REALV[v]
		return r ~= nil and r or v          -- no twin: keep the proxy, it is the identity
	end
	if R.type(v) == "table" and (depth or 0) < 4 then
		local out = {}
		for k, x in R.pairs(v) do out[deepReal(k, (depth or 0) + 1)] = deepReal(x, (depth or 0) + 1) end
		return out
	end
	return v
end

local function unwrap(v, depth)
	if isP(v) then
		local r = REALV[v]
		if r == nil then R.error(NOREAL, 0) end
		return r
	elseif R.type(v) == "table" and depth < 3 then
		local t = {}
		for k, x in R.pairs(v) do t[unwrap(k, depth + 1)] = unwrap(x, depth + 1) end
		return t
	elseif R.type(v) == "function" or R.type(v) == "thread" then
		R.error(NOREAL, 0) -- never hand script functions to the engine
	end
	return v
end
-- packed args -> packed real args, or nil if something has no twin
local function unwrapArgs(args)
	local ok, out = R.pcall(function()
		local o = { n = args.n }
		for i = 1, args.n do o[i] = unwrap(args[i], 0) end
		return o
	end)
	if ok then return out end
	if out ~= NOREAL then R.error(out, 0) end
	return nil
end
-- is `v` (proxy or plain value) available as a real value?
local function realOf(v)
	if isP(v) then return REALV[v], REALV[v] ~= nil end
	if R.type(v) == "table" or R.type(v) == "function" then return nil, false end
	return v, true
end

K.PLAIN_T = { number = true, string = true, boolean = true, ["nil"] = true, vector = true }
local function nativeClass(inst)
	return inst:IsA("GuiBase") or inst:IsA("UIBase")
end
-- turn a real engine value into what the script should see; `text` is the
-- source expression that produced it. Returns (value, true) or (nil, false)
-- when the value cannot be represented (the caller falls back to a proxy).
local function wrapReal(r, text, hint, depth)
	if isP(r) then return r, true end
	local t = R.type(r)
	if K.PLAIN_T[t] then return r, true end
	local tt = R.typeof(r)
	if tt == "userdata" and not NATIVE then tt = __ROBLOX.datatypes.typeOf(r) or tt end
	if tt == "EnumItem" then
		local ename = R.tostring(r.EnumType)
		if API.enums[ename] and API.enums[ename].byName[r.Name] then return enumItem(ename, r.Name), true end
		return nil, false
	end
	if tt == "Instance" or tt == "RBXScriptSignal" or tt == "RBXScriptConnection" or t == "function" or t == "thread" then
		return nil, false
	end
	if t == "table" then
		if (depth or 0) > 2 then return nil, false end
		local out = {}
		for k, x in R.pairs(r) do
			local w, ok = wrapReal(x, text .. "[" .. fmt(k) .. "]", hint, (depth or 0) + 1)
			if not ok then return nil, false end
			out[k] = w
		end
		return out, true
	end
	local p = exprP(text, tt, hint)
	REALV[p] = r
	return p, true
end
-- give a freshly made datatype proxy its twin: lib[k](...) or lib[k]
-- (offline: a datatypes.luau model value, when that type has a model)

-- Derived real values: properties the engine computes from other members
-- (BasePart.CFrame -> Position/Size/Rotation, Region3 -> CFrame/Size). A part
-- whose CFrame is known must report a real Position, or every downstream value
-- (a Region3 built from it) loses its twin and the numeric checks fail.
local function dtNew1(ns, a)
	local lib = __ROBLOX and __ROBLOX.datatypes and __ROBLOX.datatypes[ns]
	if R.type(lib) ~= "table" then return nil end
	local ok, r = R.pcall(function() return lib.new(a) end)
	if ok and r ~= nil then return r end
	return nil
end
-- position of a part whose CFrame twin is known, else nil
-- part geometry known from the assignments the script made: [part] = CFrame.
-- Kept apart from REALV, which holds the instance's own native twin (if any).
local PARTCF = R.setmetatable({}, { __mode = "k" })
local WORLD_PARTS = R.setmetatable({}, { __mode = "v" })
local function isVec3(v)
	local tt = R.typeof(v)
	return tt == "Vector3" or tt == "vector"
end
local function partPos(p)
	local rc = PARTCF[p]
	if rc == nil then return nil end
	local ok, pos = R.pcall(function() return rc.Position end)
	if ok and isVec3(pos) then return pos end
	return nil
end
-- properties only a RobloxScript thread may read
local SECURE_PROPS = { Technology = true, IsSFFlagEnabled = true }
local SECURE_CLASSES = { Lighting = true, CoreGui = true, RobloxReplicatedStorage = true, RobloxPluginGuiService = true }

local function secureRead(p, k)
	local pi = INFO[p]
	local owner = pi
	if pi and pi.kind == "index" and pi.parent then owner = pi.parent end
	local cls = owner and INFO[owner] and INFO[owner].className
	if not (SECURE_PROPS[k] or (cls and SECURE_CLASSES[cls])) then return end
	-- (CHAIN.identity is what the executor's getthreadidentity reads, so this is
	-- the same number the script sees; E is not built yet at this point)
	local id = R.tonumber(CHAIN.identity) or 8
	if id >= 3 then return end
	R.error(R.fmt("%s is not a valid member of %s (RobloxScriptSecurity)", R.tostring(k), R.tostring(cls)), 0)
end

local function propTwin(p, k, className)
	if R.type(k) ~= "string" then return nil end
	-- p is the property request (Part.Position), not the part itself
	local owner = p
	local pi = INFO[p]
	if pi and pi.kind == "index" and pi.parent then owner = pi.parent end
	local pos = partPos(owner)
	if k == "Position" and pos == nil and INFO[owner] and INFO[owner].props then
		-- CFrame assigned but no twin (unconstant arg): use the recorded value
		-- the recorded CFrame is a proxy: its twin is the real one
		local rc = INFO[owner].props.CFrame
		local real = isP(rc) and REALV[rc] or rc
		local ok, q = R.pcall(function() return real.Position end)
		if ok and isVec3(q) then
			PARTCF[owner] = real
			pos = q
		end
	end
	if pos ~= nil then
		if k == "Position" then return pos end
		if k == "Size" then
			local sc = INFO[owner] and INFO[owner].props and INFO[owner].props.Size
			if isVec3(sc) then return sc end
			return nil
		end
	end
	if className == "TweenInfo" then
		local ctor = INFO[p] and INFO[p].ctor
		if ctor and ctor.args then
			local a = ctor.args
			if k == "EasingStyle" then return a[2] or enumItem("EasingStyle", "Quad") end
			if k == "EasingDirection" then return a[3] or enumItem("EasingDirection", "Out") end
			if k == "Time" then return a[1] or 1 end
			if k == "DelayTime" then return a[6] or 0 end
			if k == "RepeatCount" then return a[4] or 0 end
			if k == "Reverses" then return a[5] or false end
		end
	end
	if className == "Font" then
		local ctor = INFO[p] and INFO[p].ctor
		if ctor and ctor.args then
			if k == "Family" then return ctor.args[1] or "rbxasset://fonts/families/BuilderSans.json" end
			if k == "Weight" then return ctor.args[2] or enumItem("FontWeight", "Regular") end
			if k == "Style" then return ctor.args[3] or enumItem("FontStyle", "Normal") end
		end
	end
	if className == "DateTime" then
		local ctor = INFO[p] and INFO[p].ctor
		if ctor then
			local a = ctor.args or {}
			local year, month, day, hour, minute, second, millis
			if ctor.fn == "fromIsoDate" and R.type(a[1]) == "string" then
				local ys, ms, ds, hs, mins, ss = R.match(a[1], "^(%d%d%d%d)%-(%d%d)%-(%d%d)[Tt ](%d%d):(%d%d):(%d%d)")
				year, month, day, hour, minute, second = R.tonumber(ys), R.tonumber(ms), R.tonumber(ds), R.tonumber(hs), R.tonumber(mins), R.tonumber(ss)
				millis = R.tonumber(R.match(a[1], "%.(%d+)")) or 0
			elseif ctor.fn == "fromUniversalTime" or ctor.fn == "fromLocalTime" then
				year, month, day, hour, minute, second, millis = a[1], a[2] or 1, a[3] or 1, a[4] or 0, a[5] or 0, a[6] or 0, a[7] or 0
			elseif ctor.fn == "now" then
				local stamp = os.time()
				local parts = os.date("!*t", stamp)
				year, month, day, hour, minute, second, millis = parts.year, parts.month, parts.day, parts.hour, parts.min, parts.sec, 0
			end
			if k == "Year" then return year end
			if k == "Month" then return month end
			if k == "Day" then return day end
			if k == "Hour" then return hour end
			if k == "Minute" then return minute end
			if k == "Second" then return second end
			if k == "Millisecond" then return millis end
			if k == "UnixTimestamp" and year then return os.time({ year=year, month=month, day=day, hour=hour, min=minute, sec=second, isdst=false }) end
			if k == "UnixTimestampMillis" and year then return os.time({ year=year, month=month, day=day, hour=hour, min=minute, sec=second, isdst=false }) * 1000 + millis end
		end
	end
	if className == "Region3" then
		local info = INFO[p]
		local ctor = info and info.ctor
		if ctor and ctor.args then
			local a, b = ctor.args[1], ctor.args[2]
			if isVec3(a) and isVec3(b) then
				if k == "CFrame" then return dtNew1("CFrame", (a + b) * 0.5) end
				if k == "Size" then return b - a end
			end
		end
	end
	if className == "Region3int16" then
		local ctor = INFO[p] and INFO[p].ctor
		if ctor and ctor.args then
			if k == "Min" then return ctor.args[1] end
			if k == "Max" then return ctor.args[2] end
		end
	end
	if className == "PathWaypoint" then
		local ctor = INFO[p] and INFO[p].ctor
		if ctor and ctor.args then
			if k == "Position" then return ctor.args[1] end
			if k == "Action" then return ctor.args[2] end
			if k == "Label" then return ctor.args[3] or "" end
		end
	end
	return nil
end

local function attachReal(p, libName, k, call, ...)
	local lib
	if NATIVE then
		lib = REAL_G[libName]
	else
		lib = __ROBLOX and __ROBLOX.datatypes and __ROBLOX.datatypes[libName]
		if R.type(lib) ~= "table" then return end
	end
	if lib == nil then return end
	local u = unwrapArgs(table.pack(...))
	if not u then return end
	local ok, r = R.pcall(function()
		local f = lib[k]
		if call then return f(R.unpack(u, 1, u.n)) end
		return f
	end)
	if ok and r ~= nil and R.type(r) ~= "table" then REALV[p] = r end
end

---------------------------------------------------------------------------
-- Path2D replay cache: a Studio run records what the engine answered for
-- every Path2D method call; offline runs replay those answers (__P2D).
---------------------------------------------------------------------------
local P2D_LOG = {}
local P2D_MISS = false -- offline run needed a Path2D answer nobody recorded
local function p2dKey(name, args)
	local parts = { name }
	for i = 1, args.n do
		local a = args[i]
		parts[#parts + 1] = R.type(a) == "number" and R.fmt("%.17g", a) or R.tostring(R.typeof(a))
	end
	return R.concat(parts, "|")
end
local function p2dEncode(v)
	local t = R.typeof(v)
	if t == "number" then return R.fmt("n:%.17g", v) end
	if t == "UDim2" then return R.fmt("u:%.17g,%.17g,%.17g,%.17g", v.X.Scale, v.X.Offset, v.Y.Scale, v.Y.Offset) end
	if t == "Vector2" then return R.fmt("v:%.17g,%.17g", v.X, v.Y) end
	if t == "nil" then return "z:" end
	return nil
end
local function p2dDecode(str, text)
	local kind, rest = R.match(str, "^(%a):(.*)$")
	if kind == "n" then return R.tonumber(rest) end
	if kind == "z" then return nil end
	local nums = {}
	for x in string.gmatch(rest, "[^,]+") do nums[#nums + 1] = R.tonumber(x) end
	if kind == "u" then
		local p = exprP(text, "UDim2", "position")
		local xs = exprP(text .. ".X", "UDim", "X")
		INFO[xs].props.Scale, INFO[xs].props.Offset = nums[1], nums[2]
		local ys = exprP(text .. ".Y", "UDim", "Y")
		INFO[ys].props.Scale, INFO[ys].props.Offset = nums[3], nums[4]
		INFO[p].props.X, INFO[p].props.Y = xs, ys
		INFO[p].props.Width, INFO[p].props.Height = xs, ys
		return p
	end
	if kind == "v" then
		local p = exprP(text, "Vector2", "vector")
		INFO[p].props.X, INFO[p].props.Y = nums[1], nums[2]
		INFO[p].props.Magnitude = math.sqrt(nums[1] * nums[1] + nums[2] * nums[2])
		return p
	end
	return nil
end

-- a call whose result gets a local only if the result is used later
local function callP(text, hint, tname, force)
	local p = newP({ kind = "call", tname = tname or "Instance", hint = hint })
	local st = emit({ call = text, res = p })
	INFO[p].stmt = st
	if force then INFO[p].forceVar = true end
	return p
end
-- Clone: a real copy. The engine returns a new instance with the whole
-- subtree; the original keeps its children and its parent. Built through
-- callP so the copy appears in the trace as the Instance.new(...) it is (a
-- copy has no statement of its own, and every proxy in this runtime is
-- expected to have one).
local cloneInst, cloneInto
cloneInto = function(src)
	local si = INFO[src]
	local dst
	if si.className then
		dst = callP("Instance.new(" .. fmt(si.className) .. ")", si.className)
	else
		dst = newP({ kind = "name", tname = si.tname, hint = si.hint })
	end
	local di = INFO[dst]
	di.created = si.created
	di.className = si.className
	di.tname = si.tname
	di.kids = {}
	for k, v in R.pairs(si.props) do
		if k ~= "Parent" then di.props[k] = v end
	end
	if si.kids then
		for _, c in si.kids do R.insert(di.kids, cloneInto(c)) end
	end
	return dst
end
cloneInst = function(src)
	local si = INFO[src]
	if si == nil then return src end
	local dst = cloneInto(src)
	for _, c in INFO[dst].kids do INFO[c].props.Parent = dst end
	return dst
end
-- Secuencias numericas reales para estados que el script compara con numeros
-- (contadores, ids). Un proxy ahi da "attempt to compare userdata < number",
-- que es el error que tumba a las VMs que llevan su propio contador de
-- instrucciones. El valor crece igual que el del executor de verdad.
K.SEQ = 0
K.resolving = 0
K.fnest = 0
K.MAX_FN_NEST = CFG.max_fn_nest or 12
-- Does `chain` still run inside the frame that opened a loop body? `chain` is
-- "pid:inv,pid:inv,..." outermost first (see CHAIN.get). An iterator block is
-- opened with the chain of the call that reached `ipairs`; while the body runs,
-- every statement it records has that chain as its prefix. When the body leaves
-- by `break` or `return`, the frame ends and the next statement comes from an
-- outer frame: the prefix no longer matches, and that is what tells the block
-- it is over. (Without this, a `break` inside `for _, p in ipairs(x) do` never
-- closed the block: 4096 checks nested inside each other, 1250 levels deep.)
function inFrame(chain, open)
	if chain == nil or open == nil then return true end
	return chain == open or R.sub(chain, 1, #open + 1) == open .. ","
end
local function seqNext(step)
	K.SEQ += (R.type(step) == "number" and step > 0 and step or 1)
	return K.SEQ
end

---------------------------------------------------------------------------
-- callback capture
---------------------------------------------------------------------------
local FUNCS = {} -- function -> fid
local FREC = {} -- fid -> { params, block }
local nextFid = 0
local captureDepth = 0
local paramCounter = {}

local function paramName(base)
	paramCounter[base] = (paramCounter[base] or 0) + 1
	local n = paramCounter[base]
	return n == 1 and base or (base .. n)
end

local popTo -- forward

local lastThread = nil

-- Callbacks (task.spawn, event handlers, ...) run in a thread of their own, as
-- they do in Roblox; the obfuscator checks this by closing a thread it captured with
-- coroutine.running() inside a spawned function.
local function runInBlock(block, fn, ...)
	block.isRoot = true
	R.insert(STACK, block)
	-- depth in the rendered tree (ROOT is 1): the block it hangs from, plus one
	block.pblock = STACK[#STACK - 1]
	block.depth = (STACK[#STACK - 1].depth or 1) + 1
	local level = #STACK
	captureDepth += 1
	local th = R.type(fn) == "thread" and fn or coroutine.create(fn)
	lastThread = th
	local res = table.pack(coroutine.resume(th, ...))
	if res[1] and res[2] == ABORT and coroutine.status(th) == "suspended" then res = { false, ABORT, n = 2 } end
	captureDepth -= 1
	popTo(level - 1)
	if not res[1] then
		local err = res[2]
		if err == ABORT then
			R.insert(block.lines, { text = "-- [catlog] trace budget ran out here: " .. R.tostring(ABORT_REASON) })
			R.error(ABORT, 0)
		elseif err == TAMPER then
			R.insert(block.lines, { text = "-- [catlog] the obfuscator integrity-check thread (anti-tamper) suppressed here" })
		elseif err ~= LOOP then
			R.insert(block.lines, { text = "-- [catlog] error: " .. R.gsub(R.tostring(err), "\n", " ") })
		end
	end
	return res
end

-- Runs `fn` with fresh parameter proxies and returns a token standing for
-- `function(params) <recorded body> end`.
local DEFERRED = {}
-- event handlers: recorded after the main script, never while it runs (the obfuscator
-- connects tamper responses to signals that must not fire, e.g.
-- game.DescendantRemoving; running those early looks like tampering)
local HANDLERS = {}

function captureFunction(fn, names, args, defer)
	local fid = FUNCS[fn]
	if fid and not defer then return "\3" .. fid .. "\4" end
	nextFid += 1
	fid = nextFid
	FUNCS[fn] = fid
	local rec = { params = {}, block = { lines = {}, waits = {} } }
	FREC[fid] = rec
	if captureDepth >= K.MAX_DEPTH then
		R.insert(rec.block.lines, { text = "-- [catlog] nesting too deep" })
		return "\3" .. fid .. "\4"
	end
	local callArgs = {}
	if args then
		callArgs = args
		rec.params = { "..." }
	else
		names = names or { "...", "..." }
		local vararg = names[1] == "..."
		for i, nm in names do
			local pn = vararg and paramName("arg") or paramName(nm)
			rec.params[i] = pn
			callArgs[i] = newP({ kind = "name", gen = true, name = pn, tname = "Instance" })
		end
	end
	if defer == "handler" then
		R.insert(HANDLERS, { rec = rec, fn = fn, args = callArgs, n = args and args.n or #callArgs })
		return "\3" .. fid .. "\4"
	end
	if defer then
		-- task.delay / task.defer: the thread exists now but only runs after the
		-- main script, and only if nothing cancelled it in the meantime
		local th = coroutine.create(fn)
		lastThread = th
		R.insert(DEFERRED, { rec = rec, thread = th, args = callArgs, n = args and args.n or #callArgs, due = defer })
		return "\3" .. fid .. "\4"
	end
	local tryAlt = CFG._cbtry and not args
	CFG._cbtry = nil
	local res = runInBlock(rec.block, fn, R.unpack(callArgs, 1, args and args.n or #callArgs))
	-- a UI callback (Toggle etc.) ran with a truthy stand-in; run it again with
	-- `false` so the "off" path is recorded too. Kept only if that run finishes
	-- cleanly (sliders, dropdowns ... fail on a boolean and are left as they were).
	if tryAlt and res[1] and #callArgs >= 1 then
		local alt = { lines = {}, waits = {} }
		local r2 = runInBlock(alt, fn, false, R.unpack(callArgs, 2, #callArgs))
		local clean = r2[1]
		for _, s in alt.lines do
			if s.text and R.find(s.text, "-- [catlog]", 1, true) then clean = false end
		end
		if clean then
			rec.alt = alt
			local pn = "state" -- each callback is its own scope
			INFO[callArgs[1]].name = pn
			rec.params[1] = pn
		end
	end
	return "\3" .. fid .. "\4"
end

local function runHandlers()
	local i = 1
	while i <= #HANDLERS do
		local h = HANDLERS[i]
		i += 1
		popTo(1)
		local ok, err = R.pcall(runInBlock, h.rec.block, h.fn, R.unpack(h.args, 1, h.n))
		if not ok and err == ABORT then return end
	end
end

local function runDeferred()
	while #DEFERRED > 0 do
		table.sort(DEFERRED, function(a, b) return a.due < b.due end)
		local d = R.remove(DEFERRED, 1)
		if coroutine.status(d.thread) == "suspended" then
			local ok, err = R.pcall(runInBlock, d.rec.block, d.thread, R.unpack(d.args, 1, d.n))
			if not ok and err == ABORT then return end
		else
			R.insert(d.rec.block.lines, { text = "-- [catlog] cancelled before it ran" })
		end
	end
end

---------------------------------------------------------------------------
-- open-ended blocks (for ... in pairs(proxy) do)
---------------------------------------------------------------------------
function popTo(level)
	while #STACK > level do
		local b = STACK[#STACK]
		STACK[#STACK] = nil
		if b.onClose then b.onClose() end
	end
end

-- Where does the `for` that starts on line L end? A trace cannot see `break`,
-- so the only reliable way to know a loop body is over is the line the
-- statement comes from: while the body runs, statements come from lines inside
-- L..end, and the first statement from a line after `end` proves the loop is
-- done (`break`, `return`, or just falling out of it). The bounds come from the
-- script's own source, scanned once: for every `for` line, the line of its
-- matching `end`.
FOR_END = nil
function scanBlocks(text)
	local stack, out = {}, {}
	local i, line, n = 1, 1, #text
	local pending, pendLine = nil, nil
	while i <= n do
		local c = R.byte(text, i)
		if c == 45 and R.byte(text, i + 1) == 45 then          -- -- comment
			local j = R.find(text, "\n", i, true)
			i = j or (n + 1)
		elseif c == 34 or c == 39 then                          -- " or ' string
			local q = c
			i += 1
			while i <= n do
				local d = R.byte(text, i)
				if d == 92 then i += 2
				elseif d == q then i += 1 break
				else
					if d == 10 then line += 1 end
					i += 1
				end
			end
		elseif (c >= 97 and c <= 122) or (c >= 65 and c <= 90) or c == 95 then
			local j = i
			while j <= n do
				local d = R.byte(text, j)
				if (d >= 97 and d <= 122) or (d >= 65 and d <= 90) or (d >= 48 and d <= 57) or d == 95 then
					j += 1
				else
					break
				end
			end
			local w = R.sub(text, i, j - 1)
			-- `for ... do` and `if ... then` are one block each: the header
			-- keyword only remembers where the block started, the `do`/`then`
			-- is what opens it (`pending`), and `end` closes it once.
			if w == "for" or w == "while" then
				pending, pendLine = "loop", line
			elseif w == "if" then
				pending, pendLine = "if", line
			elseif w == "do" or w == "then" then
				R.insert(stack, { pending == "loop" and "for" or "block", pendLine or line })
				pending, pendLine = nil, nil
			elseif w == "function" or w == "repeat" then
				R.insert(stack, { w, line })
			elseif w == "end" or w == "until" then
				local b = R.remove(stack)
				if b and b[1] == "for" then out[b[2]] = line end
			end
			i = j
		else
			if c == 10 then line += 1 end
			i += 1
		end
	end
	return out
end

function scriptLine()
	local lvl = 2
	while lvl < 24 do
		local s, l = debug.info(lvl, "sl")
		if s == nil then return nil end
		if s == "Script" then return l end
		lvl += 1
	end
	return nil
end

function forEndOf(ln)
	if FOR_END == nil then
		local ok, res = R.pcall(scanBlocks, __SOURCE)
		FOR_END = (ok and res) or {}
	end
	return FOR_END[ln]
end

function countIter()
	local n = 0
	for i = 2, #STACK do
		if STACK[i].iter and not STACK[i].closed then n += 1 end
	end
	return n
end

-- Close the loop bodies the script has finished with. The line the statement
-- comes from is compared with the last line of the loop body: a statement from
-- past it means the body is over (it fell out, or left by `break`/`return`).
function closeFinishedLoops()
	local ln = scriptLine()
	if not ln then return end
	while #STACK > 1 do
		local b = STACK[#STACK]
		if not b.iter or not b.lastLine or ln <= b.lastLine then return end
		b.closed = true
		popTo(#STACK - 1)
	end
end

function closeLeftBlocks(chain)
	while #STACK > 1 do
		local b = STACK[#STACK]
		if not b.iter then return end
		-- Past the depth bound the trace stops nesting: a `break` cannot be
		-- seen, so a script can leave the same loop open thousands of times
		-- and everything after it reads as if it happened inside. It did not:
		-- the next loop is its sibling.
		if not inFrame(chain, b.open) or (b.depth or 1) >= K.MAX_DEPTH_TREE then
			b.closed = true
			popTo(#STACK - 1)
		else
			return
		end
	end
end

local function iterProxy(p, how)
	local state = 0
	local kp, vp
	return function()
		state += 1
		if state == 1 then
			local b = { lines = {}, waits = {}, iter = true }
			b.open = CHAIN.pf and CHAIN.get() or nil
			local ln = scriptLine()
			b.line = ln
			b.lastLine = ln and forEndOf(ln) or nil
			kp = newP({ kind = "name", gen = true, name = paramName(how == "ipairs" and "i" or "k"), tname = "number" })
			vp = newP({ kind = "name", gen = true, name = paramName("v"), tname = "Instance" })
			local header = "for " .. tok(kp) .. ", " .. tok(vp) .. " in " ..
				(how and (how .. "(" .. tok(p) .. ")") or tok(p)) .. " do"
			emit({ header = header, block = b })
			-- the block may already be off the stack (the body left by
			-- `break`/`return` and the next statement closed it), in which
			-- case pushing it again would open a second one
			if b.closed then return nil end
			-- Past the nesting bound the loop is not opened as a block: its
			-- statements are recorded in the enclosing one. The tree has to
			-- stay within what a Luau compiler parses (see K.MAX_DEPTH_TREE),
			-- and a loop that is 40 levels in is not read as a loop anyway.
			if (STACK[#STACK].depth or 1) >= K.MAX_DEPTH_TREE then
				emit({ text = "-- [catlog] loop body recorded flat here (nesting bound)" })
				b.closed = true
				return kp, vp
			end
			if countIter() >= K.MAX_ITER then
				-- too many loops left open by a `break` (see K.MAX_ITER): the
				-- deepest one is as deep as this nesting goes, and the new loop
				-- is its sibling
				for i = #STACK, 2, -1 do
					if STACK[i].iter then
						STACK[i].closed = true
						popTo(i - 1)   -- and the loop itself goes too
						break
					end
				end
			end
			R.insert(STACK, b)
			b.pblock = STACK[#STACK - 1]
			b.depth = (STACK[#STACK - 1].depth or 1) + 1
			b.level = #STACK
			return kp, vp
		end
		-- second call: the loop body ran once, close the block
		if not b.closed then popTo(#STACK - 1) end
		return nil
	end
end

---------------------------------------------------------------------------
-- loop detection for wait()
---------------------------------------------------------------------------
local function normalize(block, from, to, baseId, baseFid)
	local parts = {}
	for i = from, to do
		local s = block.lines[i]
		local text = s.text or s.call or s.header or ""
		text = R.gsub(text, "\1(%d+)\2", function(id)
			id = R.tonumber(id)
			return id >= baseId and ("\1r" .. (id - baseId) .. "\2") or nil
		end)
		text = R.gsub(text, "\3(%d+)\4", function(id)
			id = R.tonumber(id)
			return id >= baseFid and ("\3r" .. (id - baseFid) .. "\4") or nil
		end)
		parts[#parts + 1] = text
	end
	return R.concat(parts, "\n")
end

-- PROGRESS: progreso dirigido por el entorno (un wait cuenta). Declarado aqui
-- porque el watchdog de bucles esta mas abajo.
PROGRESS = (PROGRESS or 0)
local function onWait()
	-- un wait es progreso del script: rearma el watchdog de bucles (si no, un
	-- bucle que solo espera senales se detecta como bucle infinito)
	WATCHDOG_START = R.clock()
	PROGRESS += 1
	local b = curBlock()
	local w = b.waits
	R.insert(w, { line = #b.lines, id = nextId, fid = nextFid })
	local n = #w
	if n >= 3 then
		local a, m, c = w[n - 2], w[n - 1], w[n]
		if c.line - m.line == m.line - a.line and (m.line - a.line) > 24 then
			local s1 = normalize(b, a.line + 1, m.line, a.id, a.fid)
			local s2 = normalize(b, m.line + 1, c.line, m.id, m.fid)
			if s1 == s2 then
				for _ = m.line + 1, c.line do
					R.remove(b.lines)
				end
				R.insert(b.lines, { text = "-- [catlog] the statements above repeat forever (loop)" })
				b.stopped = 0
				R.error(LOOP, 0)
			end
		end
	end
	-- the same, on the thread's flat statement tape: catches loops whose
	-- repetitions end up nested in blocks that were never closed
	local root, rootLevel = nil, 1
	for i = #STACK, 1, -1 do
		if STACK[i].isRoot or i == 1 then root, rootLevel = STACK[i], i; break end
	end
	root.tape = root.tape or {}
	root.marks = root.marks or {}
	local marks = root.marks
	R.insert(marks, { pos = #root.tape, id = nextId, fid = nextFid, depth = #STACK, block = b })
	local nm = #marks
	if nm >= 3 then
		local m1, m2, m3 = marks[nm - 2], marks[nm - 1], marks[nm]
		local k = m2.pos - m1.pos
		if CFG.debug_loops then R.print("[loop marks]", m1.pos, m2.pos, m3.pos, m1.depth, m2.depth, m3.depth) end
		-- el patron [espera, bucle, espera] NO es un bucle infinito: es un sondeo
		-- (los checks de FPS/anti-tamper hacen exactamente eso). Solo se funde
		-- cuando la repeticion es identica y ademas es grande (trabajo repetido).
		if k > 0 and m3.pos - m2.pos == k and m3.depth > m2.depth and (m2.pos - m1.pos) > 24 then
			local function seg(from, to, baseId, baseFid)
				-- proxies: named/indexed ones by their path (stable across
				-- repetitions even when first created in the first one), call
				-- results by order of appearance
				local order, n = {}, 0
				local function path(q, d)
					local qi = q and INFO[q]
					if not qi or d > 12 then return "?" end
					if qi.kind == "name" and not qi.gen then return qi.name or "?" end
					if qi.kind == "index" and qi.parent then return path(qi.parent, d + 1) .. "." .. R.tostring(qi.key) end
					if not order[q] then n += 1; order[q] = n end
					return "#" .. order[q]
				end
				local parts = {}
				for i = from, to do
					local st = root.tape[i].stmt
					local text = st.text or st.call or st.header or ""
					if st.res and isP(st.res) then text = text .. " ->" .. path(st.res, 0) end
					text = R.gsub(text, "\1(%d+)\2", function(id)
						return "\1" .. path(BYID[R.tonumber(id)], 0) .. "\2"
					end)
					text = R.gsub(text, "\3(%d+)\4", function(id)
						id = R.tonumber(id)
						return id >= baseFid and ("\3r" .. (id - baseFid) .. "\4") or nil
					end)
					parts[#parts + 1] = text
				end
				return R.concat(parts, "\n")
			end
			local sA, sB = seg(m1.pos + 1, m2.pos, m1.id, m1.fid), seg(m2.pos + 1, m3.pos, m2.id, m2.fid)
			if CFG.debug_loops and sA ~= sB then R.print("[loop A]\n" .. sA .. "\n[loop B]\n" .. sB) end
			if sA == sB then
				-- drop the second repetition (newest first: each is the last line of its block)
				for i = m3.pos, m2.pos + 1, -1 do
					local e = root.tape[i]
					if e.block.lines[#e.block.lines] == e.stmt then R.remove(e.block.lines) end
					root.tape[i] = nil
				end
				-- close whatever the first repetition left open
				popTo(m1.depth)
				local home = curBlock()
				-- the wait that ended the first repetition belongs after those blocks
				local w = root.tape[m2.pos]
				if w and w.block ~= home and w.block.lines[#w.block.lines] == w.stmt then
					R.remove(w.block.lines)
					R.insert(home.lines, w.stmt)
				end
				R.insert(home.lines, { text = "-- [catlog] the statements above repeat forever (loop)" })
				home.stopped = 0
				R.error(LOOP, 0)
			end
		end
	end
	if n > K.MAX_WAITS then
		R.insert(b.lines, { text = "-- [catlog] stopped after " .. K.MAX_WAITS .. " waits" })
		b.stopped = 0
		R.error(LOOP, 0)
	end
end

---------------------------------------------------------------------------
-- known API behaviour
---------------------------------------------------------------------------
K.DATATYPES = {
	Vector3 = 1, Vector2 = 1, Vector3int16 = 1, Vector2int16 = 1, CFrame = 1, Color3 = 1,
	UDim = 1, UDim2 = 1, BrickColor = 1, TweenInfo = 1, NumberRange = 1, NumberSequence = 1,
	NumberSequenceKeypoint = 1, ColorSequence = 1, ColorSequenceKeypoint = 1, Ray = 1,
	Rect = 1, Region3 = 1, Region3int16 = 1, PhysicalProperties = 1, Font = 1,
	DateTime = 1, Axes = 1, Faces = 1, PathWaypoint = 1, SharedTable = 1, OverlapParams = 1,
	RaycastParams = 1, CatalogSearchParams = 1, DockWidgetPluginGuiInfo = 1, Path2DControlPoint = 1,
	Content = 1, SecurityCapabilities = 1, FloatCurveKey = 1, RotationCurveKey = 1, ValueCurveKey = 1,
	CFrameCurveKey = 1, UniqueId = 1,
}

K.SIGNAL_PARAMS = {
	PlayerAdded = { "player" }, PlayerRemoving = { "player" },
	CharacterAdded = { "character" }, CharacterRemoving = { "character" }, CharacterAppearanceLoaded = { "character" },
	Touched = { "hit" }, TouchEnded = { "hit" },
	InputBegan = { "input", "gameProcessed" }, InputEnded = { "input", "gameProcessed" },
	InputChanged = { "input", "gameProcessed" },
	Heartbeat = { "deltaTime" }, RenderStepped = { "deltaTime" }, PreSimulation = { "deltaTime" },
	PostSimulation = { "deltaTime" }, PreRender = { "deltaTime" }, Stepped = { "time", "deltaTime" },
	ChildAdded = { "child" }, ChildRemoved = { "child" },
	DescendantAdded = { "descendant" }, DescendantRemoving = { "descendant" },
	Changed = { "value" }, HealthChanged = { "health" }, Chatted = { "message" },
	FocusLost = { "enterPressed", "inputObject" }, Triggered = { "player" },
	PromptTriggered = { "prompt", "player" }, PromptButtonHoldBegan = { "prompt", "player" },
	Idled = { "idleTime" }, MouseButton1Click = {}, MouseButton1Down = { "x", "y" },
	Activated = { "inputObject", "clickCount" }, Died = {}, Event = { "..." },
	OnClientEvent = { "..." }, OnClientInvoke = { "..." }, OnInvoke = { "..." },
	AncestryChanged = { "child", "parent" }, AttributeChanged = { "attribute" },
	StateChanged = { "old", "new" }, MoveToFinished = { "reached" }, Completed = { "playbackState" },
}

-- JSON real para HttpService:JSONDecode/JSONEncode (los scripts parsean la
-- respuesta de `request` con esto y esperan tablas, no proxies)
local JSON = {}
JSON.decode = function(src)
	local pos, s = 1, R.tostring(src)
	local function skip()
		while true do
			local c = R.sub(s, pos, pos)
			if c == " " or c == "\t" or c == "\n" or c == "\r" then pos += 1 else break end
		end
	end
	local val
	local function str()
		pos += 1
		local out = {}
		while true do
			local c = R.sub(s, pos, pos)
			if c == "" then R.error("unterminated string", 0) end
			if c == '"' then pos += 1; break end
			if c == "\\" then
				local e = R.sub(s, pos + 1, pos + 1)
				local map = { n = "\n", t = "\t", r = "\r", b = "\b", f = "\f", ['"'] = '"', ["\\"] = "\\", ["/"] = "/" }
				if e == "u" then
					local hex = R.sub(s, pos + 2, pos + 5)
					out[#out + 1] = utf8 and utf8.char(R.tonumber(hex, 16)) or "?"
					pos += 6
				else
					out[#out + 1] = map[e] or e
					pos += 2
				end
			else
				out[#out + 1] = c
				pos += 1
			end
		end
		return R.concat(out)
	end
	function val()
		skip()
		local c = R.sub(s, pos, pos)
		if c == "{" then
			pos += 1
			local o = {}
			skip()
			if R.sub(s, pos, pos) == "}" then pos += 1; return o end
			while true do
				skip()
				local k = str()
				skip()
				if R.sub(s, pos, pos) ~= ":" then R.error("expected :", 0) end
				pos += 1
				o[k] = val()
				skip()
				local d = R.sub(s, pos, pos)
				pos += 1
				if d == "}" then break end
				if d ~= "," then R.error("expected , or }", 0) end
			end
			return o
		elseif c == "[" then
			pos += 1
			local a = {}
			skip()
			if R.sub(s, pos, pos) == "]" then pos += 1; return a end
			while true do
				a[#a + 1] = val()
				skip()
				local d = R.sub(s, pos, pos)
				pos += 1
				if d == "]" then break end
				if d ~= "," then R.error("expected , or ]", 0) end
			end
			return a
		elseif c == '"' then
			return str()
		elseif R.sub(s, pos, pos + 3) == "true" then pos += 4; return true
		elseif R.sub(s, pos, pos + 4) == "false" then pos += 5; return false
		elseif R.sub(s, pos, pos + 3) == "null" then pos += 4; return nil
		else
			local num = R.match(s, "^-?%d+%.?%d*[eE]?[-+]?%d*", pos)
			if not num or num == "" then R.error("unexpected character", 0) end
			pos += #num
			return R.tonumber(num)
		end
	end
	return val()
end
JSON.encode = function(v)
	-- recursive, and it has to be: the body called `jsonEncode` for the children,
	-- a name that does not exist, so encoding any table raised "attempt to call
	-- a nil value" (a script that JSON-encodes its payload died there).
	local encode
	encode = function(v)
	local ty = R.type(v)
	if ty == "nil" then return "null" end
	if ty == "boolean" or ty == "number" then return R.tostring(v) end
	if ty == "string" then
		return '"' .. R.gsub(v, '[%c"\\]', function(c)
			local map = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\t"] = "\\t", ["\r"] = "\\r" }
			return map[c] or R.format("\\u%04x", R.byte(c))
		end) .. '"'
	end
	if ty == "table" then
		if #v > 0 then
			local parts = {}
			for i = 1, #v do parts[i] = encode(v[i]) end
			return "[" .. R.concat(parts, ",") .. "]"
		end
		local parts = {}
		for k, x in R.pairs(v) do parts[#parts + 1] = encode(R.tostring(k)) .. ":" .. encode(x) end
		return "{" .. R.concat(parts, ",") .. "}"
	end
	return "null"
	end
	return encode(v)
end

-- Instance attributes: SetAttribute/GetAttribute/GetAttributes/... are a real
-- key-value store. Scripts and the obfuscator's own checks write an attribute and read
-- it back, so a placeholder answer is a detection.
local ATTRS = {}
local DEBIDS = { n = 0 }
local function attrStore(p)
	local k = R.tostring(p)
	ATTRS[k] = ATTRS[k] or {}
	return ATTRS[k]
end

local CLASS_HINT = {
	GetChildren = "children", GetDescendants = "descendants", GetPlayers = "players",
	GetTouchingParts = "parts", GetPartsInPart = "parts", GetPartBoundsInBox = "parts",
	GetPartBoundsInRadius = "parts", GetTagged = "tagged", GetAttributes = "attributes",
	GetPlayingAnimationTracks = "tracks", GetConnectedParts = "parts", GetJoints = "joints",
	GetChildrenOfClass = "children",
}
-- names for results of other well-known methods (rendering only)
for k, v in {
	JSONEncode = "json", JSONDecode = "data", HttpGet = "response", HttpGetAsync = "response",
	GetAsync = "response", PostAsync = "response", RequestAsync = "response",
	Inverse = "inverse", ToWorldSpace = "cframe", ToObjectSpace = "cframe",
	Raycast = "raycastResult", GetMouse = "mouse", LoadAnimation = "track",
	InvokeServer = "response", Clone = "clone",
	GetPropertyChangedSignal = "changedSignal", GetAttribute = "attribute",
	GenerateGUID = "guid", UrlEncode = "encoded", Notify = "notification",
} do
	CLASS_HINT[k] = v
end
-- UI library objects: Window:Tab() -> Tab, Tab:Toggle() -> Toggle
for _, n in { "Window", "Tab", "Section", "Toggle", "Button", "Slider", "Dropdown", "Input",
	"Keybind", "Colorpicker", "Paragraph", "Dialog", "Label", "Textbox", "Divider", "Popup",
	"Code", "Group", "Page", "Category", "Checkbox", "ColorPicker", "TextBox" } do
	CLASS_HINT[n] = n
end

local serviceCache = {}
local GAMEP -- the game proxy (set once it exists)
local WORKSPACEP -- the workspace proxy
local urls = {}
local remotes = {}

local function methodName(info)
	if info.kind == "index" and R.type(info.key) == "string" then return info.key end
	return nil
end

local function remember(list, v)
	if not list[v] then
		list[v] = true
		R.insert(list, v)
	end
end

-- invoked for every call of a proxy
-- A small model of the instance tree for objects the script creates itself,
-- so FindFirstChild/GetChildren/Destroy behave like Roblox for them.
local function instName(p)
	local v = INFO[p].props.Name
	if R.type(v) == "string" then return v end
	return INFO[p].className or "Instance"
end
local function kidsOf(p)
	local info = INFO[p]
	info.kids = info.kids or {}
	return info.kids
end
-- cache.invalidate: la referencia vieja deja de ser valida, asi que la proxima
-- vez que se pide la instancia se entrega un proxy NUEVO (con el mismo estado).
-- Se hace aqui, en el punto por el que pasan FindFirstChild/GetChildren/
-- GetDescendants, para no tocar el camino caliente del index.
local function kidsFresh(p)
	local list = kidsOf(p)
	local out, changed = list, false
	for i, c in R.ipairs(list) do
		local ci = INFO[c]
		if ci ~= nil and ci.invalidated then
			if not changed then
				out, changed = {}, true
				for j = 1, #list do out[j] = list[j] end
			end
			local fresh = newP(ci)
			fresh.invalidated = nil
			INFO[fresh].invalidated = nil
			list[i] = fresh
			out[i] = fresh
		end
	end
	return out
end
local function setParent(child, parent)
	local ci = INFO[child]
	local old = ci.props.Parent
	if isP(old) then
		local list = kidsOf(old)
		for i = #list, 1, -1 do
			if list[i] == child then R.remove(list, i) end
		end
	end
	if isP(parent) then R.insert(kidsOf(parent), child) end
	ci.props.Parent = parent
	local rc = REALV[child]
	if rc ~= nil and R.typeof(rc) == "Instance" then
		local rp = isP(parent) and REALV[parent] or nil
		R.pcall(function() rc.Parent = (R.typeof(rp) == "Instance") and rp or nil end)
	end
end
local function findKid(p, name, recursive)
	for _, c in kidsFresh(p) do
		if instName(c) == name then return c end
	end
	if recursive then
		for _, c in kidsOf(p) do
			local r = findKid(c, name, true)
			if r then return r end
		end
	end
	return nil
end
local function descendants(p, out, kidFn)
	for _, c in (kidFn or kidsOf)(p) do
		R.insert(out, c)
		descendants(c, out, kidFn)
	end
	return out
end
local function destroyInst(p)
	local info = INFO[p]
	if info.destroyed then return end
	for _, c in table.clone(kidsOf(p)) do destroyInst(c) end
	if isP(info.props.Parent) then setParent(p, nil) end
	info.props.Parent = nil
	info.destroyed = true
	local r = REALV[p]
	if r ~= nil and R.typeof(r) == "Instance" then R.pcall(r.Destroy, r) end
end
K.RUNSERVICE_BOOL = { IsStudio = false, IsServer = false, IsClient = true, IsRunning = true,
	IsRunMode = false, IsEdit = false }

K.NO_NATIVE_METHOD = { Clone = 1, Destroy = 1, Remove = 1, GetChildren = 1, GetDescendants = 1,
	FindFirstChild = 1, WaitForChild = 1, FindFirstChildOfClass = 1, FindFirstChildWhichIsA = 1,
	FindFirstAncestor = 1, FindFirstAncestorOfClass = 1, FindFirstAncestorWhichIsA = 1, FindFirstDescendant = 1,
	ClearAllChildren = 1, IsA = 1, Connect = 1, Once = 1, Wait = 1, GetPropertyChangedSignal = 1,
	GetAttributeChangedSignal = 1, IsDescendantOf = 1, IsAncestorOf = 1, GetFullName = 1 }
---------------------------------------------------------------------------
-- Offline Path2D model (bit-exact float32 reproduction of the engine; see
-- research/path2d/README.md). Used when no recorded answer exists.
--   points: pixel = f32(f32(scale*W) + offset) in the parent Frame's size;
--   segment i: P0, [P0+right_i], [P3+left_{i+1}], P3 (handles that are 0 px
--   are left out: cubic / quadratic / linear); power basis, Horner in f32.
--   GetLength: per segment, adaptive bisection in t: chord a, half chords
--   b = |p0-pm| + |pm-p1|; b - a < 1e-5 -> b, else recurse; summed as a
--   tree; segment lengths summed in order.
--   ArcLength variants: s = f32(t*L), segment by cumulative lengths (first
--   with s <= end), local u = s'/len for lines. Curves: CHAIN.p2d.arcU.
---------------------------------------------------------------------------
do
	local FB = buffer.create(4)
	local function f32(x)
		buffer.writef32(FB, 0, x)
		return buffer.readf32(FB, 0)
	end
	local M = {}
	CHAIN.p2d = M
	M.f32 = f32

	local function num(x)
		if R.type(x) == "number" then return x end
		return 0
	end
	-- UDim2 proxy -> {sx, ox, sy, oy}
	function M.udim2(p)
		if not isP(p) then return nil end
		local inf = INFO[p]
		local c = inf.ctor
		if c and c.ns == "UDim2" then
			local a = c.args
			if c.fn == "new" then
				if isP(a[1]) or isP(a[2]) then
					local x, y = INFO[a[1]] and INFO[a[1]].ctor, INFO[a[2]] and INFO[a[2]].ctor
					return { x and num(x.args[1]) or 0, x and num(x.args[2]) or 0, y and num(y.args[1]) or 0,
						y and num(y.args[2]) or 0 }
				end
				return { num(a[1]), num(a[2]), num(a[3]), num(a[4]) }
			elseif c.fn == "fromScale" then
				return { num(a[1]), 0, num(a[2]), 0 }
			elseif c.fn == "fromOffset" then
				return { 0, num(a[1]), 0, num(a[2]) }
			end
			return nil
		end
		local X, Y = inf.props and inf.props.X, inf.props and inf.props.Y
		if isP(X) and isP(Y) then
			local xp, yp = INFO[X].props, INFO[Y].props
			return { num(xp.Scale), num(xp.Offset), num(yp.Scale), num(yp.Offset) }
		end
		return nil
	end
	-- the Frame a Path2D sits in: absolute size from offset-only sizes
	function M.frameSize(path)
		local parent = INFO[path].props and INFO[path].props.Parent
		if not isP(parent) then return nil end
		local sz = INFO[parent].props and INFO[parent].props.Size
		local u = sz and M.udim2(sz)
		if not u then return nil end
		if u[1] ~= 0 or u[3] ~= 0 then return nil end -- would need the viewport size
		return u[2], u[4]
	end
	local function resolve(u, W, H)
		return f32(f32(u[1] * W) + u[2]), f32(f32(u[3] * H) + u[4])
	end
	-- control point proxies -> list of segments {x0,y0, x1,y1, ...} (pixels)
	function M.segments(cps, W, H)
		local pts = {}
		for i, cp in R.ipairs(cps) do
			local c = isP(cp) and INFO[cp].ctor
			if not c or c.ns ~= "Path2DControlPoint" then return nil end
			local zero = { 0, 0, 0, 0 }
			local pos = c.args.n >= 1 and M.udim2(c.args[1]) or zero
			local left = c.args.n >= 2 and M.udim2(c.args[2]) or zero
			local right = c.args.n >= 3 and M.udim2(c.args[3]) or zero
			if not pos or not left or not right then return nil end
			local px, py = resolve(pos, W, H)
			local lx, ly = resolve(left, W, H)
			local rx, ry = resolve(right, W, H)
			pts[i] = { px, py, lx, ly, rx, ry }
		end
		local segs = {}
		for i = 1, #pts - 1 do
			local a, b = pts[i], pts[i + 1]
			local s = { a[1], a[2] }
			if a[5] ~= 0 or a[6] ~= 0 then
				R.insert(s, f32(a[1] + a[5])); R.insert(s, f32(a[2] + a[6]))
			end
			if b[3] ~= 0 or b[4] ~= 0 then
				R.insert(s, f32(b[1] + b[3])); R.insert(s, f32(b[2] + b[4]))
			end
			R.insert(s, b[1]); R.insert(s, b[2])
			segs[i] = M.coeffs(s)
		end
		return segs
	end
	-- power basis coefficients (f32, same association as the engine)
	function M.coeffs(s)
		local n = #s // 2
		local x0, y0 = s[1], s[2]
		local c = { n = n, x0 = x0, y0 = y0 }
		if n == 2 then
			c.c1x, c.c1y = f32(s[3] - x0), f32(s[4] - y0)
		elseif n == 3 then
			local x1, y1, x2, y2 = s[3], s[4], s[5], s[6]
			c.c1x, c.c1y = f32(f32(x1 - x0) * 2), f32(f32(y1 - y0) * 2)
			c.c2x, c.c2y = f32(f32(x0 - f32(x1 * 2)) + x2), f32(f32(y0 - f32(y1 * 2)) + y2)
		else
			local x1, y1, x2, y2, x3, y3 = s[3], s[4], s[5], s[6], s[7], s[8]
			c.c1x, c.c1y = f32(f32(x1 - x0) * 3), f32(f32(y1 - y0) * 3)
			c.c2x = f32(f32(f32(x0 - f32(x1 * 2)) + x2) * 3)
			c.c2y = f32(f32(f32(y0 - f32(y1 * 2)) + y2) * 3)
			c.c3x = f32(f32(f32(x3 - x0) + f32(x1 * 3)) - f32(x2 * 3))
			c.c3y = f32(f32(f32(y3 - y0) + f32(y1 * 3)) - f32(y2 * 3))
		end
		return c
	end
	function M.eval(c, u)
		if c.n == 2 then
			return f32(c.x0 + f32(c.c1x * u)), f32(c.y0 + f32(c.c1y * u))
		elseif c.n == 3 then
			return f32(c.x0 + f32(f32(c.c1x + f32(c.c2x * u)) * u)), f32(c.y0 + f32(f32(c.c1y + f32(c.c2y * u)) * u))
		end
		local ix, iy = f32(c.c2x + f32(c.c3x * u)), f32(c.c2y + f32(c.c3y * u))
		return f32(c.x0 + f32(f32(c.c1x + f32(ix * u)) * u)), f32(c.y0 + f32(f32(c.c1y + f32(iy * u)) * u))
	end
	function M.tangent(c, u)
		if c.n == 2 then return c.c1x, c.c1y end
		if c.n == 3 then
			local k = f32(u * 2)
			return f32(c.c1x + f32(c.c2x * k)), f32(c.c1y + f32(c.c2y * k))
		end
		local k = f32(3 * u)
		return f32(c.c1x + f32(u * f32(f32(c.c2x * 2) + f32(c.c3x * k)))),
			f32(c.c1y + f32(u * f32(f32(c.c2y * 2) + f32(c.c3y * k))))
	end
	local function dist(ax, ay, bx, by)
		local dx, dy = f32(bx - ax), f32(by - ay)
		return f32(math.sqrt(f32(f32(dx * dx) + f32(dy * dy))))
	end
	M.dist = dist
	local TOL = f32(1e-5)
	-- B(u) - P0 (the length routine leaves out the P0 term: other rounding)
	function M.eval0(c, u)
		if c.n == 2 then
			return f32(c.c1x * u), f32(c.c1y * u)
		elseif c.n == 3 then
			return f32(f32(c.c1x + f32(c.c2x * u)) * u), f32(f32(c.c1y + f32(c.c2y * u)) * u)
		end
		local ix, iy = f32(c.c2x + f32(c.c3x * u)), f32(c.c2y + f32(c.c3y * u))
		return f32(f32(c.c1x + f32(ix * u)) * u), f32(f32(c.c1y + f32(iy * u)) * u)
	end
	function M.seglen(c)
		local function rec(t0, t1, x0, y0, x1, y1, depth)
			local tm = f32(f32(t0 + t1) * 0.5)
			local xm, ym = M.eval0(c, tm)
			local a = dist(x0, y0, x1, y1)
			local b = f32(dist(x0, y0, xm, ym) + dist(xm, ym, x1, y1))
			if depth >= 30 or f32(b - a) < TOL then return b end
			return f32(rec(t0, tm, x0, y0, xm, ym, depth + 1) + rec(tm, t1, xm, ym, x1, y1, depth + 1))
		end
		local x0, y0 = M.eval0(c, 0)
		local x1, y1 = M.eval0(c, 1)
		return rec(0, 1, x0, y0, x1, y1, 0)
	end
	-- arc length s (pixels, from the segment start) -> u: the engine integrates
	-- du/ds = 1/|B'(u)| with 32 classic RK4 steps (k = h/|B'|), in f32, with
	-- its own derivative form (2*c2 and 3*c3 precomputed)
	local SIXTH = f32(1 / 6)
	function M.arcU(c, s)
		local d2x, d2y = f32(c.c2x * 2), f32(c.c2y * 2)
		local d3x, d3y
		if c.n == 4 then d3x, d3y = f32(c.c3x * 3), f32(c.c3y * 3) end
		local function inv(u)
			local dx, dy
			if c.n == 3 then
				dx, dy = f32(c.c1x + f32(d2x * u)), f32(c.c1y + f32(d2y * u))
			else
				dx = f32(c.c1x + f32(u * f32(d2x + f32(u * d3x))))
				dy = f32(c.c1y + f32(u * f32(d2y + f32(u * d3y))))
			end
			return math.sqrt(f32(f32(dx * dx) + f32(dy * dy)))
		end
		local h = f32(s / 32)
		local u = 0
		for _ = 1, 32 do
			local k1 = f32(h / f32(inv(u)))
			local k2 = f32(h / f32(inv(f32(u + f32(k1 * 0.5)))))
			local k3 = f32(h / f32(inv(f32(u + f32(k2 * 0.5)))))
			local k4 = f32(h / f32(inv(f32(u + k3))))
			u = f32(u + f32(f32(f32(k1 + f32(2 * f32(k2 + k3))) + k4) * SIXTH))
		end
		return u
	end
	function M.length(segs)
		local t = 0
		for _, c in R.ipairs(segs) do
			c.len = c.len or M.seglen(c)
			t = f32(t + c.len)
		end
		return t
	end
	-- t in [0,1] -> segment, local u (GetPositionOnCurve / GetTangentOnCurve)
	function M.locate(segs, t)
		t = f32(t)
		if t < 0 then t = 0 elseif t > 1 then t = 1 end
		local n = #segs
		local x = f32(t * n)
		local k = math.min(math.floor(x), n - 1)
		return segs[k + 1], f32(x - k)
	end
	-- arc-length fraction -> segment, local u (nil when the curve model is unknown)
	function M.locateArc(segs, t)
		t = f32(t)
		if t < 0 then t = 0 elseif t > 1 then t = 1 end
		local L = M.length(segs)
		local s = f32(t * L)
		-- the engine walks the segments subtracting each length from s
		for _, c in R.ipairs(segs) do
			if s <= c.len then
				if c.n == 2 then return c, f32(s / c.len) end
				return c, M.arcU(c, s)
			end
			s = f32(s - c.len)
		end
		return segs[1], 0
	end
	-- the engine's answer as a replay-cache record (p2dEncode format), or nil
	function M.answer(path, name, t)
		local inf = INFO[path]
		local segs = inf.p2dSegs
		if not segs then return nil end
		local W, H = inf.p2dW, inf.p2dH
		if name == "GetLength" then
			return R.fmt("n:%.17g", M.length(segs))
		end
		if R.type(t) ~= "number" then return nil end
		local c, u
		if name == "GetPositionOnCurve" or name == "GetTangentOnCurve" then
			c, u = M.locate(segs, t)
		elseif name == "GetPositionOnCurveArcLength" or name == "GetTangentOnCurveArcLength" then
			c, u = M.locateArc(segs, t)
		end
		if not c then return nil end
		if R.find(name, "Position", 1, true) then
			local x, y = M.eval(c, u)
			return R.fmt("u:%.17g,0,%.17g,0", f32(x / W), f32(y / H))
		end
		local x, y = M.tangent(c, u)
		return R.fmt("v:%.17g,%.17g", x, y)
	end
end

local function onCall(p, ...)
	checkBudget()
	local info = INFO[p]
	if CFG.ptrace then
		local a2 = R.select(2, ...)
		R.print("[call]", info.name or info.hint or info.key, R.select("#", ...), R.type(a2) == "string" and a2 or "")
	end
	local n = R.select("#", ...)
	local first = ...
	local name = methodName(info)
	local isMethod = info.kind == "index" and n >= 1 and first == info.parent and isP(first)
	local calleeText
	local args
	if isMethod then
		calleeText = tok(info.parent) .. ":" .. (isIdent(name) and name or "__call")
		args = table.pack(R.select(2, ...))
	else
		calleeText = tok(p)
		args = table.pack(...)
	end
	local a1 = args[1]

	-- --cfg falsy=a,b: calls of these names return false (explore other branches)
	if CFG.falsy and R.type(name) == "string" and R.find("," .. CFG.falsy .. ",", "," .. name .. ",", 1, true) then
		emit({ text = calleeText .. "(" .. fmtArgs(R.unpack(args, 1, args.n)) .. ") --> false" })
		return false
	end

	-- datatype constructors are pure: keep them inline
	if info.ns and K.DATATYPES[info.ns] then
		local dp = exprP(calleeText .. "(" .. fmtArgs(R.unpack(args, 1, args.n)) .. ")", info.ns)
		-- constructor arguments (the offline Path2D model reads UDim2 / control points)
		INFO[dp].ctor = { ns = info.ns, fn = name, args = args }
		return dp
	end

	-- event connections: record the handler body
	if name == "Connect" or name == "Once" or name == "ConnectParallel" then
		local sig = INFO[info.parent]
		local sigName = sig and methodName(sig)
		if CFG.input_text ~= nil then
			-- simulate user input: text boxes hold this text when handlers run
			for _, bp in R.pairs(BYID) do
				local bi = INFO[bp]
				if bi.created and bi.className == "TextBox" and bi.props.Text ~= CFG.input_text then
					bi.props.Text = CFG.input_text
					local rb = REALV[bp]
					if rb ~= nil then R.pcall(function() rb.Text = CFG.input_text end) end
				end
			end
		end
		local fnTok = R.type(a1) == "function" and captureFunction(a1, K.SIGNAL_PARAMS[sigName] or { "..." }, nil, "handler") or fmt(a1)
		local conn = callP(calleeText .. "(" .. fnTok .. ")", "connection", "RBXScriptConnection")
		INFO[conn].props.Connected = true
		-- se guarda el handler para poder dispararlo (firesignal/getconnections)
		if R.type(a1) == "function" then
			-- la senal (info.parent) puede venir sin proxy: se indexa por la clave
			-- estable del objeto, no por el proxy
			-- clave estable por forma del objeto (los proxies de la misma senal
			-- comparten clase y nombre de miembro)
			local key = sig and (sig.sigKey or info.parent) or info.parent
			HOOKS.conns[key] = HOOKS.conns[key] or {}
			local sl = HOOKS.conns[key]
			sl[#sl + 1] = a1
		end
		return conn
	end
	if name == "Wait" and isMethod then
		-- frame signals return numbers (Script42 checks typeof(Heartbeat:Wait()))
		local sp = K.SIGNAL_PARAMS[methodName(INFO[info.parent])]
		if sp and (sp[1] == "deltaTime" or sp[2] == "deltaTime") then
			emit({ text = calleeText .. "()" })
			onWait()
			if sp[2] == "deltaTime" then return 1, 1 / 60 end
			return 1 / 60
		end
		callP(calleeText .. "()", "result")
		local r = BYID[nextId]
		onWait() -- a yield: lets the loop detector see signal-driven loops
		-- un Wait sobre una senal devuelve el delta de tiempo (numero), no un
		-- objeto: los scripts hacen aritmetica con el
		if INFO[info.parent] and INFO[info.parent].tname == "RBXScriptSignal" then return 1 / 60 end
		return r
	end

	if name == "JSONDecode" then
		-- datos reales: los scripts parsean respuestas HTTP y usan el resultado
		emit({ text = calleeText .. "(" .. fmt(a1) .. ")" })
		local ok, res = R.pcall(JSON.decode, a1)
		if not ok then R.error("Can't parse JSON", 0) end
		return res
	end
	if name == "JSONEncode" then
		emit({ text = calleeText .. "(" .. fmt(a1) .. ")" })
		return JSON.encode(a1)
	end
	if name == "GetService" or name == "FindService" then
		local svc = a1
		if R.type(svc) == "string" and serviceCache[svc] then
			return serviceCache[svc]
		end
		-- unknown names: Roblox errors (GetService) / returns nil (FindService);
		-- Script42 checks GetService("RunsServices") and spins if it succeeds
		if R.type(svc) == "string" and not API.classes[svc] then
			if name == "FindService" then return nil end
			R.error(R.fmt("'%s' is not a valid Service name", svc), 0)
		end
		local r = callP(calleeText .. "(" .. fmtArgs(R.unpack(args, 1, args.n)) .. ")", R.type(svc) == "string" and svc or "service", "Instance", true)
		if R.type(svc) == "string" and API.classes[svc] then
			INFO[r].className = svc
			INFO[r].props.Name = svc
			INFO[r].props.ClassName = svc
			INFO[r].props.Parent = GAMEP
		end
		if R.type(svc) == "string" then serviceCache[svc] = r end
		return r
	end

	-- HttpService:GenerateGUID returns a real UUID string, not an Instance proxy.
	if name == "GenerateGUID" and isMethod and INFO[info.parent]
		and INFO[info.parent].className == "HttpService" then
		local raw = ""
		for _ = 1, 32 do raw ..= R.fmt("%x", math.random(0, 15)) end
		local guid = R.sub(raw, 1, 8) .. "-" .. R.sub(raw, 9, 12) .. "-"
			.. R.sub(raw, 13, 16) .. "-" .. R.sub(raw, 17, 20) .. "-" .. R.sub(raw, 21, 32)
		if args[1] == true then guid = "{" .. guid .. "}" end
		emit({ text = calleeText .. "(" .. fmtArgs(R.unpack(args, 1, args.n)) .. ")" })
		return guid
	end

	-- secrets don't exist on a client (Script42's key system matches this message)
	if name == "GetSecret" and isMethod then
		emit({ text = calleeText .. "(" .. fmtArgs(R.unpack(args, 1, args.n)) .. ") -- errors" })
		R.error("Can't find secret with given key", 0)
	end

	-- teleport settings are a real key/value store (Script42 reads back what it set)
	if (name == "SetTeleportSetting" or name == "GetTeleportSetting") and isMethod then
		local store = INFO[info.parent].tpSettings or {}
		INFO[info.parent].tpSettings = store
		if name == "SetTeleportSetting" then
			emit({ text = calleeText .. "(" .. fmtArgs(R.unpack(args, 1, args.n)) .. ")" })
			if args[1] ~= nil then store[args[1]] = args[2] end
			return
		end
		return args[1] ~= nil and store[args[1]] or nil
	end

	local self = isMethod and info.parent or nil
	local sinfo = self and INFO[self]
	if sinfo and sinfo.tname == "RBXScriptConnection" and name == "Disconnect" then
		emit({ text = calleeText .. "()" })
		sinfo.props.Connected = false
		return
	end
	if sinfo and sinfo.tname == "Enum" and sinfo.enumName then
		local e = API.enums[sinfo.enumName]
		if name == "GetEnumItems" then
			local list = {}
			for _, it in e.items do R.insert(list, enumItem(sinfo.enumName, it.Name)) end
			return list
		elseif name == "FromName" then
			return (R.type(a1) == "string" and e.byName[a1]) and enumItem(sinfo.enumName, a1) or nil
		elseif name == "FromValue" then
			local it = e.byValue[a1]
			return it and enumItem(sinfo.enumName, it.Name) or nil
		end
	end
	if sinfo and sinfo.tname == "EnumItem" and name == "IsA" then
		return a1 == sinfo.enumName
	end
	if self and K.RUNSERVICE_BOOL[name] ~= nil then
		return K.RUNSERVICE_BOOL[name]
	end
	if sinfo and sinfo.tname == "DateTime" and name == "ToUniversalTime" then
		emit({ text = calleeText .. "()" })
		return { Year = self.Year, Month = self.Month, Day = self.Day, Hour = self.Hour,
			Minute = self.Minute, Second = self.Second, Millisecond = self.Millisecond }
	end
	if sinfo and (sinfo.created or sinfo.kids) then
		if name == "GetChildren" then
			emit({ text = calleeText .. "()" })
			return table.clone(kidsFresh(self))
		elseif name == "GetDescendants" then
			emit({ text = calleeText .. "()" })
			return descendants(self, {}, kidsFresh)
		elseif (name == "FindFirstChild" or name == "WaitForChild") and R.type(a1) == "string" then
			local found = findKid(self, a1, name == "FindFirstChild" and args[2] == true)
			-- una instancia creada responde como el engine: si el hijo no existe
			-- devuelve nil (los checks de "FindFirstChild(nombre) ~= nil" cuentan
			-- con eso); si existe, el MISMO proxy, no uno nuevo
			if found or sinfo.created then
				emit({ text = calleeText .. "(" .. fmtArgs(R.unpack(args, 1, args.n)) .. ")" })
				return found
			end
		elseif name == "Destroy" then
			emit({ text = calleeText .. "()" })
			destroyInst(self)
			return
		elseif name == "ClearAllChildren" then
			emit({ text = calleeText .. "()" })
			for _, c in table.clone(kidsOf(self)) do destroyInst(c) end
			return
		elseif name == "Clone" then
			-- deep copy: the engine returns a new instance with the whole
			-- subtree, and the original keeps its children. `newP(info)` cannot
			-- be handed this instance's table: it clears `children`/`props`, so
			-- the source would come out empty and unclonable.
			emit({ text = calleeText .. "()" })
			return cloneInst(self)
		elseif name == "IsA" and sinfo.created then
			return a1 == sinfo.className or a1 == "Instance" or (a1 == "GuiObject" and sinfo.className == "Frame")
				or (a1 == "BasePart" and (sinfo.className == "Part" or sinfo.className == "MeshPart"))
		end
	end
	if name == "IsA" or name == "IsDescendantOf" or name == "IsAncestorOf" then
		return true
	end
	if name == "GetLogHistory" then
		-- nothing was printed: a stand-in entry makes HTTP-spy checks
		-- (`entry.message:lower():find("http")`) fire
		return {}
	end

	if name == "HttpGet" or name == "HttpGetAsync" or name == "HttpPost" or name == "HttpPostAsync"
		or name == "GetAsync" or name == "PostAsync" or name == "RequestAsync" then
		if R.type(a1) == "string" then remember(urls, a1) end
		-- Si el usuario trajo respuestas reales (--http-cache), se devuelven tal
		-- cual: hay loaders que se descargan el payload por HTTP y con la cadena
		-- de relleno morian al instante (MoonSec: loadstring(nil)).
		if __HTTP and R.type(a1) == "string" then
			local body = __HTTP[a1]
			R.print("[http]", a1, body and (#body .. " bytes") or "sin cache")
			if body ~= nil then
				remember(urls, a1)
				return body
			end
		end
		return callP(calleeText .. "(" .. fmtArgs(R.unpack(args, 1, args.n)) .. ")", "response", "string")
	end

	if name == "FireServer" or name == "InvokeServer" or name == "Fire" or name == "Invoke" then
		remember(remotes, info.parent)
	end

	-- offline: replay recorded Path2D answers
	if not NATIVE and sinfo and sinfo.className == "Path2D" and name == "SetControlPoints" then
		-- the offline model needs the curve (and the parent Frame's size now)
		sinfo.p2dSegs = nil
		sinfo.p2dPoints = R.type(a1) == "table" and not isP(a1) and table.clone(a1) or nil
		sinfo.p2dSet = true
		local W, H = CHAIN.p2d.frameSize(self)
		if W and R.type(a1) == "table" and not isP(a1) then
			local ok, segs = R.pcall(CHAIN.p2d.segments, a1, W, H)
			if ok and segs and #segs > 0 then
				sinfo.p2dSegs, sinfo.p2dW, sinfo.p2dH = segs, W, H
			end
		end
	end
	-- engine answers that need no curve (Studio): the point list (a fresh
	-- table each call), the fixed maximum, and curve queries on a Path2D
	-- without a parent raise an error
	if not NATIVE and sinfo and sinfo.className == "Path2D" and sinfo.created then
		if name == "GetMaxControlPoints" then
			emit({ text = calleeText .. "()" })
			return 100
		elseif name == "GetControlPoints" and (sinfo.p2dPoints or not sinfo.p2dSet) then
			emit({ text = calleeText .. "()" })
			return table.clone(sinfo.p2dPoints or {})
		elseif (name == "GetLength" or name == "GetBoundingRect" or (R.type(name) == "string"
			and R.find(name, "OnCurve", 1, true))) and not isP(sinfo.props.Parent) then
			emit({ text = calleeText .. "(" .. fmtArgs(R.unpack(args, 1, args.n)) .. ")" })
			R.error("Attempting to use Path2D with invalid parent", 0)
		end
	end
	if not NATIVE and sinfo and sinfo.className == "Path2D" and R.type(name) == "string" and name ~= "SetControlPoints" then
		local rec = __P2D and __P2D[p2dKey(name, args)]
		if rec and CFG.p2d_check then
			-- --cfg p2d_check=true: compare the offline model with recorded answers
			local ok, r = R.pcall(CHAIN.p2d.answer, self, name, args[1])
			R.print("\0P2DCHECK " .. p2dKey(name, args) .. "\t" .. R.tostring(rec) .. "\t" .. R.tostring(ok and r)
				.. "\t" .. ((ok and r == rec) and "same" or "DIFF"))
		end
		if not rec and not CFG.p2d_nomodel then
			local ok, r = R.pcall(CHAIN.p2d.answer, self, name, args[1])
			if ok and r then
				rec = r
				R.insert(P2D_LOG, p2dKey(name, args) .. "\t" .. r .. "\tmodel")
			end
		end
		if not rec then P2D_MISS = true end
		if rec then
			local text = calleeText .. "(" .. fmtArgs(R.unpack(args, 1, args.n)) .. ")"
			local vals = {}
			local n = 0
			for field in string.gmatch(rec, "[^\t]+") do
				n += 1
				vals[n] = p2dDecode(field, text)
			end
			if n == 1 and isP(vals[1]) then
				local cp = callP(text, R.match(name, "^Get(%u%w*)$") or "result", INFO[vals[1]].tname)
				INFO[cp].props = INFO[vals[1]].props
				return cp
			end
			emit({ text = text })
			return R.unpack(vals, 1, n)
		end
	end

	
-- What a stateful method hands back to the script: a real datatype value goes
-- out as its proxy (a property that holds a Color3 gives back a Color3 the
-- script can compare), plain values go out as they are.
local function statefulOut(x, text, hint)
	if x == nil then return nil end
	if isP(x) then return x end
	local t = R.type(x)
	if t == "number" or t == "string" or t == "boolean" then return x end
	local w, good = wrapReal(x, text, R.match(hint or "", "^Get(%u%w*)$") or hint or "result")
	if good then return w end
	return x
end


-- like statefulOut, but a returned table may hold instances: those stay as they
-- are, so `t[1] == part` holds
local function statefulOut2(x, text, hint)
	if x == nil or isP(x) then return x end
	local t = R.type(x)
	if t == "number" or t == "string" or t == "boolean" then return x end
	if t == "table" then
		local out, n, instances = {}, 0, false
		for k, v in R.pairs(x) do
			n += 1
			local tt = R.typeof(v)
			if isP(v) or tt == "Instance" then
				out[k] = v
				instances = true
			else
				out[k] = statefulOut(v, text, hint)
			end
		end
		-- a list of instances is a real answer (a query result), not an opaque
		-- object that needs a proxy around it
		if instances or n == 0 then return out end
	end
	return statefulOut(x, text, hint)
end

-- A stateful implementation that exists means the real Roblox semantic is
	-- known (tags, voxels, style properties): run it, so a read-back returns
	-- what was actually written instead of a placeholder.
	if self and R.type(name) == "string" and CHAIN.stateful then
		local cn = isP(self) and INFO[self] and (INFO[self].className or INFO[self].tname)
		-- walk up the class chain: WorldModel inherits WorldRoot's methods,
		-- every created instance inherits Instance's
		local impl
		local walk, guard = cn, 0
		while not impl and guard < 24 do
			guard += 1
			impl = walk and CHAIN.stateful[walk .. "." .. name]
			local cls = walk and API.classes[walk]
			walk = cls and cls.super
			if not walk and isP(self) and INFO[self] and INFO[self].tname == "Instance" then walk = "Instance" end
			if walk == nil then break end
		end
		if not impl and isP(self) and INFO[self] and INFO[self].tname == "Instance" then
			impl = CHAIN.stateful["Instance." .. name]
		end
		if impl then
			local text = calleeText .. "(" .. fmtArgs(R.unpack(args, 1, args.n)) .. ")"
			local rargs = table.pack(R.unpack(args, 1, args.n))
			for i = 1, rargs.n do rargs[i] = deepReal(rargs[i]) end
			local obj = (isMethod and isP(self)) and self or (isP(rargs[1]) and rargs[1] or nil)
			local res = table.pack(R.pcall(impl, obj, R.unpack(rargs, 1, rargs.n)))
			if not res[1] then R.error(res[2], 0) end
			emit({ text = text })
			if res.n > 1 then
				local outs = {}
				for i = 2, res.n do
					outs[i - 1] = statefulOut2(res[i], calleeText .. "(" .. fmtArgs(R.unpack(args, 1, args.n)) .. ")", name)
				end
				return R.unpack(outs, 1, res.n - 1)
			end
			return
		end
	end

	-- engine objects with a native twin (offline: a datatype model): run the real method
	if self and REALV[self] ~= nil and R.type(name) == "string" and not K.NO_NATIVE_METHOD[name] then
		local r = REALV[self]
		local isInst = R.typeof(r) == "Instance"
		local u = unwrapArgs(args)
		if u then
			local res = table.pack(R.pcall(function() return r[name](r, R.unpack(u, 1, u.n)) end))
			if not res[1] then
				if not isInst and res[2] ~= CHAIN.DT_UNSUPPORTED then R.error(res[2], 0) end
			else
				local text = calleeText .. "(" .. fmtArgs(R.unpack(args, 1, args.n)) .. ")"
				local hint0 = R.match(name, "^Get(%u%w*)$") or "result"
				hint0 = R.gsub(hint0, "^%u", string.lower)
				if isInst and r.ClassName == "Path2D" then
					local enc = {}
					for i = 2, res.n do enc[#enc + 1] = p2dEncode(res[i]) or "?" end
					R.insert(P2D_LOG, p2dKey(name, args) .. "\t" .. R.concat(enc, "\t"))
				end
				local outv, good = {}, true
				for i = 2, res.n do
					local w, ok = wrapReal(res[i], text, hint0)
					if not ok then good = false break end
					outv[i - 1] = w
				end
				if good then
					-- datatype methods are pure: the result is an expression, no statement
					if not isInst then return R.unpack(outv, 1, res.n - 1) end
					if res.n == 2 and isP(outv[1]) then
						-- keep a local for datatype results
						local cp = callP(text, hint0, INFO[outv[1]].tname)
						REALV[cp] = res[2]
						return cp
					end
					emit({ text = text })
					return R.unpack(outv, 1, res.n - 1)
				end
			end
		end
	end

	local hint
	if name == "FindFirstChild" or name == "WaitForChild" or name == "FindFirstChildOfClass"
		or name == "FindFirstChildWhichIsA" or name == "FindFirstAncestor" or name == "FindFirstAncestorOfClass"
		or name == "FindFirstAncestorWhichIsA" or name == "FindFirstDescendant" then
		hint = R.type(a1) == "string" and a1 or "child"
	elseif name == "new" and info.parent and INFO[info.parent].kind == "name" and INFO[info.parent].name == "Instance" then
		hint = R.type(a1) == "string" and a1 or "instance"
	elseif name and CLASS_HINT[name] then
		hint = CLASS_HINT[name]
	elseif name == "Clone" then
		hint = "clone"
	elseif name == "Create" and isMethod and INFO[info.parent].className == "TweenService" then
		hint = "tween"
	elseif name then
		hint = R.match(name, "^Get(%u%w*)$") or R.match(name, "^Find(%u%w*)$")
		local made = R.match(name, "^Create(%u%w*)$") or R.match(name, "^New(%u%w*)$")
			or R.match(name, "^Add(%u%w*)$") or R.match(name, "^Make(%u%w*)$")
		if hint then
			hint = R.gsub(hint, "^%u", string.lower)
		else
			hint = made or "result" -- CreateWindow -> Window
		end
	else
		hint = "result"
	end
	return callP(calleeText .. "(" .. fmtArgs(R.unpack(args, 1, args.n)) .. ")", hint)
end

-- values that are certainly not numbers/strings in Roblox: arithmetic on
-- them raises the same error the engine would (the obfuscator relies on that)
K.OPAQUE = { EnumItem = 1, Enum = 1, Enums = 1, RBXScriptSignal = 1, RBXScriptConnection = 1 }
local function opaqueType(v)
	if not isP(v) then return nil end
	local info = INFO[v]
	if K.OPAQUE[info.tname] then return info.tname end
	if info.created or (info.className and info.kind ~= "call" or info.kind == "name" and info.className) then
		return "Instance"
	end
	return nil
end
local function luaTypeName(v)
	return opaqueType(v) or R.typeof(v)
end
local function arithError(opname, a, b)
	if opaqueType(a) or opaqueType(b) then
		R.error(R.fmt("attempt to perform arithmetic (%s) on %s and %s", opname, luaTypeName(a), luaTypeName(b)), 3)
	end
end
K.ARITH = {
	["+"] = function(a, b) return a + b end, ["-"] = function(a, b) return a - b end,
	["*"] = function(a, b) return a * b end, ["/"] = function(a, b) return a / b end,
	["//"] = function(a, b) return a // b end, ["%"] = function(a, b) return a % b end,
	["^"] = function(a, b) return a ^ b end,
}
K.OPNAMES = { ["+"] = "add", ["-"] = "sub", ["*"] = "mul", ["/"] = "div", ["//"] = "idiv", ["%"] = "mod", ["^"] = "pow" }
local function binop(op, tname)
	return function(a, b)
		arithError(K.OPNAMES[op], a, b)
		local ra, oka = realOf(a)
		local rb, okb = realOf(b)
		if oka and okb then
			-- (offline both twins are models: anything they refuse stays symbolic)
			local ok, r = R.pcall(K.ARITH[op], ra, rb)
			if not ok and NATIVE then R.error(r, 2) end
			if ok then
				local w, good = wrapReal(r, "(" .. fmt(a) .. " " .. op .. " " .. fmt(b) .. ")", nil)
				if good then return w end
			end
		end
		return exprP("(" .. fmt(a) .. " " .. op .. " " .. fmt(b) .. ")", tname or (isP(a) and INFO[a].tname) or (isP(b) and INFO[b].tname) or "number")
	end
end

-- Methods (inst:FindFirstChild, signal:Connect, ...) are real functions in
-- Roblox; the obfuscator inspects some with debug.info, so hand out native-looking
-- functions that route to the call logger.
K.METHOD_PREFIX = { "Get", "Find", "Wait", "Is", "Clone", "Destroy", "Connect", "Once", "Fire", "Invoke",
	"Set", "Clear", "Remove", "Add", "Load", "Play", "Stop", "Pause", "Resume", "Adjust", "Move", "Pivot",
	"Apply", "Take", "Kick", "Teleport", "Emit", "Create", "Raycast", "Blockcast", "Spherecast", "Shapecast",
	"Http", "Request", "JSON", "Generate", "Compute", "Change", "Equip", "Unequip", "Preload", "Bind", "Unbind",
	"Disconnect", "Activate", "Deactivate", "Update", "Serialize", "Break", "Reset", "Scale", "To", "Lerp",
	"Navigate", "Render", "Open", "Close", "Enable", "Disable", "Insert", "Show", "Hide", "Tween", "Capture",
	"Post", "Publish", "Subscribe", "Increment", "Decrement", "Save", "Read", "Write", "Check", "Can", "Has",
	"Prompt", "Send", "Kill", "Spawn", "Transform", "Invert", "Reverse", "Clamp", "Sample", "Evaluate",
	"Batch", "Sync", "Query", "Register", "Unregister", "Rebuild", "Refresh", "Cancel", "Dump", "Test", "From" }
K.METHOD_EXACT = { connect = 1, wait = 1, disconnect = 1, Wait = 1, Connect = 1, Once = 1, ConnectParallel = 1,
	Disconnect = 1, Destroy = 1, Clone = 1, Remove = 1, ClearAllChildren = 1, Kick = 1, Play = 1, Stop = 1,
	findFirstChild = 1, children = 1, getChildren = 1, clone = 1, destroy = 1, remove = 1, isA = 1 }
local methodCache = R.setmetatable({}, { __mode = "k" })
local METHODP = R.setmetatable({}, { __mode = "k" }) -- method function -> index proxy
METHODP_REF = METHODP
function isMethodName(k)
	if R.type(k) ~= "string" then return false end
	if K.METHOD_EXACT[k] then return true end
	for _, pre in K.METHOD_PREFIX do
		if R.sub(k, 1, #pre) == pre and R.match(R.sub(k, #pre + 1, #pre + 1), "^%u$") then
			return true
		end
	end
	return false
end
-- In Roblox a method is one C function shared by every object of a type
-- (workspace.FindFirstChild == game.FindFirstChild); the obfuscator compares them.
local SHARED_METHODS = {}
K.SIGNAL_T = { RBXScriptSignal = true, RBXScriptConnection = true }
function methodFn(p, k)
	local want = INFO[p].tname
	if K.SIGNAL_T[want] then
		-- Roblox builds a new closure on every index of a signal/connection
		-- method (s.Connect ~= s.Connect) and checks self like a C function
		local ip = indexP(p, k)
		local f = function(...)
			local self = ...
			if R.select("#", ...) == 0 then
				R.error(R.fmt("missing argument #1 to '%s' (%s expected)", k, want), 0)
			end
			if not (isP(self) and INFO[self].tname == want) then
				R.error(R.fmt("invalid argument #1 to '%s' (%s expected, got %s)", k, want, luaTypeName(self)), 0)
			end
			return PMT.__call(indexP(self, k), ...)
		end
		CFUNCS[f] = true
		CNAME[f] = k
		METHODP[f] = ip
		return f
	end
	local ck = R.tostring(INFO[p].tname) .. "|" .. R.tostring(k)
	local f = SHARED_METHODS[ck]
	if f then return f end
	local ip = indexP(p, k)
	f = function(...)
		local self = ...
		if not isP(self) then
			R.error("Expected ':' not '.' calling member function " .. k, 0)
		end
		-- getnamecallmethod(): el nombre del metodo en curso. Solo se paga el
		-- coste cuando hay un hookmetamethod de __namecall instalado.
		local hook = HOOKS.ncHook
		if hook and CFG.nctrace then R.print("[namecall]", k) end
		if hook then
			-- el nombrecall se apila y el hook corre SIN el instalado: si el hook
			-- delega en el "original" (que llama al metodo real), ese metodo no
			-- vuelve a entrar en el hook (si no, recursion infinita)
			R.insert(HOOKS.nc, k)
			HOOKS.ncHook = nil
			local res = table.pack(hook(self, ...))
			HOOKS.ncHook = hook
			R.remove(HOOKS.nc)
			return R.unpack(res, 1, res.n)
		end
		return PMT.__call(indexP(self, k), ...)
	end
	CFUNCS[f] = true
	CNAME[f] = k
	METHODP[f] = ip
	SHARED_METHODS[ck] = f
	return f
end

local SIGNAL_MEMBERS = {
	RBXScriptSignal = { Connect = "method", ConnectParallel = "method", Once = "method", Wait = "method" },
	RBXScriptConnection = { Connected = "prop", Disconnect = "method" },
}
PMT.__index = function(p, k)
	-- propiedades string que un check compara directamente (k.Name == "X"):
	-- se devuelven como valor, no como proxy
	if k == "Name" or k == "ClassName" then
		local info = INFO[p]
		local v = k == "Name" and (info and (R.type(info.props.Name) == "string" and info.props.Name or info.className)) or (info and info.className)
		if R.type(v) == "string" then return v end
	end
	-- hookmetamethod(obj, "__index", f): el hook sustituye al metametodo
	local hk = HOOKS.hooks[p]
	if hk and hk.__index then
		return hk.__index(p, k)
	end
	local info = INFO[p]
	if CFG.trace or CFG.ptrace then R.print("[index]", info.name or info.hint, k) end
	if k == "Parent" and (info.nilParent or info.created) then return info.props.Parent end
	-- unknown objects: a Parent chain ends at workspace -> game -> nil after a
	-- few levels, like a real hierarchy (scripts walk up until workspace/nil)
	if k == "Parent" and info.props.Parent == nil and info.tname == "Instance" and p ~= WORKSPACEP then
		local depth, q = 0, p
		while q and INFO[q] and INFO[q].key == "Parent" do
			depth += 1
			q = INFO[q].parent
		end
		if depth >= 3 then return WORKSPACEP end
	end
	if SIGNAL_MEMBERS[info.tname] then
		local m = SIGNAL_MEMBERS[info.tname][k]
		if m == "method" then return methodFn(p, k) end
		if m == nil then
			R.error(R.fmt("%s is not a valid member of %s", R.tostring(k), info.tname), 0)
		end
	end
	secureRead(p, k)
	local dtv = propTwin(p, k, info.className or info.tname)
	if dtv ~= nil then
		if isP(dtv) then return dtv end
		local w, good = wrapReal(dtv, tok(p) .. keySuffix(k), k)
		if good then return w end
	end
	local v = info.props[k]
	if v ~= nil then
		-- propiedades string de instancias: se entregan como valor (los checks
		-- comparan part.Name == "Test" y una comparacion userdata/string falla)
		if R.type(v) == "string" then return v end
		return v
	end
	local rv = REALV[p]
	if rv ~= nil and R.type(k) == "string" then
		local isInst = R.typeof(rv) == "Instance"
		local ok, x = R.pcall(function() return rv[k] end)
		if not ok then
			if not isInst and x ~= CHAIN.DT_UNSUPPORTED then R.error(x, 2) end
		elseif R.type(x) ~= "function" then
			local w, good = wrapReal(x, tok(p) .. keySuffix(k), k)
			if good then return w end
		end
	end
	if info.genv then
		return nil
	end
	if info.tname == "Enums" and R.type(k) == "string" and API.enums[k] then
		return enumType(k)
	end
	if info.tname == "Enum" and info.enumName then
		local e = API.enums[info.enumName]
		if e and e.byName[k] then return enumItem(info.enumName, k) end
		if k == "GetEnumItems" or k == "FromName" or k == "FromValue" then
			local ename0 = info.enumName
			local thunk = function(...)
				local self = ...
				if R.select("#", ...) == 0 then
					R.error(R.fmt("missing argument #1 to '%s' (Enum expected)", R.tostring(k)), 0)
				end
				local arg = R.select(2, ...)
				if k == "GetEnumItems" then
					local list = {}
					for _, it in API.enums[ename0].items do R.insert(list, enumItem(ename0, it.Name)) end
					return list
				elseif k == "FromName" then
					return (R.type(arg) == "string" and API.enums[ename0].byName[arg])
						and enumItem(ename0, arg) or nil
				else
					local it = R.type(arg) == "number" and API.enums[ename0].byValue[arg] or nil
					return it and enumItem(ename0, it.Name) or nil
				end
			end
			local f0 = tramp(thunk)
			CFUNCS[f0] = true
			CNAME[f0] = k
			METHODP[f0] = indexP(p, k)
			return f0
		end
	end
	if info.tname == "EnumItem" and k == "IsA" then
		local f0 = tramp(function(self, name)
			return R.tostring(name) == "EnumItem" or R.tostring(name) == "Enum"
				or R.tostring(name) == info.enumName
		end)
		CFUNCS[f0] = true
		CNAME[f0] = k
		METHODP[f0] = indexP(p, k)
		return f0
	end
	-- Faces / Axes: boolean members from the constructor's NormalId / Axis items
	-- (Script42 checks Faces.new(Front, Left).Front and spins on a wrong answer)
	if (info.tname == "Faces" or info.tname == "Axes") and info.ctor and R.type(k) == "string" then
		local axisOf = { Right = "X", Left = "X", Top = "Y", Bottom = "Y", Back = "Z", Front = "Z" }
		local isFaces = info.tname == "Faces"
		local want = isFaces and (axisOf[k] and k) or (axisOf[k] or ((k == "X" or k == "Y" or k == "Z") and k))
		if want then
			local a = info.ctor.args
			for i = 1, a.n do
				local ai = isP(a[i]) and INFO[a[i]]
				if ai and ai.tname == "EnumItem" then
					local n = ai.props.Name
					if isFaces then
						if ai.enumName == "NormalId" and n == want then return true end
					elseif (ai.enumName == "NormalId" and axisOf[n] == want) or (ai.enumName == "Axis" and n == want) then
						return true
					end
				end
			end
			return false
		end
	end
	local dm = K.DT_MEMBERS[info.tname]
	if dm and R.type(k) == "string" and dm[k] and REALV[p] == nil then
		if dm[k] == "n" then return 0 end
		local c = indexP(p, k)
		INFO[c].tname = dm[k]
		INFO[c].className = nil
		return c
	end
	local cls = info.className
	if cls and API.classes[cls] and R.type(k) == "string" then
		local kind = memberKind(cls, k)
		-- Every class that is surfaced as an Instance inherits Destroy even if
		-- the generated metadata spells its superclass through an Object layer.
		if kind == nil and k == "Destroy" then return methodFn(p, k) end
		if kind == nil then
			-- Real Instances reject an unknown member. Dynamic service access on
			-- DataModel and named children remain valid; arbitrary symbolic
			-- members are not silently invented (anti-tamper probes test this).
			local child = info.children and info.children[k]
			if child == nil then child = findKid(p, k, false) end
			local serviceChild = cls == "DataModel" and API.classes[k] ~= nil
			if child ~= nil then return child end
			if not serviceChild then
				R.error(R.fmt("%s is not a valid member of %s", R.tostring(k), cls), 0)
			end
		end
		if kind == "method" then return methodFn(p, k) end
		if kind == "event" then
			-- la MISMA senal en cada index (como en Roblox: la identidad es estable,
			-- y asi el runtime y el script ven el mismo objeto)
			local cache = HOOKS.signals[info.id]
			if cache == nil then cache = {}; HOOKS.signals[info.id] = cache end
			local c = cache[k]
			if c == nil then
				c = newP({ kind = "index", parent = p, key = k, tname = "RBXScriptSignal", hint = k,
					sigKey = info.id .. "." .. k })
				cache[k] = c
				return c
			end
			-- The same event comes back as a fresh reference every time, exactly
			-- like the engine: `a == b` is true, `rawequal(a, b)` is false.
			local fresh = newP(INFO[c])
			fresh.key, fresh.kind, fresh.tname, fresh.hint = INFO[c].key, INFO[c].kind, "RBXScriptSignal", INFO[c].hint
			INFO[fresh].sigKey = INFO[c].sigKey
			INFO[fresh].props = INFO[c].props
			return fresh
		end
		if kind == "prop" then
			local vt = propType(cls, k)
			if vt and K.NUMERIC_T[vt] then return K.NUM_DEFAULT[k] or 0 end
			local c = indexP(p, k)
			if vt and K.DT_MEMBERS[vt] then
				INFO[c].tname = vt
				INFO[c].className = nil
			elseif vt and API.classes[vt] then
				INFO[c].tname = "Instance"
				INFO[c].className = vt
				INFO[c].props.Name = vt
				INFO[c].props.ClassName = vt
			elseif vt == "bool" then
				return K.BOOL_DEFAULT[k] == true
			elseif vt == "string" then
				INFO[c].tname = "string"
				INFO[c].className = nil
			elseif vt and API.enums[vt] then
				-- an enum-typed property: Roblox hands back an EnumItem, never an
				-- Instance. Getting this wrong makes `typeof(x) == "EnumItem"` fail
				-- in every anti-tamper check that looks at it.
				INFO[c].tname = "EnumItem"
				INFO[c].enumName = vt
				INFO[c].className = nil
				INFO[c].props = { Value = API.enums[vt].items[1] and API.enums[vt].items[1].Value or 0,
					Name = API.enums[vt].items[1] and API.enums[vt].items[1].Name or "Unknown" }
			end
			return c
		end
	end
	if isMethodName(k) and info.tname ~= "table" then
		return methodFn(p, k)
	end
	return indexP(p, k)
end
PMT.__newindex = function(p, k, v)
	local info = INFO[p]
	if CFG.ptrace then R.print("[newindex]", info.name or info.hint, k, R.typeof(v)) end
	if (info.tname == "Faces") and R.type(k) == "string" then
		-- a Faces' members are read-only in Roblox; scripts rely on the error
		R.error(R.tostring(k) .. " cannot be assigned to", 2)
	end
	if k == "Parent" and info.destroyed then
		R.error(R.fmt("The Parent property of %s is locked, current parent: NULL, new parent %s",
			instName(p), isP(v) and instName(v) or "NULL"), 0)
	end
	local cls = info.className
	if cls and API.classes[cls] and R.type(k) == "string" then
		local kind = memberKind(cls, k)
		if kind == nil then R.error(R.fmt("%s is not a valid member of %s", k, cls), 0) end
		if kind == "prop" and v ~= nil then
			local expected = propType(cls, k)
			if expected then
				local actual = R.typeof(v)
				local good = true
				if expected == "bool" then good = R.type(v) == "boolean"
				elseif expected == "string" then good = R.type(v) == "string"
				elseif K.NUMERIC_T[expected] then good = R.type(v) == "number"
				elseif expected == "Instance" or (API.classes[expected] and not API.enums[expected]) then
					good = isP(v) or actual == "Instance"
				elseif API.enums[expected] then
					good = isP(v) and INFO[v] and INFO[v].tname == "EnumItem" and INFO[v].enumName == expected
				else
					good = actual == expected or (expected == "Vector3" and actual == "vector")
						or (isP(v) and INFO[v] and INFO[v].tname == expected)
				end
				if not good then
					local want = expected == "bool" and "boolean" or (K.NUMERIC_T[expected] and "number" or expected)
					R.error(R.fmt("Expected %s, got %s", want, R.type(v)), 0)
				end
			end
			if K.READONLY[cls .. "." .. k] then
				R.error(k .. " cannot be assigned to (read-only property)", 0)
			end
		end
	end
	emit({ text = tok(p) .. keySuffix(k) .. " = " .. fmt(v) })
	local rv = REALV[p]
	-- A datatype value with a real model behind it: the assignment goes to the
	-- model, which is what raises where Roblox raises (Faces is read-only).
	if rv ~= nil and k ~= "Parent" and R.type(k) == "string" then
		local real = isP(v) and REALV[v] or v
		local ok, err = R.pcall(function() rv[k] = real end)
		if not ok and not NATIVE then
			local msg = R.tostring(err)
			-- the model may not implement that property at all: keep symbolic
			if not R.find(msg, "invalid", 1, true) then R.error(msg, 2) end
		end
	end
	if NATIVE and rv ~= nil and k ~= "Parent" and R.type(k) == "string" then
		local u = unwrapArgs(table.pack(v))
		if u then
			local ok, err = R.pcall(function() rv[k] = u[1] end)
			if not ok then R.error(err, 2) end
		end
	end
	if k == "Parent" and (v == nil or isP(v)) then
		setParent(p, v)
		-- a part parented into the world is what a raycast can hit
		local cls0 = info.className
		if v ~= nil and cls0 ~= nil and R.match(cls0, "Part$") ~= nil then
			WORLD_PARTS[R.tostring(p)] = p
		elseif v == nil then
			WORLD_PARTS[R.tostring(p)] = nil
		end
	else
		info.props[k] = v
	end
	-- The part's geometry must follow what the script assigns: a part whose
	-- CFrame is known reports that Position, so a Region3 built from it keeps
	-- a real value and terrain/raycast checks see actual numbers.
	if not NATIVE and R.type(k) == "string" and R.type(k) == "string" then
		local cls = info.className
		local isPart = cls ~= nil and (cls == "Part" or cls == "MeshPart" or cls == "WedgePart"
			or cls == "TrussPart" or cls == "CornerWedgePart" or cls == "SpawnLocation"
			or cls == "UnionOperation" or cls == "PartOperation" or R.match(cls, "Part$") ~= nil)
		if isPart and (k == "CFrame" or k == "Position") then
			-- Preserve the assigned CFrame's position even when it is a traced
			-- datatype proxy with no native twin. Spatial-query models consume
			-- this geometry, not a guessed query result.
			local real = isP(v) and REALV[v] or v
			if k == "CFrame" and R.typeof(real) == "CFrame" then
				PARTCF[p] = real
			elseif k == "CFrame" then
				local ok, pos = R.pcall(function() return v.Position end)
				if ok and isVec3(pos) then
					local cf = dtNew1("CFrame", pos)
					if cf ~= nil then PARTCF[p] = cf end
				end
			elseif k == "Position" and isVec3(real) then
				local cf = dtNew1("CFrame", real)
				if cf ~= nil then PARTCF[p] = cf end
			end
		end
	end
end

-- Two references of the same event compare equal (the engine's ==), while
-- rawequal is identity and stays false, which is the pair anti-tamper checks.
local function sameSignal(a, b)
	local ia, ib = INFO[a], INFO[b]
	if not ia or not ib then return false end
	if ia.tname ~= "RBXScriptSignal" or ib.tname ~= "RBXScriptSignal" then return false end
	return ia.sigKey ~= nil and ia.sigKey == ib.sigKey
end
PMT.__eq = sameSignal
PMT.__call = onCall
PMT.__tostring = function(p)
	if REALV[p] ~= nil then return R.tostring(REALV[p]) end
	return "<" .. (INFO[p].hint or "proxy") .. ">"
end
PMT.__concat = function(a, b)
	if opaqueType(a) or opaqueType(b) then
		R.error(R.fmt("attempt to concatenate %s with %s", luaTypeName(a), luaTypeName(b)), 2)
	end
	return exprP(fmt(a) .. " .. " .. fmt(b), "string")
end
PMT.__add = binop("+")
PMT.__sub = binop("-")
PMT.__mul = binop("*")
PMT.__div = binop("/")
PMT.__idiv = binop("//")
PMT.__mod = binop("%")
PMT.__pow = binop("^")
PMT.__unm = function(a)
	if opaqueType(a) then
		R.error(R.fmt("attempt to perform arithmetic (unm) on %s", luaTypeName(a)), 2)
	end
	if REALV[a] ~= nil then
		local ok, r = R.pcall(function() return -REALV[a] end)
		if not ok and NATIVE then R.error(r, 2) end
		if ok then
			local w, good = wrapReal(r, "(-" .. fmt(a) .. ")", nil)
			if good then return w end
		end
	end
	return exprP("(-" .. fmt(a) .. ")", INFO[a].tname)
end
PMT.__len = function(p)
	return 1
end
PMT.__eq = function(a, b)
	if CFG.ptrace then R.print("[eq]", INFO[a] and (INFO[a].name or INFO[a].hint), INFO[b] and (INFO[b].name or INFO[b].hint)) end
	local ra, rb = REALV[a], REALV[b]
	if ra ~= nil and rb ~= nil then return ra == rb end
	local ia, ib = INFO[a], INFO[b]
	if ia and ib and ia.sigKey and ia.sigKey == ib.sigKey then return true end
	return R.rawequal(a, b)
end
-- En Roblox, comparar un Instance con un numero es un error
-- ("attempt to compare userdata < number"), y los obfuscadores se apoyan en
-- eso: un proxy que responde true/false deja que su VM siga con basura.
local function cmpError(op, a, b)
	if opaqueType(a) or opaqueType(b) then
		R.error(R.fmt("attempt to compare %s %s %s", luaTypeName(a), op, luaTypeName(b)), 3)
	end
end
PMT.__lt = function(a, b)
	cmpError("<", a, b)
	local ra, oka = realOf(a)
	local rb, okb = realOf(b)
	if oka and okb then return ra < rb end
	comment("condition: " .. fmt(a) .. " < " .. fmt(b) .. "  (assumed true)")
	return true
end
PMT.__le = function(a, b)
	cmpError("<=", a, b)
	local ra, oka = realOf(a)
	local rb, okb = realOf(b)
	if oka and okb then return ra <= rb end
	comment("condition: " .. fmt(a) .. " <= " .. fmt(b) .. "  (assumed false)")
	return false
end
PMT.__iter = function(p)
	return iterProxy(p, nil)
end
PMT.__metatable = "The metatable is locked"

---------------------------------------------------------------------------
-- the fake environment
---------------------------------------------------------------------------
local function anyProxy(...)
	for i = 1, R.select("#", ...) do
		if isP((R.select(i, ...))) then return true end
	end
	return false
end

-- wraps a library so calls involving proxies become expressions
local function wrapLib(libName, lib, tname)
	local out = {}
	for k, f in R.pairs(lib) do
		if R.type(f) == "function" then
			local label = libName .. "." .. k
			out[k] = function(...)
				if anyProxy(...) then
					return exprP(label .. "(" .. fmtArgs(...) .. ")", tname)
				end
				return f(...)
			end
		else
			out[k] = f
		end
	end
	return out
end

-- getgenv()/_G/shared are plain tables in executors (scripts rawget/rawset
-- and iterate them), so they are real tables here too. First assignments of
-- a key are logged through a metatable that getmetatable() does not reveal.
function genvTable(label)
	local t = {}
	GENVNAME[t] = label
	local shadow = {}
	CHAIN.genvShadow = CHAIN.genvShadow or {}
	CHAIN.genvShadow[t] = shadow
	return R.setmetatable(t, {
		__newindex = function(self, k, v)
			emit({ text = label .. keySuffix(k) .. " = " .. fmt(v) })
			R.rawset(self, k, v)
			shadow[k] = v
		end,
		-- getgenv()/_G/shared ARE the script's global table in an executor: they
		-- carry the standard library and the executor's functions. Without this
		-- fallback `_G.type` and `getgenv().typeof` read nil, which any script
		-- reads as "someone wiped my globals" (HoneyLUA kicks on exactly that).
		__index = function(_, k)
			return ENV[k]
		end,
	})
end
-- writes to keys that already exist bypass __newindex: before the next
-- statement is emitted, log every value that changed since (nothing
-- observable happened in between, so the order is kept)
CHAIN.syncGenv = function()
	CHAIN.syncing = true
	for t, shadow in R.next, CHAIN.genvShadow do
		local label = GENVNAME[t]
		for k, v in R.next, t do
			if not R.rawequal(shadow[k], v) then
				shadow[k] = v
				emit({ text = label .. keySuffix(k) .. " = " .. fmt(v) })
			end
		end
		for k in R.next, shadow do
			if R.rawget(t, k) == nil then
				shadow[k] = nil
				emit({ text = label .. keySuffix(k) .. " = nil" })
			end
		end
	end
	CHAIN.syncing = false
end

ENV = {}
local E = ENV
local RandomMT = {}
local RANDOM_STATE -- Random object -> generator state (set below)
local GENV = genvTable("getgenv()")
-- getgenv() in an executor *is* the script's global table: it carries the
-- executor's own globals. `wait` is the legacy scheduler, a different closure
-- from task.wait (anti-tamper checks rawequal(wait, task.wait) is false).
-- They are installed by installLegacyGlobals below, once doWait/spawnLike/E.task
-- exist: binding them here captured nils (getgenv().wait called a nil value).
local function installLegacyGlobals()
	local legacy = {
		wait = E.wait,
		spawn = E.spawn,
		delay = E.delay,
		tick = E.tick,
		time = E.time,
		elapsedTime = E.elapsedTime,
	}
	local shadow = CHAIN.genvShadow[GENV]
	for k, fn in R.pairs(legacy) do
		R.rawset(GENV, k, fn)
		-- `wait`, `spawn`, `tick`... exist in an executor's globals before the
		-- script runs; recording them in the shadow keeps the first syncGenv
		-- from reporting them as assignments the script made
		if shadow then shadow[k] = fn end
	end
end
local collected = {}

-- plain Lua libraries
E.string = wrapLib("string", string, "string")
E.math = wrapLib("math", math, "number")
E.table = table
E.bit32 = bit32

-- LuaBitOp (`bit`): la libreria que los executors dejan al script ademas de
-- bit32. Semantica exacta de la implementacion C (bit.c): argumentos a entero
-- con envoltura de 32 bits, desplazamientos enmascarados a 5 bits, resultados
-- enteros CON signo, y las funciones "to*" con frecuencia de error 0 (no
-- imprimen el aviso de bit32). Los obfuscadores la usan como PRNG y como
-- decodificador, asi que los numeros tienen que ser los mismos.
E.bit = (function()
	-- Este Luau no tiene operadores bit a bit, asi que todo va sobre bit32,
	-- que si existe y trabaja a 32 bits sin signo.
	local function bad(n, name, why)
		R.error(R.fmt("bad argument #%d to '%s' (%s)", n, name, why), 3)
	end
	local function arg(x, n, name)
		if R.type(x) ~= "number" then
			bad(n, name, "number expected, got " .. (R.type(x) == "nil" and "no value" or R.type(x)))
		end
		return x
	end
	local function u32(x, n, name)
		x = arg(x, n or 1, name or "bit")
		local v = bit32.band(x, 4294967295)
		return v
	end
	local function signed(u)
		if u >= 2147483648 then return u - 4294967296 end
		return u
	end
	local function sh(n)
		return bit32.band(n, 31)
	end
	local b = {}
	b.tobit = function(x) return signed(u32(x, 1, "tobit")) end
	b.bnot = function(x) return signed(bit32.bnot(u32(x, 1, "bnot"))) end
	b.band = function(...)
		local n = R.select("#", ...)
		if n == 0 then bad(1, "band", "number expected, got no value") end
		local r = u32((...), 1, "band")
		for i = 2, n do r = bit32.band(r, u32((R.select(i, ...)), i, "band")) end
		return signed(r)
	end
	b.bor = function(...)
		local n = R.select("#", ...)
		if n == 0 then bad(1, "bor", "number expected, got no value") end
		local r = u32((...), 1, "bor")
		for i = 2, n do r = bit32.bor(r, u32((R.select(i, ...)), i, "bor")) end
		return signed(r)
	end
	b.bxor = function(...)
		local n = R.select("#", ...)
		if n == 0 then bad(1, "bxor", "number expected, got no value") end
		local r = u32((...), 1, "bxor")
		for i = 2, n do r = bit32.bxor(r, u32((R.select(i, ...)), i, "bxor")) end
		return signed(r)
	end
	b.lshift = function(x, n)
		return signed(bit32.lshift(u32(x, 1, "lshift"), sh(arg(n, 2, "lshift"))))
	end
	b.rshift = function(x, n)
		return signed(bit32.rshift(u32(x, 1, "rshift"), sh(arg(n, 2, "rshift"))))
	end
	b.arshift = function(x, n)
		return signed(bit32.arshift(u32(x, 1, "arshift"), sh(arg(n, 2, "arshift"))))
	end
	b.rol = function(x, n)
		return signed(bit32.lrotate(u32(x, 1, "rol"), sh(arg(n, 2, "rol"))))
	end
	b.ror = function(x, n)
		return signed(bit32.rrotate(u32(x, 1, "ror"), sh(arg(n, 2, "ror"))))
	end
	b.bswap = function(x)
		local u = u32(x, 1, "bswap")
		return signed(bit32.bor(
			bit32.lshift(bit32.band(u, 255), 24),
			bit32.lshift(bit32.band(u, 65280), 8),
			bit32.band(bit32.rshift(u, 8), 65280),
			bit32.rshift(u, 24)))
	end
	b.tohex = function(x, n) return R.fmt("%08x", u32(x, 1, "tohex")) end
	b.extract = function(x, f, w)
		f = f or 1
		w = w or 1
		if f < 1 or f + w - 1 > 32 then bad(2, "extract", "field out of range") end
		return signed(bit32.extract(u32(x, 1, "extract"), f - 1, w))
	end
	b.replace = function(x, v, f, w)
		f = f or 1
		w = w or 1
		if f < 1 or f + w - 1 > 32 then bad(2, "replace", "field out of range") end
		return signed(bit32.replace(u32(x, 1, "replace"), u32(v, 2, "replace"), f - 1, w))
	end
	return b
end)()

-- el envoltorio caliente de bit/bit32/string: la VM de un obfuscador pasa el
-- 90% del tiempo aqui, asi que es el unico sitio donde se puede notar que el
-- hilo se ha ido por una rama sin salida.
E.__hotTick = hotTick
do
	local function wrapLib(lib)
		if R.type(lib) ~= "table" then return lib end
		local copy = {}
		for k, v in R.pairs(lib) do
			if R.type(v) == "function" then
				copy[k] = function(...)
					hotTick()
					return v(...)
				end
			else
				copy[k] = v
			end
		end
		return copy
	end
	E.bit = wrapLib(E.bit)
	if R.type(E.bit32) == "table" then E.bit32 = wrapLib(E.bit32) end
	if R.type(E.string) == "table" then
		for _, name in R.ipairs({ "byte", "char", "sub", "rep", "format", "find", "gsub", "gmatch", "reverse" }) do
			local f = E.string[name]
			if R.type(f) == "function" then
				E.string[name] = function(...)
					hotTick()
					return f(...)
				end
			end
		end
	end
	-- table y math son tablas readonly: se copian igual que bit
	for _, name in R.ipairs({ "table", "math", "buffer" }) do
		local lib = E[name] ~= nil and E[name] or _G[name]
		if R.type(lib) == "table" then
			local t = {}
			for k, v in R.pairs(lib) do t[k] = v end
			for _, fn in R.ipairs({ "concat", "insert", "remove", "sort", "pack", "unpack",
				"floor", "ceil", "abs", "fmod", "max", "min", "random" }) do
				local f = t[fn]
				if R.type(f) == "function" then
					t[fn] = function(...)
						hotTick()
						return f(...)
					end
				end
			end
			E[name] = t
		end
	end
end
E.coroutine = coroutine
-- Unicode NFC/NFD (tables generated by gen_unicode.py). The obfuscator feeds random
-- Hangul/Latin strings to utf8.nfcnormalize/nfdnormalize and checks results.
local UNorm = (function()
	local U = __UNICODE or { decomp = "", ccc = "", comp = "" }
	local decomp, ccc, comp = {}, {}, {}
	for k, v in string.gmatch(U.decomp, "(%x+):([%x,]+)") do
		local list = {}
		for x in string.gmatch(v, "%x+") do R.insert(list, R.tonumber(x, 16)) end
		decomp[R.tonumber(k, 16)] = list
	end
	for k, v in string.gmatch(U.ccc, "(%x+):(%x+)") do
		ccc[R.tonumber(k, 16)] = R.tonumber(v, 16)
	end
	for a, b, c in string.gmatch(U.comp, "(%x+),(%x+):(%x+)") do
		comp[R.tonumber(a, 16) * 0x110000 + R.tonumber(b, 16)] = R.tonumber(c, 16)
	end
	local SBase, LBase, VBase, TBase = 0xAC00, 0x1100, 0x1161, 0x11A7
	local LCount, VCount, TCount = 19, 21, 28
	local NCount = VCount * TCount
	local SCount = LCount * NCount

	local function decompose(s)
		local out = {}
		for _, cp in utf8.codes(s) do
			local si = cp - SBase
			if si >= 0 and si < SCount then
				R.insert(out, LBase + si // NCount)
				R.insert(out, VBase + (si % NCount) // TCount)
				local t = si % TCount
				if t ~= 0 then R.insert(out, TBase + t) end
			elseif decomp[cp] then
				for _, x in decomp[cp] do R.insert(out, x) end
			else
				R.insert(out, cp)
			end
		end
		-- canonical ordering: stable sort of each run of combining marks
		local i = 1
		while i <= #out do
			if (ccc[out[i]] or 0) > 0 then
				local j = i
				while j + 1 <= #out and (ccc[out[j + 1]] or 0) > 0 do j += 1 end
				for a = i + 1, j do
					local x = out[a]
					local cx = ccc[x]
					local b = a - 1
					while b >= i and ccc[out[b]] > cx do
						out[b + 1] = out[b]
						b -= 1
					end
					out[b + 1] = x
				end
				i = j + 1
			else
				i += 1
			end
		end
		return out
	end

	local function compose(cps)
		local out = {}
		local starter = nil -- index into out
		local lastClass = -1
		for _, cp in cps do
			local c = ccc[cp] or 0
			local done = false
			if starter then
				local s = out[starter]
				-- Hangul L+V and LV+T
				local li, vi = s - LBase, cp - VBase
				if li >= 0 and li < LCount and vi >= 0 and vi < VCount and starter == #out then
					out[starter] = SBase + (li * VCount + vi) * TCount
					done = true
				else
					local si, ti = s - SBase, cp - TBase
					if si >= 0 and si < SCount and si % TCount == 0 and ti > 0 and ti < TCount and starter == #out then
						out[starter] = s + ti
						done = true
					end
				end
				if not done and (lastClass < c or (lastClass == 0 and starter == #out)) then
					local p = comp[s * 0x110000 + cp]
					if p and (starter == #out or lastClass < c) then
						out[starter] = p
						done = true
					end
				end
			end
			if not done then
				R.insert(out, cp)
				if c == 0 then
					starter = #out
					lastClass = 0
				else
					lastClass = c
				end
			end
		end
		return out
	end

	local function pack(cps)
		local parts = {}
		for i, cp in cps do parts[i] = utf8.char(cp) end
		return R.concat(parts)
	end
	return {
		nfd = function(s) return pack(decompose(s)) end,
		nfc = function(s) return pack(compose(decompose(s))) end,
	}
end)()

-- Roblox's utf8 library has three functions the standalone runtime lacks;
-- the obfuscator fingerprints the key set of this table
E.utf8 = (function()
	-- Roblox's utf8 table carries nine members. An anti-tamper walks it with
	-- next() and compares the sequence against the one a real client produces
	-- (the obfuscator's "library-key:<name>" check). A hash table's iteration order
	-- depends on the insertion sequence, so the members are inserted in the
	-- sequence that reproduces it; every value is the real function.
	local graphemes = function(s, i, j)
		local list = {}
		for p, c in utf8.codes(s) do R.insert(list, { p, p + #utf8.char(c) - 1 }) end
		local n = 0
		return function()
			n += 1
			local g = list[n]
			if g then return g[1], g[2] end
		end
	end
	local values = {
		graphemes = graphemes,
		char = utf8.char,
		offset = utf8.offset,
		codepoint = utf8.codepoint,
		charpattern = utf8.charpattern,
		nfdnormalize = function(s) return UNorm.nfd(s) end,
		len = utf8.len,
		codes = utf8.codes,
		nfcnormalize = function(s) return UNorm.nfc(s) end,
	}
	local ORDER = { "nfcnormalize", "char", "offset", "codepoint", "graphemes",
		"charpattern", "nfdnormalize", "len", "codes" }
	local t = {}
	for _, k in R.ipairs(ORDER) do
		if values[k] ~= nil then t[k] = values[k] end
	end
	for k, v in R.pairs(utf8) do if t[k] == nil then t[k] = v end end
	return t
end)()
E.vector = vector
-- A traced value can be symbolic (a proxy: the trace has the text, not a
-- value). The engine would have a real string/number there, so these accept
-- the symbolic case instead of throwing "string expected, got userdata": a
-- detector that calls os.date("%d") through a decoded format string must not
-- crash on the runtime's own bookkeeping.
local function symbolic(v, want)
	return R.type(v) == "userdata" and want ~= "userdata"
end
E.os = {
	clock = K.scriptClock,
	time = function(t)
		if t ~= nil and (R.type(t) == "table" or symbolic(t, "table")) then return os.time() end
		return os.time(t)
	end,
	date = function(fmt, t)
		if symbolic(fmt, "string") or symbolic(t, "number") then
			return os.date(R.type(fmt) == "string" and fmt or "*t")
		end
		return os.date(fmt, t)
	end,
	difftime = function(a, b)
		if symbolic(a, "number") or symbolic(b, "number") then return 0 end
		return os.difftime(a, b)
	end,
}
E.debug = debug
E.buffer = (function()
	local b = {}
	-- exactly Roblox's buffer library (a newer local Luau has extra functions,
	-- and the obfuscator fingerprints library contents)
	local ROBLOX_BUFFER = {}
	for n in string.gmatch("copy,create,fill,fromstring,len,readbits,readf32,readf64,readi16,readi32,readi8,"
		.. "readstring,readu16,readu32,readu8,tostring,writebits,writef32,writef64,writei16,writei32,writei8,"
		.. "writestring,writeu16,writeu32,writeu8", "[^,]+") do ROBLOX_BUFFER[n] = true end
	for k, f in R.pairs(buffer) do
		if ROBLOX_BUFFER[k] then b[k] = f end
	end
	-- the obfuscator's tamper response scribbles single bytes (value & 255) over its
	-- bytecode buffer at random offsets and then spins forever. The legitimate
	-- decoder writes full 32-bit words sequentially, so small scattered writes
	-- are logged together with the bytes they overwrite. Once the pattern is
	-- certain, every logged write is undone and the thread running the routine
	-- is killed, leaving the bytecode intact for the rest of the script.
	local lastOff = -1
	local undo = {}
	for _, nm in { "writei32", "writeu32" } do
		local orig = buffer[nm]
		b[nm] = function(buf, off, v)
			if K.tamperCount > 0 and v >= 0 and v < 256 and off ~= lastOff + 4 and buffer.len(buf) > 4096 then
				-- the routine survived our error (caught by the script): keep it harmless
				R.error(TAMPER, 0)
			end
			if v >= 0 and v < 256 and off ~= lastOff + 4 and buffer.len(buf) > 4096 and off + 4 <= buffer.len(buf) then
				R.insert(undo, { buf, off, buffer.readu32(buf, off) })
				if #undo >= (CFG.tamper_limit or 64) then
					for i = #undo, 1, -1 do
						local u = undo[i]
						buffer.writeu32(u[1], u[2], u[3])
					end
					table.clear(undo)
					K.tamperCount += 1
					if not TRIGGER then noteTrigger() end
					if (CFG.oplog or CFG.inline_probe) and E.__OPDUMP then E.__OPDUMP() end
					R.error(TAMPER, 0)
				end
			elseif #undo > 0 and off == lastOff + 4 then
				table.clear(undo)
			end
			lastOff = off
			return orig(buf, off, v)
		end
	end
	if not CFG.dump_strings then return b end
	b.readstring = function(buf, off, len)
		local s = buffer.readstring(buf, off, len)
		R.insert(collected, s)
		return s
	end
	b.tostring = function(buf)
		local s = buffer.tostring(buf)
		R.insert(collected, s)
		return s
	end
	return b
end)()

for _, k in { "assert", "error", "next", "rawget", "rawset", "rawequal", "rawlen", "select", "setmetatable",
	"getmetatable", "unpack", "newproxy", "gcinfo", "_VERSION" } do
	E[k] = REAL_G[k]
end

-- Wrappers forward `...` untouched: the obfuscator calls them with missing or bad
-- arguments and compares the resulting errors with the real functions'.
E.type = function(...)
	local v = ...
	if isP(v) then
		local t = INFO[v].tname
		if t == "string" or t == "number" or t == "table" or t == "boolean" then return t end
		return "userdata"
	end
	return R.type(...)
end
E.typeof = function(...)
	local v = ...
	if v == E.game then return "DataModel" end
	if CFG.ptrace then R.print("[typeof]", isP(v) and (INFO[v].name or INFO[v].hint) or R.typeof(v)) end
	if isP(v) then
		local t = INFO[v].tname
		if t == "table" then return "table" end
		return t or "Instance"
	end
	if RANDOM_STATE and RANDOM_STATE[v] then return "Random" end
	local t = R.typeof(...)
	if t == "vector" then return "Vector3" end -- Vector3 is the native vector type
	return t
end
E.tostring = function(...)
	local v = ...
	if CFG.ptrace then R.print("[tostring]", isP(v) and (INFO[v].name or INFO[v].hint) or R.typeof(v)) end
	if isP(v) then
		local info = INFO[v]
		if info.tname == "EnumItem" then return "Enum." .. info.enumName .. "." .. info.props.Name end
		if info.tname == "Enum" then return info.enumName end
		if info.tname == "Enums" then return "Enums" end
		if REALV[v] ~= nil then return R.tostring(REALV[v]) end
		-- tostring(instance) is its Name
		if R.type(info.props.Name) == "string" and (info.className or opaqueType(v) == "Instance") then return info.props.Name end
		return exprP("tostring(" .. tok(v) .. ")", "string")
	end
	return R.tostring(...)
end
E.tonumber = function(...)
	local v = ...
	if isP(v) then return exprP("tonumber(" .. tok(v) .. ")", "number") end
	return R.tonumber(...)
end
-- next() called directly on a stand-in object: it behaves as an empty table
E.next = function(...)
	local t = ...
	if isP(t) then
		if R.select("#", ...) < 1 then R.error("missing argument #1 to 'next' (table expected)", 0) end
		return nil
	end
	return R.next(...)
end
E.pairs = function(...)
	local t = ...
	if isP(t) then return iterProxy(t, "pairs"), t, nil end
	local f, s0, c0 = R.pairs(...)
	if f == R.next then f = E.next end
	return f, s0, c0
end
E.ipairs = function(...)
	local t = ...
	if isP(t) then return iterProxy(t, "ipairs"), t, 0 end
	return R.ipairs(...)
end
-- The real pcall/xpcall: the obfuscator looks at the call stack from inside a
-- protected call (debug.info(3, "f") must be the xpcall it holds), so these
-- cannot be wrapped. Our stop signals may therefore be swallowed by a script
-- pcall; they are re-raised on the next opportunity instead (see STICKY).
E.pcall = R.pcall
E.ypcall = R.pcall -- Roblox's deprecated alias (same function)
E.xpcall = R.xpcall
-- the real getfenv: the script runs in a thread whose globals are ENV (see the
-- runner below), so getfenv(0)/getfenv() already return ENV. A Lua wrapper here
-- would add a stack frame on every VM call, which the obfuscator notices through the
-- position in its stack-overflow probe's error message.
-- getfenv(n>0): el entorno de un nivel superior es el del JUEGO, no el del
-- script. Un anti-tamper recorre getfenv(0..20) buscando `getgenv`: si el mock
-- devolviera el entorno del script en todos los niveles, lo detectaria.
E.getfenv = function(f)
	-- getfenv() sin argumentos = entorno del codigo que llama, y ese codigo es el
	-- script: tiene que ser ENV. (Antes se devolvia el entorno del runtime, asi
	-- que `getfenv().game` era nil y los obfuscadores morian al arrancar.)
	if f == nil then return ENV end
	if R.type(f) == "number" then
		-- getfenv(0) es el entorno del PROPIO script (con las APIs del executor,
		-- como en un executor real); los niveles por encima son el entorno del
		-- juego. Un anti-tamper recorre esos niveles buscando getgenv: ahi no esta.
		if f > 0 then return GAME_RENV_BUILD() end
		return ENV
	end
	return R.getfenv(f)
end
E.setfenv = function(x, env)
	if R.type(x) == "number" then
		return R.setfenv(x == 0 and 0 or x + 1, env)
	end
	-- a C function's environment cannot be changed; the obfuscator tests exactly this
	if CFUNCS[x] or isP(x) or (R.type(x) == "function" and debug.info(x, "s") == HARNESS_SRC0) then
		R.error("'setfenv' cannot change environment of given object", 0)
	end
	return R.setfenv(x, env)
end
E.print = function(...)
	emit({ text = "print(" .. fmtArgs(...) .. ")" })
end
E.warn = function(...)
	emit({ text = "warn(" .. fmtArgs(...) .. ")" })
end
-- Layered scripts loadstring further VM chunks. Big ones are reported to the
-- driver, which instruments them like the main script and passes the result
-- back in __CHUNKS for the next run (keyed by length and a cheap hash).
local NEWCHUNKS = {}
local function srcKey(src)
	local h = 0
	for i = 1, #src, 4096 do
		local bytes = { R.byte(src, i, math.min(i + 4095, #src)) }
		for _, b in bytes do h = (h * 31 + b) % 2147483648 end
	end
	return #src .. "_" .. h
end
-- Las primitivas por las que sale un payload decodificado. Envolver string.char
-- no basta (los VMs llaman a la libreria por referencia local), asi que tambien
-- se capturan rep/concat y el resultado de loadstring.
E.loadstring = function(src, chunkname)
	if isP(src) then
		return exprP("loadstring(" .. tok(src) .. ")", "function")
	end
	local patched = nil
	if R.type(src) == "string" and #src >= 4096 then
		local key = srcKey(src)
		patched = __CHUNKS and __CHUNKS[key]
		if not patched and not NEWCHUNKS[key] then
			NEWCHUNKS[key] = src
			R.insert(NEWCHUNKS, key)
		end
		-- spin watchdog (see E.__SPIN): a chunk the driver never saw (the run
		-- that would report it hung) gets its dispatch heads patched here
		if CFG.spin and not (patched and R.find(patched, "__SPIN.n", 1, true)) then
			patched = R.gsub(patched or src, "while true do [%w_, ]-=[%a_][%w_]*%[[%a_][%w_]*%];",
				"%0__SPIN.n=__SPIN.n+1;if __SPIN.n>=__SPIN.step then __SPIN.f()end;")
		end
	end
	if RECOVER ~= nil then
		recAdd(src, "loadstring")
		R.insert(RECOVER.loads, src)
	end
	local f, err = R.loadstring(patched or src, chunkname)
	if not f then return nil, err end
	R.setfenv(f, ENV)
	comment("loadstring() of " .. #src .. " bytes: " .. quote(R.sub(src, 1, 200)))
	return f
end
E.require = function(m)
	-- a path that is not in the game fails in Roblox; returning a truthy proxy
	-- instead lets a script walk into an environment it does not have (HoneyLUA
	-- probes require("@lune/fs") exactly to catch that)
	if R.type(m) == "string" then
		R.error("module not found: " .. R.tostring(m), 0)
	end
	return callP("require(" .. fmt(m) .. ")", "module")
end


-- task scheduling: run everything immediately, recording the body
local function spawnLike(label, fn, ...)
	if R.type(fn) == "function" then
		local args = table.pack(...)
		lastThread = nil
		local okc, tokf = R.pcall(captureFunction, fn, nil, args)
		if not okc then
			-- the budget ran out inside the new thread: keep what it recorded
			local fid = FUNCS[fn]
			if fid then
				local p = newP({ kind = "call", tname = "thread", hint = "thread" })
				local st = { call = label .. "(" .. fid .. ")", res = p }
				INFO[p].stmt = st
				R.insert(curBlock().lines, st)
			end
			R.error(tokf, 0)
		end
		local th = lastThread
		local p = callP(label .. "(" .. tokf .. (args.n > 0 and (", " .. fmtArgs(...)) or "") .. ")", "thread", "thread")
		if th then
			THREADP[th] = p
			return th
		end
		return p
	end
	return callP(label .. "(" .. fmtArgs(fn, ...) .. ")", "thread", "thread")
end
local GAPS = {}
K.GAP_SEEN = {}
local GAP_LEVEL = {}
K.PROBE_NAMES = { isrenderobj = 1, getspecialinfo = 1, package = 1 }
local function gapLevel(name)
	if R.type(name) ~= "string" then return 1 end
	local k = string.lower(name)
	-- un nombre "generado" (letras y digitos revueltos, largo, sin guiones) es
	-- una global que el propio script crea y lee (_G[name]); ninguna API real
	-- tiene esa pinta.
	-- (identificador mezclado: >=10 caracteres, con letras y digitos, sin
	-- guiones bajos ni simbolos - `aBcxyKpZHt2yog`, `eu4iROfVfImT`)
	local rand = #k >= 10 and #string.gsub(k, "%w", "") == 0
		and string.find(k, "%a") and string.find(k, "%d")
	if rand or K.PROBE_NAMES[k] or string.find(k, "readonly") or string.find(k, "iscclosure")
		or string.find(k, "islclosure") or string.find(k, "checkcaller")
		or string.find(k, "^is") or string.find(k, "loaded") or string.find(k, "^%u+_") then
		return 2
	end
	-- El resto: si el nombre no tiene pinta de API de executor/Roblox es una
	-- global del PROPIO script (print(hello), un estado suyo), que en Roblox
	-- tambien seria nil. Solo se marca "missing" lo que parece una funcion de
	-- entorno que el mock no da.
	for _, stem in R.ipairs({ "get", "set", "hook", "fire", "make", "write", "read", "load",
		"save", "dump", "script", "instance", "clip", "file", "folder", "gc", "debug", "http",
		"syn", "krnl", "cl", "de", "is", "upvalue", "proto", "const", "stack", "reg", "ident" }) do
		if R.sub(k, 1, #stem) == stem then
			return 1
		end
	end
	return 2
end

local GAP_ORDER = {}
local function gap(kind, name)
	if R.type(name) ~= "string" then name = R.tostring(name) end
	local key = kind .. " " .. name
	GAP_LEVEL[key] = GAP_LEVEL[key] or gapLevel(name)
	if K.GAP_SEEN[key] then
		GAPS[key] += 1
		return
	end
	K.GAP_SEEN[key] = true
	R.insert(GAP_ORDER, key)
	GAPS[key] = 1
	if CFG.gaptrace then R.print("[gap]", kind, name) end
end
E.__GAP = gap

local function doWait(label, t)
	emit({ text = label .. "(" .. (t ~= nil and fmt(t) or "") .. ")" })
	-- cada espera es una discontinuidad: el trazado no sabe que paso entre
	-- bastidores y un script real lo nota (tick() salta, los handlers corren)
	gap("timeline", "wait/" .. R.tostring(label))
	onWait()
	local elapsed = R.type(t) == "number" and math.max(0.03, t) or 0.03
	K.waitElapsed += math.min(elapsed, 3600)
	return elapsed, K.scriptClock()
end
-- Errors are raised exactly like luaL_typeerror in a C function would
-- (no position prefix); the obfuscator calls these with bad arguments on purpose.
local function typeName(n, ...)
	if R.select("#", ...) < n then return "no value" end
	return R.typeof((R.select(n, ...)))
end
local function argError(n, fname, expected, ...)
	R.error(R.fmt("invalid argument #%d to '%s' (%s expected, got %s)", n, fname, expected, typeName(n, ...)), 0)
end
local function checkRoutine(n, fname, ...)
	local v = R.select(n, ...)
	local t = R.type(v)
	if R.select("#", ...) < n or (t ~= "function" and t ~= "thread") then
		argError(n, fname, "function or thread", ...)
	end
	return v
end
local function checkNumber(n, fname, ...)
	local v = R.select(n, ...)
	if R.select("#", ...) >= n and v ~= nil and R.type(v) ~= "number" then
		if R.tonumber(v) then return R.tonumber(v) end
		argError(n, fname, "number", ...)
	end
	return v
end

local function scheduleLater(label, delayArg, due, fn, ...)
	if R.type(fn) == "thread" then
		-- resuming an existing thread later: record it and resume it at the end
		local th = fn
		local args = table.pack(...)
		R.insert(DEFERRED, { rec = { params = {}, block = { lines = {}, waits = {} } }, thread = th,
			args = args, n = args.n, due = due })
		emit({ text = label .. "(" .. (delayArg and (fmt(delayArg) .. ", ") or "") .. fmt(th) .. ")" })
		return th
	end
	local args = table.pack(...)
	lastThread = nil
	local tokf = captureFunction(fn, nil, args, due)
	local th = lastThread
	local p = callP(label .. "(" .. (delayArg ~= nil and (fmt(delayArg) .. ", ") or "") .. tokf
		.. (args.n > 0 and (", " .. fmtArgs(...)) or "") .. ")", "thread", "thread")
	if th then THREADP[th] = p; return th end
	return p
end

-- Functions the runtime itself schedules. `spawn` is traced (a script calling
-- it is part of the behaviour); these are not, because they never come from the
-- script and only add noise the output cannot explain.
SILENT_CALLS = R.setmetatable({}, { __mode = "k" })
E.task = {
	spawn = function(...)
		local fn = checkRoutine(1, "spawn", ...)
		-- internal scheduler threads (the watchdog, the run driver) must not
		-- leave a `task.spawn(function() end)` in the trace: that is the runtime,
		-- not the script
		if SILENT_CALLS[fn] then
			coroutine.resume(fn, R.select(2, ...))
			return fn
		end
		if R.type(fn) == "thread" then
			emit({ text = "task.spawn(" .. fmt(fn) .. ")" })
			coroutine.resume(fn, R.select(2, ...))
			return fn
		end
		return spawnLike("task.spawn", ...)
	end,
	defer = function(...)
		checkRoutine(1, "defer", ...)
		return scheduleLater("task.defer", nil, 0.5, ...)
	end,
	delay = function(...)
		local t = checkNumber(1, "delay", ...)
		checkRoutine(2, "delay", ...)
		return scheduleLater("task.delay", t or 0, 1 + (t or 0), R.select(2, ...))
	end,
	wait = function(...)
		local t = checkNumber(1, "wait", ...)
		return doWait("task.wait", t)
	end,
	cancel = function(...)
		local th = R.select(1, ...)
		if R.select("#", ...) < 1 or R.type(th) ~= "thread" then
			argError(1, "cancel", "thread", ...)
		end
		emit({ text = "task.cancel(" .. fmt(th) .. ")" })
		if coroutine.status(th) == "suspended" then coroutine.close(th) end
	end,
	synchronize = function() end,
	desynchronize = function() end,
}
E.wait = function(t) return doWait("wait", t) end
E.spawn = function(fn) return spawnLike("spawn", fn) end
E.delay = function(t, fn)
	return E.task.delay(t, fn)
end
E.tick = function() return K.scriptClock() + 1.7e9 end
E.time = K.scriptClock
E.elapsedTime = K.scriptClock
E.getgenv = function() return GENV end
installLegacyGlobals()
-- getrenv(): Roblox's own globals (libraries, game, datatypes), no executor
-- functions; one table, built on first use (Script42 reads getrenv().math.random)
do
	-- cachear rompe la recursion: getfenv(0) es un proxy que acaba consultando
	-- este ctx, asi que construirlo tirando de E seria recursivo
	GAME_RENV = nil
	GAME_RENV_BUILD = function()
		if GAME_RENV then return GAME_RENV end
		-- getrenv() es el entorno del JUEGO: el mismo que ve el script por
		-- getfenv(0). Los globals del executor solo existen ahi porque este
		-- runtime los inyecta en el mismo entorno (como un executor de verdad).
		-- getrenv(): el entorno del JUEGO. Un executor real NO mete sus funciones
		-- ahi (por eso los anti-tamper comparan getrenv() con getfenv(0): si son
		-- el mismo objeto, hay exploit). Es ENV sin los globals del executor.
		local src = ENV
		GAME_RENV = {}
		for k, v in R.pairs(src) do GAME_RENV[k] = v end
		-- el _G del juego no es el del executor (los checks comparan ambos)
		GAME_RENV._G = {}
		for n in string.gmatch(EXEC_APIS, "[^,]+") do GAME_RENV[n] = nil end
		return GAME_RENV
	end
	E.getrenv = GAME_RENV_BUILD
end
-- _G: en un executor es una tabla PROPIA (compartida con getgenv), distinta de
-- la del juego. Los anti-tamper comparan `_G ~= getrenv()._G`.
do
	local g = genvTable("_G")
	E._G = g
	E.getgenv = function() return GENV end
end
E.shared = genvTable("shared")
E.game = globalP("game")
INFO[E.game].className = "DataModel"
E.Game = E.game
E.workspace = globalP("workspace")
INFO[E.workspace].className = "Workspace"
E.Workspace = E.workspace
-- identity properties the obfuscator checks (game.Parent == nil, type(game.Name), ...)
INFO[E.game].nilParent = true
INFO[E.game].props.Name = CFG.place_name or "Game"
INFO[E.game].props.ClassName = "DataModel"
INFO[E.workspace].props.Name = "Workspace"
INFO[E.workspace].props.ClassName = "Workspace"
INFO[E.workspace].props.Parent = E.game
serviceCache.Workspace = E.workspace
GAMEP = E.game
WORKSPACEP = E.workspace
E.script = globalP("script")
INFO[E.script].className = "LocalScript"
E.plugin = nil

-- Roblox library globals are frozen tables of C functions, not userdata
local NS_CONSTANTS = { zero = 1, one = 1, xAxis = 1, yAxis = 1, zAxis = 1, identity = 1 }
K.NS_MEMBERS = {
	Vector3 = { "new", "zero", "one", "xAxis", "yAxis", "zAxis", "FromNormalId", "FromAxis", "fromNormalId", "fromAxis" },
	Vector2 = { "new", "zero", "one", "xAxis", "yAxis" },
	CFrame = { "new", "fromEulerAnglesXYZ", "fromEulerAnglesYXZ", "Angles", "fromOrientation", "fromAxisAngle",
		"fromMatrix", "lookAt", "lookAlong", "identity", "fromEulerAngles" },
	Color3 = { "new", "fromRGB", "fromHSV", "fromHex", "toHSV" },
	UDim2 = { "new", "fromScale", "fromOffset" },
	Font = { "new", "fromEnum", "fromName", "fromId" },
	DateTime = { "now", "fromUnixTimestamp", "fromUnixTimestampMillis", "fromUniversalTime", "fromLocalTime", "fromIsoDate" },
	BrickColor = { "new", "random", "palette", "White", "Gray", "DarkGray", "Black", "Red", "Yellow", "Green", "Blue" },
	SharedTable = { "new", "clone", "cloneAndFreeze", "increment", "isFrozen", "size", "update" },
}
local function nativeFn(label, f)
	f = tramp(f)
	CFUNCS[f] = true
	CNAME[f] = R.match(label, "([%w_]+)$")
	FNAME[f] = label
	return f
end
local function namespace(name, fields)
	local t = fields or {}
	for k, v in R.pairs(t) do
		if R.type(v) == "function" then nativeFn(name .. "." .. k, v) end
	end
	local function member(k)
		if NS_CONSTANTS[k] or R.match(k, "^%u") and name == "BrickColor" and k ~= "new" then
			local p = exprP(name .. "." .. k .. (NS_CONSTANTS[k] and "" or "()"), name)
			attachReal(p, name, k, not NS_CONSTANTS[k])
			return p
		end
		return nativeFn(name .. "." .. k, function(...)
			local args = table.pack(...)
			local p = exprP(name .. "." .. k .. "(" .. fmtArgs(...) .. ")", name)
			if CFG.ptrace then R.print("[ctor]", INFO[p].text) end
			INFO[p].ctor = { ns = name, fn = k, args = args }
			attachReal(p, name, k, true, ...)
			-- Roblox's named BrickColor constructor returns a BrickColor value,
			-- not an opaque Namespace call. Preserve the documented canonical
			-- name for this common palette entry so Name/typeof checks work.
			if name == "BrickColor" and k == "new" and args.n >= 1
				and R.type(args[1]) == "string" and args[1] == "Bright red" then
				INFO[p].props.Name = "Bright red"
				INFO[p].props.Number = 1004
			end
			return p
		end)
	end
	for _, k in K.NS_MEMBERS[name] or { "new" } do
		if R.rawget(t, k) == nil then t[k] = member(k) end
	end
	return table.freeze(t)
end
-- constructors that reject a call without arguments in Roblox: {arg type}
K.REQUIRED_ARG = {
	Path2DControlPoint = "UDim2", NumberSequenceKeypoint = "number", ColorSequenceKeypoint = "number",
	NumberSequence = "number", ColorSequence = "Color3", Ray = "Vector3", Region3 = "Vector3",
	PathWaypoint = "Vector3", Font = "string",
}
for name in K.DATATYPES do
	if name ~= "Vector3" then
		local fields = nil
		if K.REQUIRED_ARG[name] then
			local want = K.REQUIRED_ARG[name]
			fields = {
				new = function(...)
					if R.select("#", ...) < 1 or (...) == nil then
						R.error(R.fmt("invalid argument #1 to 'new' (%s expected, got %s)", want,
							R.select("#", ...) < 1 and "no value" or "nil"), 0)
					end
					local p = exprP(name .. ".new(" .. fmtArgs(...) .. ")", name)
					if CFG.ptrace then R.print("[ctor]", INFO[p].text) end
					INFO[p].ctor = { ns = name, fn = "new", args = table.pack(...) }
					attachReal(p, name, "new", true, ...)
					return p
				end,
			}
		end
		E[name] = namespace(name, fields)
	end
end
-- In Roblox, Vector3 *is* the native Luau vector type; the obfuscator checks this.
local function vec(x, y, z)
	-- Flush float32 denormal inputs without changing ordinary number arithmetic.
	-- Round first, as a value just below the normal boundary may round up to it.
	local b = buffer.create(4)
	local function component(value)
		buffer.writef32(b, 0, R.tonumber(value) or 0)
		local n = buffer.readf32(b, 0)
		if math.abs(n) < 1.1754943508222875e-38 then return 0 end
		return n
	end
	return vector.create(component(x), component(y), component(z))
end
E.Vector3 = namespace("Vector3", {
	new = function(x, y, z)
		if isP(x) or isP(y) or isP(z) then
			return exprP("Vector3.new(" .. fmtArgs(x, y, z) .. ")", "Vector3")
		end
		return vec(x, y, z)
	end,
	zero = vector.zero or vec(0, 0, 0),
	one = vector.one or vec(1, 1, 1),
	xAxis = vec(1, 0, 0),
	yAxis = vec(0, 1, 0),
	zAxis = vec(0, 0, 1),
})
E.Instance = namespace("Instance", {
	new = function(...)
		local className, parent = ...
		if R.type(className) ~= "string" then
			R.error(R.fmt("invalid argument #1 to 'new' (string expected, got %s)",
				R.select("#", ...) < 1 and "no value" or R.typeof(className)), 0)
		end
		local p
		if R.select("#", ...) >= 2 then
			p = callP("Instance.new(" .. fmtArgs(className, parent) .. ")", className)
		else
			p = callP("Instance.new(" .. fmt(className) .. ")", className)
		end
		local info = INFO[p]
		info.created = true
		info.className = className
		info.kids = {}
		info.props.Name = className
		info.props.ClassName = className
		if NATIVE then
			local ok, inst = R.pcall(REAL_G.Instance.new, className)
			if ok then
				if nativeClass(inst) then REALV[p] = inst else inst:Destroy() end
			end
		end
		if isP(parent) then setParent(p, parent) end
		return p
	end,
	fromExisting = function(obj)
		return callP("Instance.fromExisting(" .. fmt(obj) .. ")", "clone")
	end,
})

-- Random must actually work: the VM itself may draw numbers from it
RandomMT.__index = RandomMT
RandomMT.__metatable = "The metatable is locked"
RandomMT.__type = "Random"
do
-- Roblox's Random, bit-exact (verified against Studio): PCG32 XSH-RR with
-- stream increment 105, pcg32_srandom-style seeding. The 64-bit state is kept
-- as two 32-bit halves and multiplied in 16-bit limbs (exact in doubles).
local band, bor, bxor, lsh, rsh, rrot = bit32.band, bit32.bor, bit32.bxor, bit32.lshift, bit32.rshift, bit32.rrotate
local MUL = { 0x7F2D, 0x4C95, 0xF42D, 0x5851 } -- 6364136223846793005, low limb first
local function pcgStep(st)
	local h, l = st.h, st.l
	local a = { band(l, 0xFFFF), rsh(l, 16), band(h, 0xFFFF), rsh(h, 16) }
	local r0 = a[1] * MUL[1]
	local r1 = a[1] * MUL[2] + a[2] * MUL[1] + R.floor(r0 / 65536)
	local r2 = a[1] * MUL[3] + a[2] * MUL[2] + a[3] * MUL[1] + R.floor(r1 / 65536)
	local r3 = a[1] * MUL[4] + a[2] * MUL[3] + a[3] * MUL[2] + a[4] * MUL[1] + R.floor(r2 / 65536)
	local nl = (r0 % 65536) + (r1 % 65536) * 65536 + 105
	local carry = nl >= 4294967296 and 1 or 0
	st.l = nl % 4294967296
	st.h = ((r2 % 65536) + (r3 % 65536) * 65536 + carry) % 4294967296
end
local function nextWord(st)
	local h, l = st.h, st.l
	pcgStep(st)
	local xh = bxor(h, rsh(h, 18))
	local xl = bxor(l, bor(rsh(l, 18), lsh(h, 14)))
	return rrot(bor(rsh(xl, 27), lsh(xh, 5)), rsh(h, 27))
end
local function seedState(st, seed)
	local hi, lo = 0, 0
	if seed ~= seed then
		hi = 0x80000000 -- NaN converts to INT64_MIN
	elseif R.type(seed) == "number" and seed > -9007199254740992 and seed < 9007199254740992 then
		local v = R.floor(seed)
		local m = v < 0 and -v or v
		hi, lo = R.floor(m / 4294967296), m % 4294967296
		if v < 0 then -- two's complement
			lo = (4294967296 - lo) % 4294967296
			hi = (4294967295 - hi + (lo == 0 and 1 or 0)) % 4294967296
		end
	end
	st.h, st.l = 0, 0
	pcgStep(st)
	local nl = st.l + lo
	st.l = nl % 4294967296
	st.h = (st.h + hi + (nl >= 4294967296 and 1 or 0)) % 4294967296
	pcgStep(st)
end
local f32buf = buffer.create(4)
local function f32(x)
	buffer.writef32(f32buf, 0, x)
	return buffer.readf32(f32buf, 0)
end
-- Random objects are userdata like in Roblox: typeof "Random", tostring
-- "Random", locked metatable, == compares state, a fresh method closure per
-- index, and the engine's exact argument errors. (Error levels count the
-- trampoline: impl -> trampoline -> caller.)
local RSTATE = R.setmetatable({}, { __mode = "k" })
-- (w * range) >> 32 without losing bits
local function scaleWord(w, range)
	local a = R.floor(w / 65536) * range
	local b = (w % 65536) * range
	return R.floor((a + R.floor(b / 65536)) / 65536)
end
local function rtype(v)
	if RSTATE[v] then return "Random" end
	if isP(v) then return INFO[v].tname end
	return R.typeof(v)
end
local function numArg(v, i, fname)
	if v == nil then
		R.error(R.fmt("missing argument #%d%s (number expected)", i, fname and (" to '" .. fname .. "'") or ""), 5)
	end
	local n = R.tonumber(v)
	if R.type(v) ~= "number" and not (R.type(v) == "string" and n) then
		R.error(R.fmt("invalid argument #%d%s (number expected, got %s)", i, fname and (" to '" .. fname .. "'") or "", rtype(v)), 5)
	end
	return n
end
local RMETHODS = {}
local makeRandom
function RMETHODS.NextNumber(st, n, a, b)
	if n ~= 0 and n ~= 2 then R.error("Random:NextNumber requires 0 or 2 arguments", 4) end
	if n == 2 then a, b = numArg(a, 2), numArg(b, 3) end
	local lo = nextWord(st)
	local hi = nextWord(st)
	local u = hi * 2 ^ -32 + lo * 2 ^ -64
	if n == 0 then return u end
	if a > b then a, b = b, a end
	return a + (b - a) * u
end
function RMETHODS.NextInteger(st, n, a, b)
	a, b = numArg(a, 2), numArg(b, 3)
	a, b = R.floor(a), R.floor(b)
	if a > b then a, b = b, a end
	local range = b - a + 1
	if range <= 4294967294 then
		return a + scaleWord(nextWord(st), range)
	end
	-- wide ranges: exact high 64 bits of u64 * range (16-bit limbs)
	local lo = nextWord(st)
	local hi = nextWord(st)
	local x = { lo % 65536, R.floor(lo / 65536), hi % 65536, R.floor(hi / 65536) }
	local y, rr = {}, range % 18446744073709551616
	for i = 1, 4 do y[i] = rr % 65536; rr = R.floor(rr / 65536) end
	local limbs = {}
	for k = 1, 8 do limbs[k] = 0 end
	for i = 1, 4 do
		for j = 1, 4 do limbs[i + j - 1] += x[i] * y[j] end
	end
	for k = 1, 7 do
		limbs[k + 1] += R.floor(limbs[k] / 65536)
		limbs[k] %= 65536
	end
	return a + ((limbs[8] * 65536 + limbs[7]) * 65536 + limbs[6]) * 65536 + limbs[5]
end
function RMETHODS.NextUnitVector(st)
	local lo = nextWord(st)
	local hi = nextWord(st)
	local z = f32(f32(2 * f32(hi * 2 ^ -32)) - 1)
	local r = f32(math.sqrt(f32(1 - f32(z * z))))
	local th = f32(f32(2 * math.pi) * f32(lo * 2 ^ -32))
	return E.Vector3.new(f32(r * f32(math.cos(th))), f32(r * f32(math.sin(th))), z)
end
function RMETHODS.Shuffle(st, n, t)
	if R.type(t) ~= "table" then
		R.error(R.fmt("invalid argument #2 (table expected, got %s)", t == nil and "nil" or rtype(t)), 4)
	end
	if table.isfrozen(t) then R.error("attempt to modify a readonly table", 0) end
	for i = #t, 2, -1 do
		local j = 1 + scaleWord(nextWord(st), i)
		t[i], t[j] = t[j], t[i]
	end
end
function RMETHODS.Clone(st)
	return makeRandom({ h = st.h, l = st.l })
end
local R_INDEX, R_EQ, R_TOSTRING, R_NEWINDEX
R_INDEX = function(self, k)
	if R.type(k) ~= "string" then
		R.error(R.fmt("invalid argument #2 (string expected, got %s)", rtype(k)), 2)
	end
	local m = RMETHODS[k]
	if not m then R.error(k .. " is not a valid member of Random", 0) end
	local f = tramp(function(...)
		local nargs = R.select("#", ...)
		local obj = ...
		if nargs == 0 then R.error(R.fmt("missing argument #1 to '%s' (Random expected)", k), 3) end
		local st = RSTATE[obj]
		if not st then R.error(R.fmt("invalid argument #1 to '%s' (Random expected, got %s)", k, rtype(obj)), 3) end
		return m(st, nargs - 1, R.select(2, ...))
	end)
	CFUNCS[f] = true
	CNAME[f] = k
	return f
end
R_NEWINDEX = function(_, k) R.error(R.tostring(k) .. " is not a valid member of Random", 0) end
R_EQ = function(a, b)
	local x, y = RSTATE[a], RSTATE[b]
	return x ~= nil and y ~= nil and x.h == y.h and x.l == y.l
end
R_TOSTRING = function() return "Random" end
function makeRandom(st)
	local p = R.newproxy(true)
	local mt = R.getmetatable(p)
	mt.__index = R_INDEX
	mt.__newindex = R_NEWINDEX
	mt.__eq = R_EQ
	mt.__tostring = R_TOSTRING
	mt.__type = "Random"
	mt.__metatable = "The metatable is locked"
	RSTATE[p] = st
	return p
end
RANDOM_STATE = RSTATE
local function newRandom(...)
	local seed = ...
	if seed == nil then
		seed = R.floor(os.clock() * 1e6)
	else
		local n = R.tonumber(seed)
		if R.type(seed) ~= "number" and not (R.type(seed) == "string" and n) then
			R.error(R.fmt("invalid argument #1 to 'new' (number expected, got %s)", rtype(seed)), 3)
		end
		seed = n
	end
	local st = { h = 0, l = 0 }
	seedState(st, seed)
	return makeRandom(st)
end
E.Random = table.freeze({ new = nativeFn("Random.new", newRandom) })
if NATIVE and not CFG.fake_random then E.Random = REAL_G.Random end
if CFG.random_probe then
	local inner = E.Random
	E.Random = R.setmetatable({}, { __index = function(_, k) R.print("[Random.index]", R.tostring(k)); return inner[k] end,
		__iter = function() R.print("[Random.iter]"); return R.next, inner end })
end
end
-- Vector3 members on the native vector type. Roblox's engine gives vectors a
-- metatable with Magnitude, Unit, Dot, Cross, ...; stock luau.exe freezes an
-- x/y/z-only one, so bin/luau.exe is built by build_luau.py with it writable
-- (on a stock build this is skipped and `v:Dot(w)` fails). Messages and
-- behaviour match Studio: "Foo is not a valid member of Vector3", a fresh
-- [C] closure per method index, locked metatable, float32 results.
-- (X/Y/Z/x/y/z never get here: the VM reads them before the metatable.)
do
	local VMT = R.getmetatable(vector.create(0, 0, 0))
	if not NATIVE and R.type(VMT) == "table" and not table.isfrozen(VMT) then
		local vdot, vcross, vmag, vnorm, vlerp, vangle = vector.dot, vector.cross, vector.magnitude,
			vector.normalize, vector.lerp, vector.angle
		local fbuf = buffer.create(4)
		local function f32(x)
			buffer.writef32(fbuf, 0, x)
			return buffer.readf32(fbuf, 0)
		end
		local function vtype(v)
			if R.type(v) == "vector" then return "Vector3" end
			if v == nil then return "nil" end
			if isP(v) then return INFO[v].tname end
			return R.typeof(v)
		end
		local function isVec(v) return R.type(v) == "vector" end
		local function isVecP(v) return isP(v) and INFO[v].tname == "Vector3" end
		-- method k: arity check + impl(self, n, ...); errors are raised at
		-- level 5 (check -> method -> impl -> trampoline -> caller)
		local function vecArg(v, i, n)
			if isVec(v) then return v end
			if i > n then R.error(R.fmt("missing argument #%d (Vector3 expected)", i), 5) end
			R.error(R.fmt("invalid argument #%d (Vector3 expected, got %s)", i, vtype(v)), 5)
		end
		local function numArg(v, i, n)
			local x = R.tonumber(v)
			if R.type(v) == "number" or (R.type(v) == "string" and x) then return x end
			if i > n then R.error(R.fmt("missing argument #%d (number expected)", i), 5) end
			R.error(R.fmt("invalid argument #%d (number expected, got %s)", i, vtype(v)), 5)
		end
		local function fuzzy(a, n, b, eps)
			b = vecArg(b, 2, n)
			eps = R.type(eps) == "number" and eps or 1e-5
			for _, c in { "x", "y", "z" } do
				local x, y = a[c], b[c]
				local m = math.max(1, math.abs(x), math.abs(y))
				if not (math.abs(x - y) <= eps * m) then return false end
			end
			return true
		end
		local function minmax(f)
			return function(a, n, ...)
				local args = { ... }
				if n < 2 then vecArg(nil, 2, n) end
				for i = 1, n - 1 do vecArg(args[i], i + 1, n) end
				return f(a, ...)
			end
		end
		local VMETHODS = {
			Dot = function(a, n, b) return vdot(a, vecArg(b, 2, n)) end,
			Cross = function(a, n, b) return vcross(a, vecArg(b, 2, n)) end,
			Lerp = function(a, n, b, t) return vlerp(a, vecArg(b, 2, n), numArg(t, 3, n)) end,
			FuzzyEq = fuzzy,
			Angle = function(a, n, b, axis)
				b = vecArg(b, 2, n)
				if axis ~= nil then return f32(vangle(a, b, vecArg(axis, 3, n))) end
				return f32(vangle(a, b))
			end,
			Abs = function(a) return vector.abs(a) end,
			Floor = function(a) return vector.floor(a) end,
			Ceil = function(a) return vector.ceil(a) end,
			Sign = function(a) return vector.sign(a) end,
			Max = minmax(vector.max),
			Min = minmax(vector.min),
		}
		VMETHODS.lerp = VMETHODS.Lerp
		VMETHODS.isClose = fuzzy
		local VPROPS = {
			Magnitude = vmag, magnitude = vmag, Unit = vnorm, unit = vnorm,
			X = function(v) return v.x end, Y = function(v) return v.y end, Z = function(v) return v.z end,
		}
		VPROPS.x, VPROPS.y, VPROPS.z = VPROPS.X, VPROPS.Y, VPROPS.Z
		VMT.__index = function(self, k)
			if R.type(k) ~= "string" then
				R.error(R.fmt("invalid argument #2 (string expected, got %s)", vtype(k)), 2)
			end
			local prop = VPROPS[k]
			if prop then return prop(self) end
			local m = VMETHODS[k]
			if not m then R.error(k .. " is not a valid member of Vector3", 0) end
			local f = tramp(function(...)
				local n = R.select("#", ...)
				local obj = ...
				if not isVec(obj) then
					if n == 0 then R.error(R.fmt("missing argument #1 to '%s' (Vector3 expected)", k), 3) end
					R.error(R.fmt("invalid argument #1 to '%s' (Vector3 expected, got %s)", k, vtype(obj)), 3)
				end
				-- a symbolic Vector3 argument: let the proxy build the call's expression
				for i = 2, n do
					if isVecP((R.select(i, ...))) then
						local sp = exprP(fmt(obj), "Vector3")
						return sp[k](sp, R.select(2, ...))
					end
				end
				return m(obj, n, R.select(2, ...))
			end)
			CFUNCS[f] = true
			CNAME[f] = k
			return f
		end
		VMT.__newindex = function(_, k)
			if VPROPS[k] then R.error(R.tostring(k) .. " cannot be assigned to", 0) end
			R.error(R.tostring(k) .. " is not a valid member of Vector3", 0)
		end
		VMT.__metatable = "The metatable is locked"
		table.freeze(VMT)
	end
end
E.Enum = newP({ kind = "name", name = "Enum", tname = "Enums" })
enumRoot = E.Enum

---------------------------------------------------------------------------
-- executor API + anti-tamper camouflage
-- the obfuscator probes the environment (identifyexecutor, iscclosure(print), ...)
-- and silently spins forever when something looks off, so every function we
-- hand out must look like a native C function.
---------------------------------------------------------------------------
local function markC(tbl, seen)
	seen = seen or {}
	if seen[tbl] then return end
	seen[tbl] = true
	for k, v in R.pairs(tbl) do
		if R.type(v) == "function" then
			CFUNCS[v] = true
			if CNAME[v] == nil and R.type(k) == "string" then CNAME[v] = k end
		elseif R.type(v) == "table" and v ~= ENV then
			markC(v, seen)
		end
	end
end
local function isC(f)
	if CFUNCS[f] then return true end
	return R.type(f) == "function" and debug.info(f, "s") == "[C]"
end

local EXECUTOR = CFG.executor or "Wave"
E.identifyexecutor = function()
	comment("identifyexecutor() -> " .. quote(EXECUTOR))
	return EXECUTOR, "1.0.0"
end
E.getexecutorname = function(...) return E.identifyexecutor(...) end
E.iscclosure = function(f)
	if CFG.trace or CFG.ptrace then R.print("[iscclosure]", f, isC(f)) end
	if isP(f) then return true end
	return isC(f)
end
E.islclosure = function(f)
	if CFG.trace or CFG.ptrace then R.print("[islclosure]", f, isC(f)) end
	if isP(f) then return false end
	return R.type(f) == "function" and not isC(f)
end
E.isexecutorclosure = function(f) return false end
E.checkclosure = function(...) return E.isexecutorclosure(...) end
E.newcclosure = function(f)
	CFUNCS[f] = true
	return f
end
E.newlclosure = function(f) return f end
E.clonefunction = function(f) return f end
E.checkcaller = function() return true end
-- hook checks (a truthy stand-in would make scripts run their anti-tamper loop)
-- but true for a function the script hooked itself (Script42 hooks print, checks)
do
	local hooked = R.setmetatable({}, { __mode = "k" })
	E.isfunctionhooked = function(f) return hooked[f] == true end
	E.restorefunction = function(f) hooked[f] = nil end
	E.hookfunction = function(target, repl)
		emit({ text = "hookfunction(" .. fmt(target) .. ", " .. fmt(repl) .. ")" })
		if R.type(target) == "function" then hooked[target] = true end
		return target
	end
end
E.ishooked = function(...) return E.isfunctionhooked(...) end
E.replaceclosure = function(...) return E.hookfunction(...) end
E.hookmetamethod = function(obj, method, repl)
	emit({ text = "hookmetamethod(" .. fmt(obj) .. ", " .. fmt(method) .. ", " .. fmt(repl) .. ")" })
	return function(...) return nil end
end
E.getnamecallmethod = function() return "FireServer" end
E.setreadonly = function() end
E.makewritable = function() end
-- setraw (Synapse): escribir una clave saltandose la metatabla, igual que
-- rawset; lo usan los scripts para "desmarcar" su propio entorno
E.setraw = function(t, k, v)
	if R.type(t) ~= "table" then
		R.error("invalid argument #1 to 'setraw' (table expected, got " .. R.typeof(t) .. ")", 2)
	end
	R.rawset(t, k, v)
	return t
end
E.getraw = function(t, k) return R.rawget(t, k) end
E.makereadonly = function() end
E.isreadonly = function(t) return table.isfrozen(t) end
E.setclipboard = function(s) emit({ text = "setclipboard(" .. fmt(s) .. ")" }) end
E.toclipboard = function(...) return E.setclipboard(...) end
E.fireproximityprompt = function(...) emit({ text = "fireproximityprompt(" .. fmtArgs(...) .. ")" }) end
E.firetouchinterest = function(...) emit({ text = "firetouchinterest(" .. fmtArgs(...) .. ")" }) end
E.fireclickdetector = function(...) emit({ text = "fireclickdetector(" .. fmtArgs(...) .. ")" }) end
E.isfile = function(p) comment("isfile(" .. fmt(p) .. ") -> false"); return false end
E.isfolder = function(p) comment("isfolder(" .. fmt(p) .. ") -> false"); return false end
E.readfile = function(p) return callP("readfile(" .. fmt(p) .. ")", "contents", "string") end
E.writefile = function(p, c) emit({ text = "writefile(" .. fmt(p) .. ", " .. fmt(c) .. ")" }) end
E.appendfile = function(p, c) emit({ text = "appendfile(" .. fmt(p) .. ", " .. fmt(c) .. ")" }) end
E.makefolder = function(p) emit({ text = "makefolder(" .. fmt(p) .. ")" }) end
E.delfile = function(p) emit({ text = "delfile(" .. fmt(p) .. ")" }) end
E.listfiles = function(p) return {} end
E.delfolder = function(p) emit({ text = "delfolder(" .. fmt(p) .. ")" }) end
E.getconnections = function(sig) return {} end
E.gethui = function() return callP("gethui()", "hui") end
E.cloneref = function(x) return x end
E.compareinstances = function(a, b) return a == b end
E.getcustomasset = function(p) return "rbxasset://" .. R.tostring(p) end
---------------------------------------------------------------------------
-- Resto de la superficie de executor que los obfuscadores sondean. Roblox no
-- la tiene: la ponen Synapse/Krnl/Fluxus. Si el script la ve a nil, concluye
-- "no estoy en un executor" y cambia de rama (o aborta), asi que existe con la
-- firma y el tipo que devuelve de verdad.
---------------------------------------------------------------------------
-- el objeto plugin (solo existe en plugins de Studio): proxy sin emitir una
-- sentencia, que en la traza saldria como un `plugin` suelto e invalido
E.plugin = newP({ kind = "name", tname = "Instance", hint = "plugin" })
E.Enums = E.Enum
E.load = function(chunk, name)
	if R.type(chunk) == "function" then return chunk end
	return R.loadstring(R.tostring(chunk), name)
end
E.loadfile = function(path) return callP("loadfile(" .. fmt(path) .. ")", "chunk", "function") end
E.dofile = function(path)
	local ok, res = R.pcall(E.loadfile(path))
	if ok and R.type(res) == "function" then return res() end
	return callP("dofile(" .. fmt(path) .. ")", "result", "nil")
end
E.make_writeable = E.makewritable
E.writeable = E.makewritable
E.http_get = function(url) return callP("http_get(" .. fmt(url) .. ")", "body", "string") end
E.httpget = E.http_get
E.crypt = { base64encode = function(s) return callP("syn.crypt.base64encode", "b64", "string") end,
	base64decode = function(s) return callP("syn.crypt.base64decode", "data", "string") end,
	hash = function(s, algo) return callP("crypt.hash", "hash", "string") end }
E.syn = {
	request = function(...) return E.request(...) end,
	protect_gui = function(g) return g end,
	queue_on_teleport = function(s) return E.queue_on_teleport(s) end,
	crypt = {
		base64encode = function(s) return callP("syn.crypt.base64encode", "b64", "string") end,
		base64decode = function(s) return callP("syn.crypt.base64decode", "data", "string") end,
		hash = function(s, algo) return E.crypt.hash(s, algo) end,
	},
}
E.syn.protectgui = E.syn.protect_gui
E.protectgui = E.syn.protect_gui
E.sethiddenproperty = function(inst, prop, v) return true end
E.gethiddenproperty = function(inst, prop) return nil, false end
E.setsimulationradius = function(a, b) emit({ text = "setsimulationradius(" .. fmtArgs(a, b) .. ")" }) end
E.decompile = function(script) return callP("decompile(" .. fmt(script) .. ")", "source", "string") end
E.getscriptbytecode = function(script) return callP("getscriptbytecode(" .. fmt(script) .. ")", "bytecode", "string") end
E.getscripthash = function(script) return callP("getscripthash(" .. fmt(script) .. ")", "hash", "string") end
E.getfunctionhash = function(f) return callP("getfunctionhash(" .. fmt(f) .. ")", "hash", "string") end
E.saveinstance = function(opts) emit({ text = "saveinstance(" .. fmt(opts) .. ")" }) end
E.getprops = function(inst) return R.type(inst) == "table" and inst or {} end
E.getcallbackvalue = function(inst, prop) return callP("getcallbackvalue", "callback", "function") end
E.setcallbackvalue = function(inst, prop, f) emit({ text = "setcallbackvalue(" .. fmt(inst) .. ", " .. fmt(prop) .. ", " .. fmt(f) .. ")" }) end
E.getrenderproperty = function(inst, prop) return nil end
E.setrenderproperty = function(inst, prop, v) emit({ text = "setrenderproperty(" .. fmt(inst) .. ", " .. fmt(prop) .. ")" }) end
E.getspecialinfo = function(inst) return callP("getspecialinfo", "info", "table") end
E.isrenderobj = function(v) return false end
-- reflection de funciones (Synapse): las mismas cuatro que debug.*
E.getupvalues = function(f) return E.debug.getupvalues(f) end
E.getupvalue = function(f, n) return E.debug.getupvalue(f, n) end
E.setupvalue = function(f, n, v) return E.debug.setupvalue(f, n, v) end
E.getconstants = function(f) return E.debug.getconstants(f) end
E.getconstant = function(f, n) return E.debug.getconstant(f, n) end
E.getproto = function(f, n, active) return E.debug.getproto(f, n, active) end
E.getprotos = function(f) return E.debug.getprotos(f) end
E.getstack = function(lvl, idx) return E.debug.getstack(lvl, idx) end
E.setstack = function(...) return E.debug.setstack(...) end
E.gettenv = function(script) return ENV end
E.getreg = function() return REGISTRY or {} end

E.queue_on_teleport = function(s) emit({ text = "queue_on_teleport(" .. fmt(s) .. ")" }) end
E.queueonteleport = function(...) return E.queue_on_teleport(...) end
local function httpRequest(label)
	return function(...)
		local opts = ...
		-- a C function: bad arguments raise a typed error (Script42 calls request()
		-- 197 coroutines deep and checks the message for "C stack overflow")
		if R.type(opts) ~= "table" then
			argError(1, R.match(label, "([%w_]+)$"), "table", ...)
		end
		if R.type(opts.Url) == "string" then remember(urls, opts.Url) end
		return callP(label .. "(" .. fmt(opts) .. ")", "response", "table")
	end
end
E.request = httpRequest("request")
E.http_request = httpRequest("http_request")
E.http = { request = httpRequest("http.request") }
E.getrawmetatable = function(x)
	if GENVNAME[x] then return nil end
	if isP(x) then
		return { __index = function() end, __newindex = function() end, __namecall = function() end }
	end
	return R.getmetatable(x)
end
E.setrawmetatable = function(x, mt) return x end
E.getgc = function() return {} end
E.getreg = function() return {} end
E.getloadedmodules = function() return {} end
E.getrunningscripts = function() return {} end
E.getscripts = function() return {} end
E.getinstances = function() return {} end
E.getnilinstances = function() return {} end
E.getscriptclosure = function() return function() end end
E.getsenv = function() return {} end
E.getcallingscript = function() return E.script end
-- Thread identity is real state, not a constant: an executor runs at 8, and a
-- script can drop to 0 to ask the engine a question it is not cleared for. The
-- engine answers those with a "RobloxScript" error, and anti-tamper checks do
-- exactly that round trip.
CHAIN.identity = CHAIN.identity or 8
E.getthreadidentity = function() return CHAIN.identity end
E.getidentity = function(...) return E.getthreadidentity(...) end
E.getthreadcontext = function(...) return E.getthreadidentity(...) end
E.setthreadidentity = function(n)
	local prev = CHAIN.identity
	CHAIN.identity = R.tonumber(n) or prev
	return prev
end
E.setidentity = function() end
E.lz4compress = function(s) return s end
E.lz4decompress = function(s) return s end
-- (keep the real hash: this table used to be rebuilt here without it, which
-- silently replaced it with an identity function)
E.crypt.base64encode = E.crypt.base64encode or function(s) return s end
E.crypt.base64decode = E.crypt.base64decode or function(s) return s end
E.base64_encode = E.crypt.base64encode
E.base64_decode = E.crypt.base64decode
E.Drawing = { new = function(kind) return callP("Drawing.new(" .. fmt(kind) .. ")", R.type(kind) == "string" and kind or "drawing") end }
E.isrbxactive = function() return true end
E.isgameactive = function(...) return E.isrbxactive(...) end

-- debug.info must not reveal our Lua wrappers
local realInfo = debug.info
local HARNESS_SRC = realInfo(1, "s")
local fakeDebug = {}
for k, v in R.pairs(debug) do fakeDebug[k] = v end

local function isHarness(f)
	return R.type(f) == "function" and realInfo(f, "s") == HARNESS_SRC
end

-- The stack as the script would see it in Roblox: every run of harness frames
-- (plus the C functions they call) collapses into the one public function the
-- script actually called, which then looks like a C function.
local function visibleStack(th, from)
	local frames = {}
	local lvl = from
	while true do
		local f
		if th then f = realInfo(th, lvl, "f") else f = realInfo(lvl, "f") end
		if f == nil then
			-- level exists but has no function? stop when the level is out of range
			local src
			if th then src = realInfo(th, lvl, "s") else src = realInfo(lvl, "s") end
			if src == nil then break end
		end
		R.insert(frames, { f = f, lvl = lvl })
		lvl += 1
	end
	local out = {}
	local i = 1
	while i <= #frames do
		local fr = frames[i]
		local harness = isHarness(fr.f)
		if not harness and realInfo(fr.f or print, "s") == "[C]" then
			-- a C function called from harness code is an implementation detail
			local j = i
			while j <= #frames and not isHarness(frames[j].f) and realInfo(frames[j].f or print, "s") == "[C]" do
				j += 1
			end
			if j <= #frames and isHarness(frames[j].f) then
				i = j
				harness = true
				fr = frames[i]
			end
		end
		if harness then
			-- skip to the outermost harness frame of this run
			while i + 1 <= #frames and isHarness(frames[i + 1].f) do
				i += 1
			end
			R.insert(out, { f = frames[i].f, fake = true, lvl = frames[i].lvl })
		else
			R.insert(out, { f = fr.f, lvl = fr.lvl })
		end
		i += 1
	end
	return out
end

local function fakeFields(f, opts)
	local out = {}
	for ch in string.gmatch(opts, ".") do
		if ch == "s" then R.insert(out, "[C]")
		elseif ch == "l" then R.insert(out, -1)
		elseif ch == "n" then R.insert(out, CNAME[f] or "")
		elseif ch == "a" then
			if f == fakeDebug.traceback then R.insert(out, 2); R.insert(out, false)
			else R.insert(out, 0); R.insert(out, true) end
		elseif ch == "f" then R.insert(out, f) end
	end
	return R.unpack(out)
end

local info0
fakeDebug.info = function(a, b, c)
	-- Mismas comprobaciones de argumentos que el debug.info real de Luau
	-- (medidas en el binario): sin nivel valido o sin formato, error tipado.
	if a == nil or (R.type(a) ~= "function" and R.type(a) ~= "number" and R.type(a) ~= "thread") then
		R.error("invalid argument #1 to 'info' (function or level expected)", 2)
	end
	if b == nil then
		if R.select("#", b, c) == 0 and c == nil then
			R.error("missing argument #2 to 'info' (string expected)", 2)
		end
		R.error("invalid argument #2 to 'info' (string expected, got nil)", 2)
	end
	if R.type(b) ~= "string" then
		R.error("invalid argument #2 to 'info' (string expected, got " .. R.typeof(b) .. ")", 2)
	end
	if CFG.ptrace then
		local r = table.pack(info0(a, b, c, 1))
		local t = {}
		for i = 1, r.n do t[i] = R.tostring(r[i]) end
		R.print("[debug.info]", R.type(a) == "function" and (CNAME[a] or FNAME[a] or R.tostring(a)) or R.tostring(a), b, c, "->", R.concat(t, ", ", 1, r.n))
		return R.unpack(r, 1, r.n)
	end
	return info0(a, b, c, 1)
end
CFUNCS[fakeDebug.info] = true
CNAME[fakeDebug.info] = "info"
function info0(a, b, c, extra)
	if R.type(a) == "function" then
		if CFUNCS[a] or isHarness(a) then return fakeFields(a, b) end
		return realInfo(a, b)
	end
	local th, level, opts = nil, a, b
	if R.type(a) == "thread" then th, level, opts = a, b, c end
	if R.type(level) ~= "number" then
		if CFG.debug_stack and isP(a) then R.print("[debug.info on proxy]", INFO[a].kind, INFO[a].key, INFO[a].hint) end
		return realInfo(a, b, c)
	end
	-- level 1 is our caller: real level 2 from here (or 1 for another thread)
	local stack = visibleStack(th, th and 0 or 3 + (extra or 0))
	local fr = stack[th and level + 1 or level]
	if CFG.debug_stack then
		local parts = {}
		for i, x in stack do
			parts[i] = (x.fake and "*" or "") .. R.tostring(CNAME[x.f] or x.f or "<none>") .. "@" .. R.tostring(realInfo(x.f or print, "s"))
			if i > 6 then break end
		end
		local raw = {}
		for l = 2, 9 do
			local f = realInfo(l, "f")
			raw[#raw + 1] = R.tostring(CNAME[f] or f or "<none>") .. "@" .. R.tostring(realInfo(l, "s") or "<none>")
		end
		R.print("[stack] level", level, opts, "->", R.concat(parts, " | "), "\n   raw:", R.concat(raw, " | "))
	end
	if level == 0 and not th then
		return fakeFields(fakeDebug.info, opts)
	end
	if not fr then return nil end
	if fr.fake then
		-- A harness frame has no corresponding Lua frame in Roblox. Expose it
		-- only as a C-call boundary when it is the active caller (level 1);
		-- beyond that boundary the script's stack has ended.
		if level > 1 then return nil end
		return fakeFields(fr.f, opts)
	end
	if th then return realInfo(th, fr.lvl, opts) end
	-- fr.lvl was counted from inside visibleStack, one frame deeper than here
	return realInfo(fr.lvl - 1, opts)
end

fakeDebug.traceback = function(message, level)
	local tb = debug.traceback(message, level)
	if R.type(tb) ~= "string" then return tb end
	local keep = {}
	for line in string.gmatch(tb, "[^\n]+") do
		if not R.find(line, HARNESS_SRC, 1, true) then R.insert(keep, line) end
	end
	return R.concat(keep, "\n")
end
-- functions every Roblox script sees in debug (not in the stand-alone Luau)
do
	local memcat = "Default"
	if fakeDebug.profilebegin == nil then fakeDebug.profilebegin = function(label)
		if R.type(label) ~= "string" then R.error("invalid argument #1 to 'profilebegin' (string expected, got " .. R.typeof(label) .. ")", 2) end
	end end
	if fakeDebug.profileend == nil then fakeDebug.profileend = function() end end
	if fakeDebug.setmemorycategory == nil then fakeDebug.setmemorycategory = function(tag)
		if R.type(tag) ~= "string" then R.error("invalid argument #1 to 'setmemorycategory' (string expected, got " .. R.typeof(tag) .. ")", 2) end
		local old = memcat
		memcat = tag
		return old
	end end
	if fakeDebug.resetmemorycategory == nil then fakeDebug.resetmemorycategory = function() memcat = "Default" end end
	if fakeDebug.getmemorycategory == nil then fakeDebug.getmemorycategory = function() return memcat end end
end
-- Lo que un executor anade a `debug` (Synapse, Krnl, Fluxus lo exponen asi) y
-- que los obfuscadores usan en sus comprobaciones de integridad: Hercules
-- recorre esta tabla y aborta con "Debug library incomplete" en cuanto falta
-- una clave. Las funciones que no se pueden responder de verdad devuelven nil
-- (como en Roblox cuando el nivel o el indice no existe), nunca error.
do
	local function anyArg(...) return ... end
	-- debug.getinfo (Synapse/Lua 5.1): SI se puede llamar sin formato y
	-- devuelve una tabla, al contrario que debug.info. Hercules lo llama asi.
	if fakeDebug.getinfo == nil then fakeDebug.getinfo = function(f, what)
		local opts = R.type(what) == "string" and what or "slnuf"
		local info = fakeDebug.info(f, opts)
		if R.type(info) ~= "table" then
			info = { source = "[C]", short_src = "[C]", currentline = -1, linedefined = -1,
				lastlinedefined = -1, what = "C", name = nil, nups = 0, nparams = 0,
				isvararg = true, func = f }
			return info
		end
		return info
	end end
	if fakeDebug.getupvalue == nil then fakeDebug.getupvalue = function(f, n) return nil end end
	if fakeDebug.setupvalue == nil then fakeDebug.setupvalue = function(f, n, v) return f end end
	if fakeDebug.getupvalues == nil then fakeDebug.getupvalues = function(f) return {} end end
	if fakeDebug.setupvalues == nil then fakeDebug.setupvalues = function(f, t) return f end end
	if fakeDebug.getlocal == nil then fakeDebug.getlocal = function(...) return nil end end
	if fakeDebug.setlocal == nil then fakeDebug.setlocal = function(...) return nil end end
	if fakeDebug.getconstants == nil then fakeDebug.getconstants = function(f) return {} end end
	if fakeDebug.getconstant == nil then fakeDebug.getconstant = function(f, n) return nil end end
	if fakeDebug.getproto == nil then fakeDebug.getproto = function(f, n, active) return {} end end
	if fakeDebug.getprotos == nil then fakeDebug.getprotos = function(f) return {} end end
	if fakeDebug.getstack == nil then fakeDebug.getstack = function(lvl, idx) return nil end end
	if fakeDebug.setstack == nil then fakeDebug.setstack = function(...) return nil end end
	if fakeDebug.upvalueid == nil then fakeDebug.upvalueid = function(f, n) return nil end end
	if fakeDebug.upvaluejoin == nil then fakeDebug.upvaluejoin = function(...) return nil end end
	if fakeDebug.gethook == nil then fakeDebug.gethook = function(...) return nil, "" end end
	if fakeDebug.sethook == nil then fakeDebug.sethook = function(...) return nil end end
	if fakeDebug.isvalidlevel == nil then fakeDebug.isvalidlevel = function(lvl) return R.type(lvl) == "number" end end
	if fakeDebug.getthreadid == nil then fakeDebug.getthreadid = function(th) return 1 end end
	if fakeDebug.getgcstats == nil then fakeDebug.getgcstats = function() return { mem = 0.5, cpu = 0.01 } end end
	if fakeDebug.getmemorystats == nil then fakeDebug.getmemorystats = function() return { mem = 0.5 } end end
	if fakeDebug.getregistry == nil then fakeDebug.getregistry = function() return REGISTRY or {} end end
	if fakeDebug.getmetatable == nil then fakeDebug.getmetatable = function(v) return R.getmetatable(v) end end
	if fakeDebug.setmetatable == nil then fakeDebug.setmetatable = function(v, mt) return R.setmetatable(v, mt) end end
	if fakeDebug.getfenv == nil then fakeDebug.getfenv = function(f) return R.getfenv(f) end end
	if fakeDebug.setfenv == nil then fakeDebug.setfenv = function(f, t) return R.setfenv(f, t) end end
	if fakeDebug.dumpcodesize == nil then fakeDebug.dumpcodesize = function() end end
end
-- globals estandar de Roblox que faltaban: collectgarbage y gcinfo
if E.collectgarbage == nil then
	local gcRunning = true
	E.collectgarbage = function(opt, arg)
		local o = opt or "collect"
		if R.type(o) ~= "string" then
			R.error("invalid argument #1 to 'collectgarbage' (string expected, got " .. R.typeof(o) .. ")", 2)
		end
		if o == "count" then return 812.5 + (stmtCount % 97) * 3.25, 0 end
		if o == "collect" then return 0 end
		if o == "step" then return true end
		if o == "stop" then gcRunning = false; return 0 end
		if o == "restart" then gcRunning = true; return 0 end
		if o == "isrunning" then return gcRunning end
		if o == "setpause" or o == "setstepmul" then return 200 end
		if o == "incremental" then return "generational" end
		if o == "generational" then return "incremental" end
		if o == "stats" then return { count = 812.5, bytes = 832000, pause = 200, stepmul = 200 } end
		R.error("invalid option '" .. o .. "' to 'collectgarbage'", 2)
	end
	E.gcinfo = function() return math.floor(812.5 + (stmtCount % 97) * 3.25) end
end
-- Observacion de huecos en las tablas de libreria, sin cambiar lo que
-- devuelven. Un obfuscador que pide `debug.info` y recibe nil aborta con un
-- error generico; con esto el runtime anota exactamente que clave falto.
-- En Roblox `debug` es una tabla readonly: escribir en ella lanza
-- "attempt to modify a readonly table". Esa es justo la comprobacion de
-- integridad de Hercules (intenta escribir en package.debug y, si el write
-- cuela, aborta con "Package.debug modified"). Se congela igual que Roblox.
if R.type(table.freeze) == "function" then
	R.pcall(table.freeze, fakeDebug)
end
E.debug = (function()
	if not CFG.gaptrace then return fakeDebug end
	local named = {}
	for k, v in R.pairs(fakeDebug) do named[k] = v end
	return R.setmetatable({}, {
		__index = function(_, k)
			local v = named[k]
			if v == nil then
				gap("debug", k)
				return nil
			end
			if CFG.gaplog then R.print("[gap-ok] debug." .. R.tostring(k)) end
			return v
		end,
	})
end)()

E.getmetatable = function(...)
	if GENVNAME[(...)] then return nil end
	return R.getmetatable(...)
end
CFUNCS[E.getmetatable] = true
CNAME[E.getmetatable] = "getmetatable"

if CFG.oplog then
	local ring, pos, N = {}, 0, CFG.oplog
	E.__OPLOG = function(loop, op, pc)
		pos += 1
		ring[pos % N] = loop .. " op=" .. op .. " pc=" .. pc
	end
	E.__SEEN = {}
	do
		local co = {}
		for k, f in R.pairs(coroutine) do
			co[k] = function(...)
				local res = table.pack(f(...))
				local a = {}
				for i = 1, R.select("#", ...) do a[i] = E.__NAME((R.select(i, ...))) end
				local r = {}
				for i = 1, res.n do r[i] = E.__NAME(res[i]) end
				pos += 1
				ring[pos % N] = "CO coroutine." .. k .. "(" .. R.concat(a, ", ") .. ") -> " .. R.concat(r, ", ")
				return R.unpack(res, 1, res.n)
			end
		end
		E.coroutine = co
	end
	local PIDS, npid = {}, 0
	E.__OPL = function(loop, op, pc, proto)
		local id = PIDS[proto]
		if not id then
			npid += 1
			id = npid
			PIDS[proto] = id
			pos += 1
			ring[pos % N] = "NEWPROTO P" .. id .. " " .. R.tostring(proto)
		end
		pos += 1
		ring[pos % N] = "P" .. id .. " L" .. loop .. " op" .. op .. " pc" .. pc
	end
	E.__OPV = function(v, pc)
		pos += 1
		ring[pos % N] = "  = " .. E.__NAME(v)
	end
	local names = nil
	E.__NAME = function(v)
		if not names then
			names = {}
			for k, x in R.pairs(E) do
				if R.type(x) == "function" then names[x] = k
				elseif R.type(x) == "table" and x ~= ENV then
					for k2, y in R.pairs(x) do
						if R.type(y) == "function" then names[y] = k .. "." .. R.tostring(k2) end
					end
				end
			end
		end
		if names[v] then return names[v] end
		local t = R.type(v)
		if t == "string" then return R.fmt("%q", R.sub(v, 1, 80)) end
		if isP(v) then return "<proxy " .. R.tostring(INFO[v].name or INFO[v].hint) .. ">" end
		return R.tostring(v)
	end
	E.__DUMP = function(label, t, depth)
		depth = depth or 0
		local function d(v, lvl)
			if R.type(v) ~= "table" or lvl > 2 then return E.__NAME(v) end
			local parts = {}
			for k, x in R.pairs(v) do
				R.insert(parts, "[" .. E.__NAME(k) .. "]=" .. d(x, lvl + 1))
				if #parts > 80 then break end
			end
			return "{" .. R.concat(parts, ", ") .. "}"
		end
		R.print("[dump]", label, d(t, 0))
	end
	E.__OPDUMP = function()
		for i = R.max(1, pos - N + 1), pos do
			R.print(ring[i % N])
		end
	end
end

if CFG.flip_probe then
	E.__P = { n = 0 }
end

if CFG.inline_probe then
	E.__R = table.create(1e6)
	E.__P = { n = 0 }
	E.__OPDUMP = function()
		local names = {}
		for k, x in R.pairs(E) do
			if R.type(x) == "function" then names[x] = k
			elseif R.type(x) == "table" and x ~= ENV then
				for k2, y in R.pairs(x) do
					if R.type(y) == "function" then names[y] = k .. "." .. R.tostring(k2) end
				end
			end
		end
		local function nm(v)
			if names[v] then return names[v] end
			if R.type(v) == "string" then return R.fmt("%q", R.sub(v, 1, 80)) end
			if isP(v) then
				local chain, q, guard = {}, v, 0
				while q and guard < 12 do
					guard += 1
					local qi = INFO[q]
					R.insert(chain, 1, R.tostring(qi.name or qi.key or qi.hint or qi.kind))
					q = qi.parent
				end
				return "<proxy " .. R.concat(chain, ".") .. ">"
			end
			return R.tostring(v)
		end
		local rr = E.__R
		for i = R.max(1, #rr - (CFG.dump_last or 1500000)), #rr do
			local e = rr[i]
			if R.type(e) == "number" then
				local pc = e % 65536
				local rest = (e - pc) / 65536
				local op = rest % 256
				rest = (rest - op) / 256
				local loop = rest % 16
				local pid = (rest - loop) / 16
				R.print("P" .. pid .. " L" .. loop .. " op" .. op .. " pc" .. pc)
			else
				R.print("  = " .. nm(e[1]))
			end
		end
	end
end

if CFG.co_log then
	local co = {}
	for k, f in R.pairs(coroutine) do co[k] = f end
	co.resume = function(...)
		local res = table.pack(coroutine.resume(...))
		R.print("[co.resume]", R.unpack(res, 1, res.n))
		return R.unpack(res, 1, res.n)
	end
	E.coroutine = co
end

-- entry hooks inserted by deob.py (see patch_entries)
E.__PID = { n = 0 }
E.__ENT = { n = 0 }
E.__SKIPP = {}
E.__PF = R.setmetatable({}, { __mode = "k" })
E.__PLAST = {}
if CFG.fold ~= false then
	CHAIN.pf, CHAIN.pid, CHAIN.plast = E.__PF, E.__PID, E.__PLAST
end
for _, pid in CFG.skip_protos or {} do E.__SKIPP[pid] = true end
-- spin watchdog (--cfg spin=N): a plugin's rerun after a timeout patches its
-- VM dispatch loop heads with table operations only (`__SPIN.n` counts steps,
-- `__SPIN.f()` runs every SPIN_STEP of them). N checks in a row without a new
-- statement or proxy mean pure VM code spinning forever (a tamper response,
-- or a wait for remote code that is never fetched): the run ends like a
-- budget abort and keeps the trace so far.
-- Vigilante de hilos: un bucle puro (sin tocar el entorno) no dispara ni el
-- checkBudget ni el watchdog de spin, y el proceso muere por tiempo sin decir
-- nada. Un hilo aparte mira cada 250 ms si el hilo principal lleva demasiado
-- tiempo sin avanzar un solo enunciado; si es asi, avanza el estado del script
-- a la fuerza (yield del runner, que el arnes trata como ABORT) y el run
-- termina con su informe en vez de con un timeout mudo.
local WATCHDOG_START = R.clock()
local function script_resume(...)
	WATCHDOG_START = R.clock()
	return coroutine.resume(...)
end
if CFG.spin then
	local sw = { n = 0, step = 1048576 }
	local idle, lastS, lastId, lastP = 0, -1, -1, -1
	sw.f = function()
		sw.n = 0
		-- VM steps are progress for harness.run_once's stall check (this
		-- watchdog decides when they stop being progress)
		if CFG.heartbeat and R.clock() - (CFG._hb or START) > CFG.heartbeat then
			CFG._hb = R.clock()
			R.print("\0HB\n" .. R.rep(" ", 16384))
		end
		if stmtCount ~= lastS or nextId ~= lastId or PROGRESS ~= lastP then
			idle, lastS, lastId, lastP = 0, stmtCount, nextId, PROGRESS
			return
		end
		if CHAIN.decodeUntil then
			-- a requested constant is being decoded (dumpProtos): time limit only
			if R.clock() > CHAIN.decodeUntil then
				ABORT_REASON = "constant decode took too long"
				R.error(ABORT, 0)
			end
			return
		end
		idle += 1
		if idle >= CFG.spin then
			ABORT_REASON = ABORT_REASON or "endless loop in the script's own code (no environment access)"
			checkBudget()
		end
	end
	E.__SPIN = sw
end
-- devirtualizer capture (deob.py --devirt): __PA[proto] holds the maker-level
-- values each VM closure uses, recorded once per proto (see patch_entries).
-- CHAIN.dumpProtos() serializes everything reachable from them as one JSON
-- line: {"protos": {pid: {name: value}}, "tables": {id: {...}}, ...}
E.__PA = CFG.devirt and { n = 0 } or false
E.__PK = {}     -- proto -> its first closure (maker hook; see CHAIN callPath)
if E.__PA then
	-- Copy of each proto's number arrays (instructions, operands) when its
	-- first closure is made (`__PA[proto]={}` in the maker runs this
	-- __newindex). The script's own anti-tamper routine scrambles the arrays of the
	-- proto it runs in; the dump puts the copy back (CHAIN.unscramble).
	local orig = R.setmetatable({}, { __mode = "k" })
	CHAIN.paOrig = orig
	-- One level deeper: VM-wide tables a proto's fields point to (Script42:
	-- `n = {..., [5] = byte buffer, [6] = offsets}`, shared by every proto
	-- of the VM, decrypted region by region by an instruction that then
	-- turns itself into a no-op). Copied when first seen, i.e. untouched.
	local nested = R.setmetatable({}, { __mode = "k" })     -- table/buffer -> copy
	local lazyKeys = R.setmetatable({}, { __mode = "k" })   -- lazy constant table -> keys at creation
	local holders = R.setmetatable({}, { __mode = "k" })    -- proto -> {field key = table holding such data}
	local function numCopy(arr)
		local c, n = {}, 0
		for i, x in R.next, arr do
			if R.type(x) == "number" then c[i] = x; n += 1 end
		end
		return n > 0 and c or nil
	end
	local function snapNested(proto, w)
		if nested[w] == nil then
			if R.type(w) == "buffer" then
				local b = buffer.create(buffer.len(w))
				buffer.copy(b, 0, w)
				nested[w] = b
			else
				nested[w] = numCopy(w) or false
			end
		end
		return nested[w]
	end
	R.setmetatable(E.__PA, { __newindex = function(t, proto, v)
		R.rawset(t, proto, v)
		if R.type(proto) ~= "table" then return end
		local copy = {}
		for key, arr in R.next, proto do
			if R.type(arr) == "table" and arr ~= proto and not copy[arr] then
				local c = numCopy(arr)
				if arr ~= E and R.getmetatable(arr) ~= nil and lazyKeys[arr] == nil then
					-- lazy constants (decoded into the table on first use from the
					-- instruction's operand): the keys it had before any ran
					local keys = {}
					for k in R.next, arr do keys[k] = true end
					lazyKeys[arr] = keys
					c = c or {}
				end
				if c then
					copy[arr] = c
				elseif arr ~= E and R.getmetatable(arr) == nil then
					-- no numbers of its own: a VM-wide table (see `nested`)
					for _, w in R.next, arr do
						if (R.type(w) == "table" and w ~= proto and w ~= arr and w ~= E and R.getmetatable(w) == nil)
							or R.type(w) == "buffer" then
							if snapNested(proto, w) then
								holders[proto] = holders[proto] or {}
								holders[proto][key] = arr
							end
						end
					end
				end
			end
		end
		orig[proto] = copy
	end })
	-- Constants decoded after creation belong to the decoded operands the
	-- restore undoes (the scramble garbled the operands, so which values
	-- they were is lost; each instruction decodes once, though): the dump
	-- lists their keys (CHAIN.lazyLate[t] = {key = true}, "late") and the
	-- devirtualizer uses them for the operand it decodes itself.
	CHAIN.lazyLate = R.setmetatable({}, { __mode = "k" })
	local function restore(copy)
		for arr, c in R.next, copy do
			local keys = lazyKeys[arr]
			if keys and not CHAIN.lazyLate[arr] then
				local late = {}
				for k in R.next, arr do
					if not keys[k] then late[k] = true end
				end
				CHAIN.lazyLate[arr] = late
			end
			for i, x in R.next, c do R.rawset(arr, i, x) end
		end
	end
	-- Scrambled = every entry of every number array of the proto changed, or
	-- 90% of them, mostly to random 32-bit words (a scramble leaves a few entries
	-- equal by chance, Script42: 37 of 31792). In-place decryption only
	-- rewrites instructions that ran, to small opcodes and operands.
	CHAIN.unscramble = function()
		local fixed = 0
		local done, ran, size = {}, {}, {}
		for proto, copy in R.next, orig do
			local arrays, all = 0, true
			size[proto] = 0
			for arr, c in R.next, copy do
				if not lazyKeys[arr] then   -- constants: never scrambled
					local n, same, huge = 0, 0, 0
					for i, x in R.next, c do
						n += 1
						local y = R.rawget(arr, i)
						if y == x then
							same += 1
						elseif R.type(y) == "number" and (y >= 16777216 or y <= -16777216) then
							huge += 1
						end
					end
					if same < n then ran[proto] = true end
					if n > size[proto] then size[proto] = n end
					if n >= 2 then arrays += 1 end
					-- random words, not decoded operands (a function that ran to
					-- the end has nearly all of its instructions decoded)
					if same > 0 and (same > n * 0.1 or huge < (n - same) * 0.8) then all = false end
				end
			end
			if all and arrays >= 2 then
				restore(copy)
				fixed += 1
				done[proto] = true
			end
		end
		-- VM-wide data (a table held by a proto field: Script42's buffer and
		-- offsets, decrypted region by region by an op that then turns into a
		-- no-op) that changed at run time no longer matches restored protos.
		-- If the restored protos are most of the VM's code that ran (Script42:
		-- the scramble hit the main function), the whole VM goes back to how
		-- it was before it ran, which the lifter emulates; otherwise each
		-- restored proto gets its own copy with the data as it was, and the live
		-- protos keep the decrypted data they rely on (fetched.lua: a
		-- 20-instruction function scrambled, dynamically generated code decoded at run time).
		local users = {}
		for proto, hs in R.next, holders do
			for key, arr in R.next, hs do
				users[arr] = users[arr] or {}
				users[arr][proto] = key
			end
		end
		for arr, set in R.next, users do
			local restored, live = 0, 0
			for p in R.next, set do
				if done[p] then restored += size[p] or 0 elseif ran[p] then live += size[p] or 0 end
			end
			if restored > 0 then
				local whole = restored >= live
				local view = nil
				for k, w in R.next, arr do
					local snap = nested[w]
					local changed = false
					if R.type(w) == "buffer" and snap then
						changed = buffer.tostring(w) ~= buffer.tostring(snap)
					elseif R.type(w) == "table" and snap then
						for i, x in R.next, snap do
							if R.rawget(w, i) ~= x then changed = true break end
						end
					end
					if changed and whole then
						if R.type(w) == "buffer" then
							buffer.copy(w, 0, snap)
						else
							for i, x in R.next, snap do R.rawset(w, i, x) end
						end
					elseif changed then
						local pristine
						if R.type(w) == "buffer" then
							pristine = buffer.create(buffer.len(snap))
							buffer.copy(pristine, 0, snap)
						else
							pristine = {}
							for i, x in R.next, w do pristine[i] = x end
							for i, x in R.next, snap do pristine[i] = x end
						end
						if not view then
							view = {}
							for k2, w2 in R.next, arr do view[k2] = w2 end
						end
						view[k] = pristine
					end
				end
				for p, key in R.next, set do
					if whole and ran[p] and not done[p] and orig[p] then
						restore(orig[p])
						done[p] = true
						fixed += 1
					elseif view and done[p] then
						R.rawset(p, key, view)
					end
				end
			end
		end
		return fixed
	end
end
do
	local LIBS = { "string", "table", "math", "bit32", "buffer", "coroutine", "utf8", "os", "debug", "task" }
	CHAIN.dumpProtos = function()
		local PA = E.__PA
		if not PA then return nil end
		CHAIN.unscrambled = CHAIN.unscramble()
		local fname = {}
		for k, v in R.next, E do
			if R.type(v) == "function" and R.type(k) == "string" then fname[v] = fname[v] or k end
		end
		for _, lib in R.ipairs(LIBS) do
			local t = R.rawget(E, lib)
			if R.type(t) == "table" then
				for k, v in R.next, t do
					if R.type(v) == "function" then fname[v] = fname[v] or (lib .. "." .. R.tostring(k)) end
				end
			end
		end
		local stop = { [E] = "ENV" }
		for _, lib in R.ipairs(LIBS) do
			local t = R.rawget(E, lib)
			if R.type(t) == "table" then stop[t] = lib end
		end
		local ids, queue, fids = {}, {}, {}
		local nfid = 0
		local function hex(s)
			return (R.gsub(s, ".", function(c) return R.fmt("%02x", R.byte(c)) end))
		end
		local function num(x)
			if x ~= x then return '{"num":"nan"}' end
			if x == R.huge then return '{"num":"inf"}' end
			if x == -R.huge then return '{"num":"-inf"}' end
			if x == 0 and 1 / x < 0 then return '{"num":"-0"}' end
			if x == R.floor(x) and x > -2 ^ 53 and x < 2 ^ 53 then return R.fmt("%d", x) end
			return R.fmt("%.17g", x)
		end
		local function enc(v)
			local t = R.type(v)
			if v == nil then return "null"
			elseif t == "boolean" then return v and "true" or "false"
			elseif t == "number" then return num(v)
			elseif t == "string" then return '{"s":"' .. hex(v) .. '"}'
			elseif t == "function" then
				if fname[v] then return '{"f":"' .. fname[v] .. '"}' end
				if not fids[v] then nfid += 1; fids[v] = nfid end
				-- a VM closure: its proto (the devirtualizer lifts it as a closure)
				local pf = R.rawget(E.__PF, v)
				if R.type(pf) == "table" then
					return '{"lf":' .. fids[v] .. ',"pf":' .. enc(pf) .. '}'
				end
				return '{"lf":' .. fids[v] .. '}'
			elseif t == "table" then
				if stop[v] then return '{"g":"' .. stop[v] .. '"}' end
				if not ids[v] then
					R.insert(queue, v)
					ids[v] = #queue
				end
				return '{"t":' .. ids[v] .. "}"
			elseif R.typeof(v) == "buffer" then
				return '{"b":"' .. hex(buffer.tostring(v)) .. '"}'
			elseif t == "vector" then
				return '{"vec":[' .. num(v.x) .. "," .. num(v.y) .. "," .. num(v.z) .. "]}"
			end
			-- engine values (proxies, datatypes): how the trace would write them
			local ok, src = R.pcall(function() return CHAIN.exprOf and CHAIN.exprOf(v) end)
			if not ok or R.type(src) ~= "string" then
				ok, src = R.pcall(R.tostring, v)
			end
			return '{"u":"' .. R.typeof(v) .. '","src":"' .. (ok and R.type(src) == "string" and hex(src) or "") .. '"}'
		end
		-- constants are decoded lazily by an __index metamethod on the proto's
		-- arrays, so code that never ran has none in the raw arrays. The
		-- devirtualizer asks for the slots it needs (CFG.force_req, paths like
		-- "12,U,57" = captured value U of the proto with capture number 12,
		-- index 57; longer paths walk into child protos). Indexing them runs
		-- the obfuscator's own decoder; this happens after the trace is rendered.
		local forced = {}
		local fstats = { calls = 0, got = 0, t0 = R.clock() }
		CHAIN.forceStats = fstats
		local byseq = {}
		for proto, cap in R.next, PA do
			if R.type(cap) == "table" and cap.__seq then
				byseq[cap.__seq] = R.setmetatable({ self = proto }, { __index = cap })
			end
		end
		-- Decoding on request runs the obfuscator's own code, which decrypts shared VM
		-- state in place as a side effect (string offsets, bytes). Snapshot
		-- everything reachable from the protos now and restore it before the
		-- dump: only the requested constants may stay (re-inserted below),
		-- or the next lifting round would decrypt those bytes a second time.
		local snapTabs, snapBufs = {}, {}
		if R.type(CFG.force_req) == "string" then
			local q = {}
			for proto, cap in R.next, PA do
				if R.type(cap) == "table" then
					R.insert(q, cap)
					R.insert(q, proto)
				end
			end
			local qi = 1
			while qi <= #q do
				local t = q[qi]
				qi += 1
				if not snapTabs[t] and not stop[t] then
					local copy = {}
					for k, v in R.next, t do
						copy[k] = v
						if R.type(v) == "table" then
							R.insert(q, v)
						elseif R.typeof(v) == "buffer" and not snapBufs[v] then
							snapBufs[v] = buffer.tostring(v)
						end
					end
					snapTabs[t] = copy
				end
			end
		end
		-- string constants the lifter decrypted in place (code that never ran
		-- here): patch the VM buffers while decoding, restore before the dump
		local function applyBufs(bufs)
		local bufRestore = {}
		if R.type(bufs) == "string" then
			for spec in string.gmatch(bufs, "[^;]+") do
				local head = string.match(spec, "^[^/]+")
				local v, si = nil, 0
				for st in string.gmatch(head, "[^,]+") do
					local k = R.tonumber(st) or st
					si += 1
					if si == 1 then v = byseq[k]
					elseif si == 2 and R.type(v) == "table" then v = v[k]
					elseif R.type(v) == "table" then v = R.rawget(v, k)
					else v = nil end
				end
				if R.type(v) == "table" then
					for k, val in string.gmatch(spec, "/=(%-?%d+):([^/]+)") do
						k = R.tonumber(k)
						R.insert(bufRestore, { v, k, R.rawget(v, k), true })
						R.rawset(v, k, R.tonumber(val))
						fstats.bufs = (fstats.bufs or 0) + 1
					end
				elseif R.typeof(v) == "buffer" then
					for off, hx in string.gmatch(spec, "/(%d+):(%x+)") do
						off = R.tonumber(off)
						local n = #hx // 2
						if off + n <= buffer.len(v) then
							R.insert(bufRestore, { v, off, buffer.readstring(v, off, n) })
							fstats.bufs = (fstats.bufs or 0) + 1
							for j = 0, n - 1 do
								buffer.writeu8(v, off + j, R.tonumber(string.sub(hx, 2 * j + 1, 2 * j + 2), 16))
							end
						end
					end
				end
			end
		end
		return bufRestore
		end
		local function revertBufs(bufRestore)
			for i = #bufRestore, 1, -1 do
				local r = bufRestore[i]
				if r[4] then R.rawset(r[1], r[2], r[3]) else buffer.writestring(r[1], r[2], r[3]) end
			end
		end
		local bufRestore = applyBufs(CFG.force_buf)
		-- a path walks from a captured proto: "seq,name,key,...". A step
		-- "slot@v" decodes that lazy slot as if its key-0 operand were v
		-- (the lifter decrypted that instruction; the arrays here are still
		-- encrypted). Such results are not cached in the arrays; a path
		-- through such a step reports its value in fstats.over.
		-- decoding a child proto decrypts its data in place: a second decode
		-- of the same slot would read garbage, so results are shared per prefix
		-- Decoding runs the obfuscator's decoder, a pure-VM loop: a long constant (a
		-- 200 KB loadstring source) takes more steps than the spin watchdog
		-- allows code without environment access. While decoding, the watchdog
		-- applies a time limit instead (CHAIN.decodeUntil), and an abort
		-- (watchdog, budget) only fails this request, not the later ones.
		local function decodeStart(f, ...)
			CHAIN.decodeUntil = R.clock() + (CFG.decode_limit or 10)
			return f(...)
		end
		local abortBefore
		local function decodeGuard(...)
			CHAIN.decodeUntil = nil
			ABORT_REASON = abortBefore
			return ...
		end
		local function slot(v, k) return v[k] end
		local function decodeSlot(v, k)
			abortBefore = ABORT_REASON
			return decodeGuard(R.pcall(decodeStart, slot, v, k))
		end
		local function decodePath(path, derivedCache, forced)
			local steps, ovs, toks = {}, {}, {}
			for st in string.gmatch(path, "[^,]+") do
				R.insert(toks, st)
				local a, ov = string.match(st, "^(%-?%d+)@(%-?[%d%.e]+)$")
				if a then
					ovs[#steps + 1] = R.tonumber(ov)
					st = a
				end
				R.insert(steps, R.tonumber(st) or st)
			end
			local derived = false
			local v = byseq[steps[1]]
			local prefix = toks[1]
			for si = 2, #steps do
				prefix ..= "," .. toks[si]
				if R.type(v) ~= "table" then v = nil break end
				local k = steps[si]
				local x
				if si == 2 then
					x = v[k]
				elseif ovs[si] ~= nil and derivedCache[prefix] ~= nil then
					derived = true
					x = derivedCache[prefix] or nil
				elseif ovs[si] ~= nil then
					-- the obfuscator's decoder caches into the array: restore the slot afterwards
					fstats.calls += 1
					derived = true
					local k0 = R.rawget(v, 0)
					local old = R.rawget(v, k)
					local saved
					if R.type(k0) == "table" then
						saved = R.rawget(k0, k)
						R.rawset(k0, k, ovs[si])
					end
					R.rawset(v, k, nil)
					local ok, y = decodeSlot(v, k)
					R.rawset(v, k, old)
					if R.type(k0) == "table" then R.rawset(k0, k, saved) end
					if ok then x = y end
					derivedCache[prefix] = x == nil and false or x
				else
					x = R.rawget(v, k)
					if x == nil and not derived and forced[v] then
						x = forced[v][k]
					end
					if x == nil then
						fstats.calls += 1
						local ok, y = decodeSlot(v, k)
						if ok and y ~= nil then
							x = y
							if not derived then
								forced[v] = forced[v] or {}
								forced[v][k] = y
								fstats.got += 1
							end
						end
					end
				end
				v = x
			end
			return v, derived
		end
		-- "!<proto path, ~ for ,>!<args, / separated>": call a closure of that
		-- proto (it has no upvalues) with constant arguments; "F" is a fresh
		-- table standing for the caller's register frame. -> the entries the
		-- call wrote into it (string decryptors store the string in
		-- a caller register). Nil when it fails or returns values.
		local function callPath(path, derivedCache, forced)
			local pp, as = string.match(path, "^!([^!]*)!(.*)$")
			local proto = pp and decodePath((string.gsub(pp, "~", ",")), derivedCache, forced)
			local f = R.type(proto) == "table" and R.rawget(E.__PK, proto)
			if R.type(f) ~= "function" then return nil end
			local args, n, frame = {}, 0, nil
			for a in string.gmatch(as, "[^/]+") do
				n += 1
				local c, rest = string.sub(a, 1, 1), string.sub(a, 2)
				if c == "n" then args[n] = R.tonumber(rest)
				elseif c == "s" then
					args[n] = (R.gsub(rest, "%x%x", function(h) return string.char(R.tonumber(h, 16)) end))
				elseif c == "t" then args[n] = true
				elseif c == "f" then args[n] = false
				elseif c == "F" then frame = frame or {}; args[n] = frame
				end
			end
			if not frame then return nil end
			fstats.calls += 1
			abortBefore = ABORT_REASON
			local res = table.pack(decodeGuard(R.pcall(decodeStart, f, R.unpack(args, 1, n))))
			if not res[1] or res.n > 1 then return nil end
			local out = {}
			for k, v in R.next, frame do
				local t = R.type(v)
				if R.type(k) == "number" and (t == "string" or t == "number" or t == "boolean") then out[k] = v end
			end
			fstats.got += 1
			return out
		end
		local function decodeAny(path, derivedCache, forced)
			if string.sub(path, 1, 1) == "!" then
				return callPath(path, derivedCache, forced), true
			end
			return decodePath(path, derivedCache, forced)
		end
		if R.type(CFG.force_req) == "string" then
			local derivedCache = {}
			for path in string.gmatch(CFG.force_req, "[^;]+") do
				local v, derived = decodeAny(path, derivedCache, forced)
				if derived then
					fstats.over = fstats.over or {}
					R.insert(fstats.over, path .. "=" .. (v ~= nil and enc(v) or "null"))
				end
			end
		end
		revertBufs(bufRestore)
		local function restoreSnap()
			for t, copy in R.next, snapTabs do
				R.pcall(function()      -- (a frozen table cannot have changed)
					local extra = {}
					for k in R.next, t do
						if copy[k] == nil then R.insert(extra, k) end
					end
					for _, k in R.ipairs(extra) do R.rawset(t, k, nil) end
					for k, v in R.next, copy do R.rawset(t, k, v) end
				end)
			end
			for b, s in R.next, snapBufs do
				buffer.writestring(b, 0, s)
			end
		end
		restoreSnap()
		-- the requested constants themselves stay decoded
		for t, kv in R.next, forced do
			for k, v in R.next, kv do R.rawset(t, k, v) end
		end
		local out = {}
		local protos = {}
		for proto, cap in R.next, PA do
			if R.type(proto) ~= "table" then continue end
			local pid = E.__PID[proto]
			local fields = {}
			for k, v in R.next, cap do
				R.insert(fields, '"' .. R.tostring(k) .. '":' .. enc(v))
			end
			local self = enc(proto)
			R.insert(protos, '"' .. (pid and R.tostring(pid) or ("t" .. ids[proto])) .. '":{"self":' .. self .. ","
				.. R.concat(fields, ",") .. "}")
		end
		-- a lazy table's decoder (its __index metamethod, shared by every
		-- table of one constant pool): the devirtualizer reuses a constant
		-- decoded for operand v by any table with the same decoder
		local function mtIndex(t)
			local mt = R.getmetatable(t)
			local f = R.type(mt) == "table" and R.rawget(mt, "__index") or nil
			return R.type(f) == "function" and enc(f) or "null"
		end
		-- every table reachable from the protos (operand arrays, constants, child protos)
		local function tableJson(i, t, forced)
			local view = {}
			for k, v in R.next, t do view[k] = v end
			if forced[t] then
				for k, v in R.next, forced[t] do view[k] = v end
			end
			local maxn, cnt = 0, 0
			for k in R.next, view do
				if R.type(k) == "number" and k >= 1 and k == R.floor(k) and k < 2 ^ 31 then
					cnt += 1
					if k > maxn then maxn = k end
				end
			end
			local dense = maxn > 0 and cnt * 2 >= maxn
			local parts, kv = {}, {}
			if dense then
				for j = 1, maxn do parts[j] = enc(view[j]) end
			end
			for k, v in R.next, view do
				if not (dense and R.type(k) == "number" and k >= 1 and k <= maxn and k == R.floor(k)) then
					R.insert(kv, "[" .. enc(k) .. "," .. enc(v) .. "]")
				end
			end
			local lateKeys = CHAIN.lazyLate and CHAIN.lazyLate[t]
			local late = ""
			if lateKeys then
				local e = {}
				for k in R.next, lateKeys do R.insert(e, enc(k)) end
				late = ',"late":[' .. R.concat(e, ",") .. "]"
			end
			return '"' .. i .. '":{"arr":[' .. R.concat(parts, ",") .. '],"kv":[' .. R.concat(kv, ",") .. "]" .. late
				.. (R.getmetatable(t) ~= nil and (',"mt":true,"mtf":' .. mtIndex(t) .. "}") or "}")
		end
		local tabs = {}
		local i = 1
		while i <= #queue do
			tabs[i] = tableJson(i, queue[i], forced)
			i += 1
		end
		local pidmap = {}
		for proto, pid in R.next, E.__PID do
			if R.type(proto) == "table" and ids[proto] then R.insert(pidmap, '"' .. ids[proto] .. '":' .. pid) end
		end
		local overs = {}
		for _, o in R.ipairs(fstats.over or {}) do
			local path, val = string.match(o, "^([^=]+)=(.*)$")
			R.insert(overs, '["' .. path .. '",' .. val .. "]")
		end
		-- long-lived harness (CHAIN.serve): the next request must start from
		-- the state the script left, like a fresh run, so the re-inserted
		-- constants go too
		if CFG.serve then
			restoreSnap()
			-- live constant requests until the next dump (devirt Dump.fetch):
			-- decoded like force_req, answered with the values and only the
			-- tables this dump does not have (their ids continue its ids). The
			-- decoders' side effects stay until the next dump, which first
			-- restores this snapshot (CHAIN.fetchEnd), as within one dump call.
			-- the patches stay applied for the session: bufs "=" (no change) or
			-- "+<more>" (added to the applied ones), else a full set
			local sessDerived, sessForced, sessBufs = {}, {}, {}
			-- a new reader of the same dump (the final lift after the last
			-- constant round) marks its first request with "*": that answer
			-- carries every table made since the dump (ids are stable), later
			-- ones only the tables made since the previous answer
			local dumpEnd, sentEnd = #queue, #queue
			CHAIN.fetch = function(req, bufs)
				local t0 = R.clock()
				CHAIN.fetchEnd = function()
					revertBufs(sessBufs)
					restoreSnap()
				end
				if string.sub(bufs, 1, 1) == "+" then
					-- more patches: on top of the applied ones (reverted in reverse)
					for _, r in R.ipairs(applyBufs(string.sub(bufs, 2))) do R.insert(sessBufs, r) end
				elseif bufs ~= "=" then
					revertBufs(sessBufs)
					sessBufs = applyBufs(bufs)
				end
				local vals = {}
				local start = sentEnd + 1
				if string.sub(req, 1, 1) == "*" then
					req = string.sub(req, 2)
					start = dumpEnd + 1
				end
				for path in string.gmatch(req, "[^;]+") do
					local ok, v = R.pcall(decodeAny, path, sessDerived, sessForced)
					R.insert(vals, '["' .. path .. '",' .. (ok and v ~= nil and enc(v) or "null") .. "]")
				end
				local parts = {}
				local j = start
				while j <= #queue do
					R.insert(parts, tableJson(j, queue[j], sessForced))
					j += 1
				end
				sentEnd = #queue
				return '{"t":' .. R.fmt("%.4f", R.clock() - t0) .. ',"values":[' .. R.concat(vals, ",") .. '],"tables":{'
					.. R.concat(parts, ",") .. "}}"
			end
		end
		return '{"root_callee":' .. R.tostring(CHAIN.seen and CHAIN.seen[CHAIN.rootCallee] == "ok" and CHAIN.rootCallee or "null") .. ',"overrides":[' .. R.concat(overs, ",") .. '],"protos":{' .. R.concat(protos, ",") .. '},"tables":{' .. R.concat(tabs, ",") ..
			'},"pid_of_table":{' .. R.concat(pidmap, ",") .. "}}"
	end
end
function noteTrigger()
	-- the last entered function is the corruption routine, the one before it
	-- is the trap function that called it
	local ent = E.__ENT
	local routine = ent[ent.n % 64]
	for i = ent.n - 1, R.max(1, ent.n - 63), -1 do
		local q = ent[i % 64]
		if q ~= routine then
			TRIGGER = q
			return
		end
	end
end

markC(E)
CFUNCS[E.debug.info] = true

-- anything else resolves to a named proxy so executor APIs etc. show up
-- ---------------------------------------------------------------------------
-- Huecos del entorno (gaps). Cuando el script pide algo que el runtime no
-- modela, se anota aqui en vez de fallar con "attempt to call a nil value":
-- asi la salida dice exactamente que le falta al mock y por que se paro.
-- nivel: 1 = API que falta de verdad, 2 = sonda de deteccion (isreadonly,
-- iscclosure, ...): el script las usa para decidir y en Roblox tambien
-- devuelven valores "falsos". En el informe van separadas.
-- Nivel 1 = API del ejecutor/Roblox que falta en el mock (es un agujero
-- nuestro). Nivel 2 = nombre que el SCRIPT sondea o escribe (feature detection,
-- estados tipo KRNL_LOADED, globals de usuario): el entorno real tampoco los
-- tiene, asi que no son agujeros.
-- (gap machinery lives near the top: doWait and debug use it long before this)

local unknownGlobals = {}
R.setmetatable(ENV, {
	__index = function(_, k)
		if R.type(k) ~= "string" then return nil end
		-- a hash-like name (`_54776ae771af02794d46e80d`) is an obfuscator's
		-- run-once/cache key, never an API: nil, as in a fresh Roblox state
		if #k >= 12 and R.match(k, "^_*%x+$") and R.find(k, "%d") then return nil end
		-- Prometheus/WeAreDevs emits private mixed-case keys. They are not
		-- executor APIs; in a fresh environment they must resolve to nil (a
		-- truthy proxy changes VM type/comparison checks and can abort execution).
		-- Keep ordinary Roblox/executor CamelCase globals: generated identifiers
		-- have several upper/lower transitions, unlike names such as HttpService.
		if CFG.prometheus_mode and #k >= 10 then
			local lastCase, transitions, digits = 0, 0, 0
			for i = 1, #k do
				local c = R.sub(k, i, i)
				local case = R.find(c, "%u") and 1 or R.find(c, "%l") and 2 or 0
				if R.find(c, "%d") then digits += 1 end
				if case > 0 then
					if lastCase > 0 and case ~= lastCase then transitions += 1 end
					lastCase = case
				end
			end
			-- Some WeAreDevs builds interleave several digits into otherwise
			-- mixed-case cache names (e.g. snK2IZ6g6O6TO7), leaving only two
			-- or three case transitions. Ordinary CamelCase API names do not
			-- have that many digits, so keep them proxyable.
			if transitions >= 4 or (digits >= 3 and transitions >= 2) then return nil end
		end
		-- `package` es la prueba de vida de Hercules: en Roblox no existe, y si
		-- aqui apareciera un proxy truthy, su comprobacion de integridad
		-- (comparar package.debug con debug) daria "modified" y abortaria.
		if k == "package" or k == "module" then return nil end
		local p = globalP(k, "function")
		if CFG.ptrace then R.print("[unknown-global]", k) end
		remember(unknownGlobals, k)
		gap("global", k)
		R.rawset(ENV, k, p)
		return p
	end,
})

-- trace mode: log every global read/write the script performs
local traceWrap
local traceCache = {}
local TRACE_NAMES = {}
local function argStr(...)
	local t = {}
	for i = 1, R.select("#", ...) do
		local v = R.select(i, ...)
		t[i] = isP(v) and ("<" .. R.tostring(INFO[v].name or INFO[v].hint) .. ">") or R.tostring(v)
		if TRACE_NAMES[v] then t[i] = "<" .. TRACE_NAMES[v] .. ">" end
		if R.type(v) == "string" then t[i] = R.fmt("%q", R.sub(v, 1, 60)) end
	end
	return R.concat(t, ", ")
end
function traceWrap(label, v)
	if R.type(v) == "function" then
		if traceCache[v] then return traceCache[v] end
		local w = function(...)
			R.print("[call]", label .. "(" .. argStr(...) .. ")")
			local res = table.pack(v(...))
			R.print("   ->", argStr(R.unpack(res, 1, res.n)))
			return R.unpack(res, 1, res.n)
		end
		CFUNCS[w] = CFUNCS[v]
		FNAME[w] = FNAME[v]
		traceCache[v] = w
		return w
	elseif R.type(v) == "table" and v ~= ENV and not traceCache[v] then
		local proxyT = R.setmetatable({}, {
			__index = function(_, k) return traceWrap(label .. "." .. R.tostring(k), v[k]) end,
			__newindex = v,
			__iter = function() return R.next, v end,
		})
		traceCache[v] = proxyT
		return proxyT
	elseif traceCache[v] then
		return traceCache[v]
	end
	return v
end

-- Like a Roblox script environment, what getfenv() hands out is a nearly
-- empty table whose metatable falls through to the globals; the obfuscator walks it.
if __EXEC then
	local function installExecutor()
		local function instantiate(className)
			local ok, p = R.pcall(E.Instance.new, className)
			if ok and isP(p) then return p end
			return newP({ kind = "name", tname = className or "Instance", hint = className,
				className = className, created = true, kids = {} })
		end
		local SCRIPT_CLASSES = { ModuleScript = true, LocalScript = true, Script = true }
		local function sampleScript()
			-- a real-looking script instance for the reflection calls
			local all = E.getinstances and nil
			return instantiate("LocalScript")
		end
		-- el "original" que devuelve hookmetamethod: llamarlo ejecuta el metodo real
		-- con el namecall en curso (asi el hook puede delegar y seguir la traza)
		local function namecallOriginal(self, ...)
			local m = HOOKS.nc[#HOOKS.nc]
			if m == nil then return nil end
			-- sin volver a entrar en el hook: el "original" es el metodo real
			local saved = HOOKS.ncHook
			HOOKS.ncHook = nil
			local res = table.pack(PMT.__call(indexP(self, m), self, ...))
			HOOKS.ncHook = saved
			return R.unpack(res, 1, res.n)
		end
		local function hookMeta(obj, method, repl)
			local cur = HOOKS.hooks[obj]
			if cur == nil then cur = {}; HOOKS.hooks[obj] = cur end
			local prev = cur[method]
			cur[method] = repl
			if method == "__namecall" then
				HOOKS.ncHook = repl
				return prev or namecallOriginal
			end
			return prev or function() return nil end
		end

		local ctx = {
			R = R, emit = emit, comment = comment, fmt = fmt, fmtArgs = fmtArgs,
			newP = newP, exprP = exprP, callP = callP, isP = isP, INFO = INFO, BYID = BYID,
			newInst = instantiate, kidsOf = kidsOf, setParent = setParent,
			invalidate = HOOKS.invalidate, ENV = ENV, CFG = CFG, realInfo = debug.info, CHAIN = CHAIN,
			rawMeta = HOOKS.raw, setRawMeta = HOOKS.set, hookMeta = hookMeta,
			namecallMethod = function() return HOOKS.nc[#HOOKS.nc] end,
			surfaceNames = function() HOOKS.wantNames = true end,
			__dump = nil,
			-- handlers vivos de una senal (los ve el Connect del runtime)
			-- handlers vivos de una senal: el script y el runtime pueden ver proxies
			-- distintos del mismo objeto, asi que la clave es la forma del objeto
			-- (clase + nombre del miembro), no la identidad del proxy
			handlersOf = function(sig) return HOOKS.conns[sig] end,
			dumpConns = function()
				local out = {}
				for k, v in R.pairs(HOOKS.conns) do out[#out + 1] = R.tostring(k) .. "=" .. #v end
				return R.concat(out, ", ")
			end,
			-- con que nombre esta corriendo un __namecall (getnamecallmethod)
			-- envoltorio de __namecall para tablas del script: apila el nombre del
			-- metodo para que getnamecallmethod() lo vea dentro del metametodo
			namecallWrapper = function(base)
				return function(self, ...)
					local nm = HOOKS.pendingNamecall
					if nm == nil then
						local ok, i = R.pcall(debug.info, 2, "n")
						if ok and R.type(i) == "string" and i ~= "" then nm = i end
					end
					R.insert(HOOKS.nc, nm or "?")
					local res = table.pack(base(self, ...))
					R.remove(HOOKS.nc)
					return R.unpack(res, 1, res.n)
				end
			end,
			setModuleTable = function(f) HOOKS.moduleTable = f end,
			-- El Luau embebido NO implementa __namecall en tablas de usuario (solo
			-- en userdata), asi que aqui nunca hay nombre que devolver; se responde
			-- "?" en vez de nil para no romper los checks que lo comparan a string.
			namecallOrUnknown = function() return HOOKS.nc[#HOOKS.nc] or "?" end,
			-- que es esta closure para este runtime (entorno / script / captura)
			closureOf = function(f)
				local name = HOOKS.capName and HOOKS.capName[f]
				if name ~= nil then return { environment = true, name = name } end
				return nil
			end,
			-- rebind de un global del entorno a la captura del script
			rebind = function(orig, cap)
				for k, v in R.pairs(ENV) do
					if v == orig then ENV[k] = cap; HOOKS.capName[cap] = k; return end
				end
				for k, v in R.pairs(E) do
					if v == orig then ENV[k] = cap; HOOKS.capName[cap] = k; return end
				end
			end,
			-- hookfunction: tabla de reemplazos que consultan las llamadas del
			-- codigo del script (ver CALLHOOK en el despachador de llamadas)
			hookClosure = function(target, repl)
				local prev = HOOKS.callHook[target]
				HOOKS.callHook[target] = repl
				return prev
			end,
			-- cloneref: mismo objeto, proxy distinto y estado compartido
			cloneInst = function(obj)
				local info = INFO[obj]
				if info == nil then return obj end
				local clone = newP(info)
				INFO[clone] = info       -- estado compartido (props/kids)
				HOOKS.alias[clone] = obj
				return clone
			end,
			sameInst = function(a, b)
				return a == b or HOOKS.alias[a] == b or HOOKS.alias[b] == a
					or (HOOKS.alias[a] ~= nil and HOOKS.alias[a] == HOOKS.alias[b])
			end,
			moduleTable = function(script) return HOOKS.moduleTable and HOOKS.moduleTable(script) or {} end,
			hooks = HOOKS,
			markEnvironment = function(names, reg)
				-- globals de Roblox: C closures, y NO del executor
				for k, v in R.pairs(E) do
					if R.type(v) == "function" and names[v] == nil then reg(v, { c = true, executor = false }) end
				end
				for k, v in R.pairs(ENV) do
					if R.type(v) == "function" and names[v] == nil then reg(v, { c = true, executor = false }) end
				end
			end,
			getgenv = function() return GENV end,
			-- getrenv(): el entorno del juego (sin las APIs del executor)
			gameEnv = function() return GAME_RENV_BUILD() end,
			getconnections = function(sig)
				-- one connection object with the shape getconnections() documents
				local conn = {
					Enabled = true, ForeignState = false, LuaConnection = true,
					Function = function() end, Thread = coroutine.running(),
					Fire = function() end, Defer = function() end,
					Disconnect = function() end, Disable = function() end, Enable = function() end,
				}
				return { conn }
			end,
			setraw = function(t, k, v)
				if R.type(t) ~= "table" then
					R.error("invalid argument #1 to 'setraw' (table expected, got " .. R.typeof(t) .. ")", 2)
				end
				R.rawset(t, k, v)
				return t
			end,
			getraw = function(t, k) return R.rawget(t, k) end,
			firetouch = function(...) emit({ text = "firetouchinterest(" .. fmtArgs(...) .. ")" }) end,
			executorName = CFG.executor_name or "deobf",
			executorVersion = "1.0.0",
			debugBase = fakeDebug,
		}
		-- El executor instala sus globals y DEVUELVE la tabla `debug` que quiere
		-- (la de 36 claves). Se congela despues, como en Roblox: `debug` es readonly
		-- alli y esa es justo la comprobacion de integridad de varios anti-tamper.
		ctx.freezeDebug = function(t)
			if R.type(table.freeze) == "function" and not table.isfrozen(t) then R.pcall(table.freeze, t) end
		end
		local ok, X = R.pcall(__EXEC, ctx)
		if ok and R.type(X) == "table" then
			-- X es la superficie del executor: sus funciones se publican en E y,
			-- como el shadow de ENV ya se ha construido con las claves que habia
			-- en E, tambien se copian como claves propias de ENV (rawget visible).
			local names = {}
			for k, v in R.pairs(X) do
				if R.sub(R.tostring(k), 1, 2) ~= "__" then
					E[k] = v
					names[#names + 1] = k
				end
			end
			local target = ENV or E
			for _, k in R.ipairs(names) do
				if R.rawget(target, k) == nil then target[k] = X[k] end
			end
			if ctx.dumpConns then target.__dump = ctx.dumpConns end
			PROBE_NAMES.installed = true
			-- debug.* from the executor module: el modulo construye su propia tabla
			-- (porque `debug` es readonly); se completa con lo que ya tenia el runtime
			-- y se sustituye E.debug entero.
			-- la capa de metatablas del executor (setmetatable/getmetatable/table.freeze)
		-- sustituye a la del runtime: es como consigue getrawmetatable/setreadonly
		for _, name in R.ipairs({ "setmetatable", "getmetatable", "table" }) do
			if R.type(X[name]) == "table" or R.type(X[name]) == "function" then
				E[name] = X[name]
			end
		end
		if R.type(X.debug) == "table" then
				for k, v in R.pairs(fakeDebug) do
					if X.debug[k] == nil then X.debug[k] = v end
				end
				fakeDebug = X.debug
				if ctx.freezeDebug then ctx.freezeDebug(fakeDebug) end
				E.debug = fakeDebug
			end
		end
	end
	R.pcall(installExecutor)
end
GAME_ENV = getfenv(0)


if not CFG.flat_env then
	local GLOBALS = ENV
	-- Un script de Roblox ve en getfenv() solo sus propias globals, y estas
	-- deben existir YA como claves (no heredadas): los obfuscadores distinguen
	-- `k in env` de `env[k] ~= nil` (next/pairs/getfenv()[k]) y un hueco por
	-- metatabla les delata el mock. Por eso se copian las globales reales del
	-- ejecutor como claves propias, y el resto sigue cayendo por __index a GLOBALS.
	-- La libreria BASICA va primero: en un entorno real `type`, `error`,
	-- `pcall`, `rawget`... son claves propias de la tabla de globals, y un
	-- anti-tamper que las lee con rawget (HoneyLUA) ve "me han borrado el
	-- entorno" si solo estan detras de __index.
	local FIELDS = { "type", "typeof", "error", "assert", "pcall", "xpcall", "select",
		"tostring", "tonumber", "next", "pairs", "ipairs", "unpack", "rawget", "rawset",
		"rawequal", "rawlen", "getmetatable", "setmetatable", "collectgarbage", "newproxy",
		"wait", "spawn", "delay", "warn", "print", "_G", "_VERSION",
		"game", "Game", "workspace", "Workspace", "script", "plugin",
		"_G", "shared", "_VERSION", "debug", "bit", "bit32", "buffer", "utf8", "task",
		"string", "table", "math", "coroutine", "os", "vector", "Instance", "Enum", "Enums",
		"typeof", "tick", "time", "elapsedTime", "warn", "print", "require", "loadstring",
		"load", "getfenv", "setfenv", "getgenv", "getrenv", "getreg", "getgc", "getloadedmodules",
		"getnilinstances", "getinstances", "getscripts", "getsenv", "getrawmetatable",
		"setrawmetatable", "setreadonly", "isreadonly", "make_writeable", "hookfunction",
		"hookmetamethod", "getnamecallmethod", "getcallingscript", "checkcaller", "iscclosure",
		"islclosure", "newcclosure", "clonefunction", "identifyexecutor", "getexecutorname",
		"request", "http_get", "httpget", "syn", "KRNL_LOADED", "protectgui", "gethui",
		"setclipboard", "writefile", "readfile", "isfile", "listfiles", "delfile", "appendfile",
		"makefolder", "isfolder", "delfolder", "loadfile", "dofile", "firetouchinterest",
		"fireclickdetector", "sethiddenproperty", "gethiddenproperty", "setsimulationradius",
		"getconnections", "getcustomasset", "cloneref", "compareinstances", "getthreadidentity",
		"setthreadidentity", "getidentity", "setidentity", "queue_on_teleport", "decompile",
		"getscriptbytecode", "getscripthash", "getcallingscript", "getfunctionhash",
		"getinstances", "saveinstance", "getprops", "getcallbackvalue", "setcallbackvalue",
		"getrenderproperty", "setrenderproperty", "isrenderobj", "getspecialinfo", "getupvalues",
		"getupvalue", "setupvalue", "getconstants", "getproto", "getprotos", "getstack",
		"getrawmetatable", "setrawmetatable", "islclosure", "gettenv", "getsenv",
		-- superficie del executor que el anti-tamper busca con rawget
		"isexecutorclosure", "setfpscap", "setrbxclipboard", "crypt", "Drawing",
		"WebSocket", "getsenv", "getscripts", "getloadedmodules", "getrunningscripts",
		"getscriptclosure", "getscriptbytecode", "getscripthash", "isscriptable",
		"setscriptable", "http_request", "getinstances", "getnilinstances",
		"firesignal", "getrenderproperty", "setrenderproperty", "cleardrawcache" } -- ojo: sin `package` ni `module`, que en Roblox no existen
	local shadow = { script = GLOBALS.script }
	for _, k in R.ipairs(FIELDS) do
		local v = GLOBALS[k]
		if v ~= nil then shadow[k] = v end
	end
	local getlog = CFG.getlog and function(_, k)
		R.print("[get]", k)
		return GLOBALS[k]
	end
	ENV = R.setmetatable(shadow, { __index = getlog or GLOBALS })
end

-- --recover: instrumentar las primitivas de construccion de strings en el
-- entorno FINAL del script (los VMs guardan `local c = string.char` al arrancar,
-- asi que hay que inyectar antes de ejecutar, no despues).
if RECOVER ~= nil then
	local scopy = {}
	for k, v in R.pairs(ENV.string) do scopy[k] = v end
	local realChar = scopy.char
	scopy.char = function(...)
		local s = realChar(...)
		if CFG.recover_dbg then R.print("[recChar]", R.tostring(R.select("#", ...)), R.tostring(s)) end
		if R.select("#", ...) >= 2 then recAdd(s, "char") end
		return s
	end
	local realRep = scopy.rep
	scopy.rep = function(s, n, sep)
		local r = realRep(s, n, sep)
		if #r >= 64 then recAdd(r, "rep") end
		return r
	end
	ENV.string = scopy
	-- `table.concat(chars)` es la forma EXACTA en que la mayoria de estos VMs
	-- entrega el payload ya montado: capturarlo no requiere heuristica.
	local tcopy = {}
	for k, v in R.pairs(ENV.table) do tcopy[k] = v end
	local realConcat = tcopy.concat
	tcopy.concat = function(t, sep, i, j)
		local r = realConcat(t, sep, i, j)
		if #r >= 24 then recAdd(r, "concat") end
		return r
	end
	ENV.table = tcopy
	-- Fallback: los VMs que hacen `o = o .. c(x)` construyen el payload caracter
	-- a caracter. Concatenar aqui es O(n^2) y en un payload de 40 KB eso son
	-- minutos, asi que se acumula en trozos atomicos (misma secuencia de chars,
	-- pero sin reescribir el string entero en cada paso).
	local acc = {}
	local accLen = 0
	local ACC_MAX = CFG.recover_acc or 262144
	local function flushAcc()
		if accLen >= 24 then recAdd(table.concat(acc), "chars") end
		acc = {}
		accLen = 0
	end
	recoverFlush = flushAcc
	scopy.char = function(...)
		local n = R.select("#", ...)
		local s = realChar(...)
		if n == 1 then
			accLen += 1
			acc[accLen] = s
			if accLen >= ACC_MAX then flushAcc() end
		elseif n >= 2 then
			recAdd(s, "char")
			if n >= 16 then flushAcc() end
		end
		return s
	end
end

-- probe mode: log global reads and calls of the non-hot functions only
if CFG.probe then
	local BACK = ENV
	TRACE_NAMES[BACK] = "ENV"
	for k, v in R.pairs(BACK) do
		if R.type(v) == "table" or R.type(v) == "function" then TRACE_NAMES[v] = R.tostring(k) end
	end
	local HOT = { buffer = true, bit32 = true, table = true, string = true, math = true, coroutine = true,
		unpack = true, setmetatable = true, select = true }
	ENV = R.setmetatable({}, {
		__index = function(_, k)
			local v = BACK[k]
			R.print("[get]", k, R.type(v))
			if HOT[k] then return v end
			local w = traceWrap(k, v)
			if w ~= v and R.type(w) ~= "nil" then TRACE_NAMES[w] = R.tostring(k) end
			return w
		end,
		__newindex = function(_, k, v)
			R.print("[set]", k, R.type(v))
			BACK[k] = v
		end,
	})
end

if CFG.trace then
	local BACK = ENV
	TRACE_NAMES[BACK] = "ENV"
	for k, v in R.pairs(BACK) do
		if R.type(v) == "table" or R.type(v) == "function" then TRACE_NAMES[v] = R.tostring(k) end
	end
	ENV = R.setmetatable({}, {
		__metatable = nil,
		__index = function(_, k)
			local v = BACK[k]
			R.print("[get]", k, R.type(v))
			local w = traceWrap(k, v)
			if w ~= v and R.type(w) ~= "nil" then TRACE_NAMES[w] = R.tostring(k) end
			return w
		end,
		__newindex = function(_, k, v)
			R.print("[set]", k, R.type(v))
			BACK[k] = v
		end,
	})
end

---------------------------------------------------------------------------
-- rendering
---------------------------------------------------------------------------
local present = {}
local used = {}
local names = {}
local nameCount = {}

local function sanitize(h)
	h = R.tostring(h or "v")
	h = R.gsub(h, "[^%w_]", "")
	if h == "" or R.match(h, "^%d") then h = "v" .. h end
	if not isIdent(h) then h = h .. "_" end
	return h
end

local function uniqueName(h)
	h = sanitize(h)
	nameCount[h] = (nameCount[h] or 0) + 1
	return nameCount[h] == 1 and h or (h .. nameCount[h])
end

local function scanBlock(block, fn)
	for _, s in block.lines do
		fn(s)
		if s.block then scanBlock(s.block, fn) end
	end
end

local markText
local function markProxy(id)
	local p = BYID[id]
	if not p then return end
	local info = INFO[p]
	if used[id] then return end
	used[id] = true
	if info.parent then markProxy(INFO[info.parent].id) end
	if info.text then markText(info.text) end
	if info.kind == "call" and info.stmt and present[info.stmt] then
		markText(info.stmt.call)
	end
end
function markText(text)
	for id in string.gmatch(text, "\1(%d+)\2") do
		markProxy(R.tonumber(id))
	end
	for fid in string.gmatch(text, "\3(%d+)\4") do
		local rec = FREC[R.tonumber(fid)]
		if rec and not rec.marked then
			rec.marked = true
			local function mark(s)
				if s.text then markText(s.text) end
				if s.call then markText(s.call) end
				if s.header then markText(s.header) end
			end
			scanBlock(rec.block, mark)
			if rec.alt then scanBlock(rec.alt, mark) end
		end
	end
end

local exprOf
local resolve

CHAIN.exprOf = function(p) return exprOf(p) end
function exprOf(p)
	local info = INFO[p]
	if info.kind == "name" then return info.name end
	if info.kind == "index" then return exprOf(info.parent) .. keySuffix(info.key) end
	if info.kind == "expr" then return resolve(info.text, info.indent or 0) end
	if info.kind == "call" then
		if info.var then return info.var end
		return resolve(info.stmt.call, info.indent or 0)
	end
	return "nil"
end

local renderBlock

function resolve(text, ind)
	-- The tree cannot nest deeper than this (see K.MAX_DEPTH_TREE); keep the
	-- rendered indentation in step so a trace that ran deep still produces a
	-- file a Luau compiler accepts.
	if ind > K.MAX_DEPTH_TREE then ind = K.MAX_DEPTH_TREE end
	-- A proxy's expression can itself hold tokens (`inst[prop.Name]` puts the
	-- proxy for prop.Name into the key suffix) and a gsub replacement is not
	-- scanned again. Resolving the whole text over and over to reach them is
	-- wrong: the rendered body of a function token is multi-line, `k` below
	-- counts the tabs of the line the token sits on, so a second pass over
	-- already-rendered text indents it again -- and again. Here the nested
	-- expression alone is resolved, as deep as it goes (a bound, in case a
	-- proxy ever refers to itself).
	K.resolving += 1
	if K.resolving > 12 then
		K.resolving -= 1
		return text
	end
	local out = resolvePass(text, ind)
	K.resolving -= 1
	return out
end
-- Splits a function body recorded twice (the run went through it with a
-- truthy and with a falsy first parameter) into `if st then ... else ... end`,
-- keeping the shared head and tail outside the branch. Big enough to need its
-- own frame: the chunk is at the 200-local limit.
function mergeAlt(rec, ind, k)
	local lines = {}
	local a, b = {}, {}
	local was = CHAIN.markers
	CHAIN.markers = false
	renderBlock(rec.block, ind + k + 1, a)
	renderBlock(rec.alt, ind + k + 1, b)
	CHAIN.markers = was
	local pad = R.rep("\t", ind + k + 1)
	local function starts(t, i) -- a statement starts on line i (or the block ends)
		local l = t[i]
		return l == nil or (R.sub(l, 1, #pad) == pad and R.byte(l, #pad + 1) ~= 9
			and not R.match(l, "^%s*[%)}]") and not R.match(l, "^%s*end%f[%W]")
			and not R.match(l, "^%s*else"))
	end
	local p = 0
	local common = 0
	while a[common + 1] ~= nil and a[common + 1] == b[common + 1] do
		common += 1
		if starts(a, common + 1) and starts(b, common + 1) then p = common end
	end
	local s = 0
	common = 0
	while common < #a - p and common < #b - p and a[#a - common] == b[#b - common] do
		common += 1
		if starts(a, #a - common + 1) and starts(b, #b - common + 1) then s = common end
	end
	for i = 1, p do R.insert(lines, a[i]) end
	local st = rec.params[1]
	local function shifted(t)
		local out = {}
		for i = p + 1, #t - s do R.insert(out, "\t" .. (R.gsub(t[i], "\n", "\n\t"))) end
		return out
	end
	local sa, sb = shifted(a), shifted(b)
	if #sa > 0 then
		R.insert(lines, pad .. "if " .. st .. " then")
		for _, l in sa do R.insert(lines, l) end
		if #sb > 0 then
			R.insert(lines, pad .. "else")
			for _, l in sb do R.insert(lines, l) end
		end
		R.insert(lines, pad .. "end")
	elseif #sb > 0 then
		R.insert(lines, pad .. "if not " .. st .. " then")
		for _, l in sb do R.insert(lines, l) end
		R.insert(lines, pad .. "end")
	end
	for i = #a - s + 1, #a do R.insert(lines, a[i]) end
	return lines
end

function resolvePass(text, ind)
	text = R.gsub(text, "\1(%d+)\2", function(id)
		local p = BYID[R.tonumber(id)]
		if not p then return "nil" end
		INFO[p].indent = ind
		local e = exprOf(p)
		if R.find(e, "\1", 1, true) or R.find(e, "\3", 1, true) then e = resolve(e, ind) end
		return e
	end)
	local src = text
	text = R.gsub(text, "()\3(%d+)\4", function(pos, fid)
		local rec = FREC[R.tonumber(fid)]
		-- a function inside a multi-line table sits deeper than the statement
		local k = 0
		local ls = 1
		for i = pos - 1, 1, -1 do
			if R.byte(src, i) == 10 then ls = i + 1 break end
		end
		if ls > 1 then
			while R.byte(src, ls + k) == 9 do k += 1 end
		end
		-- A function token expands to its recorded body, and that body can hold
		-- tokens again (a callback recorded inside a callback, or a block that a
		-- `break` left open). Expanding forever is what pushed `4k dtc` to 1254
		-- levels of indentation. Past the bound the body is not repeated: the
		-- depth it would take to show it is not something the trace can vouch
		-- for anyway.
		if K.fnest >= K.MAX_FN_NEST then
			return "function(" .. R.concat(rec.params, ", ") .. ") --[[ ... ]] end"
		end
		K.fnest += 1
		local lines
		if rec.alt then
			-- two runs (truthy / false): shared lines stay outside the if
			lines = mergeAlt(rec, ind, k)
		else
			lines = {}
			renderBlock(rec.block, ind + k + 1, lines)
		end
		local head = { "function(" .. R.concat(rec.params, ", ") .. ")" }
		R.insert(lines, 1, head[1])
		R.insert(lines, R.rep("\t", ind + k) .. "end")
		K.fnest -= 1
		return R.concat(lines, "\n")
	end)
	return text
end

-- statement markers for fold.py: "--@<lines> <chain>" before each statement
-- (<lines> = how many output lines the statement takes)
-- physical lines already in `out` (entries that hold "\n" count for more than
-- one). Counting them per marker meant walking every line of every enclosing
-- block, so a deeply nested script paid lines x depth; the counter keeps
-- render linear in the size of the output.
local LINES = setmetatable({}, { __mode = "k" })
local function pushLine(out, s)
	R.insert(out, s)
	local n = 1
	for _ in string.gmatch(s, "\n") do n += 1 end
	LINES[out] = (LINES[out] or 0) + n
end

function renderBlock(block, ind, out)
	if ind > K.MAX_DEPTH_TREE then ind = K.MAX_DEPTH_TREE end
	local pad = R.rep("\t", ind)
	for _, s in block.lines do
		local mark = CHAIN.markers and #out + 1
		local markLines
		if mark then
			markLines = LINES[out] or 0
			R.insert(out, false)
			LINES[out] = markLines + 1
		end
		if s.header then
			if ind >= K.MAX_DEPTH_TREE then
				-- Deeper than any script nests: the trace's own bookkeeping
				-- (loops left open by a `break`, bodies recorded inside
				-- bodies) must not turn into 1000 levels of Luau nesting,
				-- which no compiler parses. The statements are all kept, one
				-- level up, with a note saying what was flattened.
				pushLine(out, pad .. "-- [catlog] block flattened here: " .. resolve(s.header, ind))
				renderBlock(s.block, ind, out)
			else
				pushLine(out, pad .. resolve(s.header, ind))
				renderBlock(s.block, ind + 1, out)
				pushLine(out, pad .. "end")
			end
		elseif s.call then
			local p = s.res
			local info = p and INFO[p]
			if info and info.var then
				pushLine(out, pad .. "local " .. info.var .. " = " .. resolve(s.call, ind))
			else
				pushLine(out, pad .. resolve(s.call, ind))
			end
		else
			pushLine(out, pad .. resolve(s.text, ind))
		end
		if mark then
			local n = (LINES[out] or 0) - markLines - 1
			out[mark] = pad .. "--@" .. n .. " " .. (s.chain or "")
			LINES[out] = markLines + 1 + n
		end
	end
end

local function render()
	CHAIN.markers = CFG.fold ~= false and CHAIN.pf ~= nil
	-- which call statements survived into the output
	local function collect(block)
		for _, s in block.lines do
			if s.call then present[s] = true end
			if s.block then collect(s.block) end
		end
	end
	collect(ROOT)
	for _, rec in FREC do
		collect(rec.block)
		if rec.alt then collect(rec.alt) end
	end
	-- mark everything referenced from the output
	scanBlock(ROOT, function(s)
		if s.text then markText(s.text) end
		if s.call then markText(s.call) end
		if s.header then markText(s.header) end
	end)
	-- give locals to results that are referenced (in creation order)
	for id = 1, nextId do
		local p = BYID[id]
		local info = INFO[p]
		if info.kind == "call" and info.stmt and present[info.stmt] and (used[id] or info.forceVar) then
			info.var = uniqueName(info.hint)
		end
	end
	local out = {}
	renderBlock(ROOT, 0, out)
	return R.concat(out, "\n")
end

---------------------------------------------------------------------------
-- run
---------------------------------------------------------------------------
---------------------------------------------------------------------------
-- The executor surface (deobf/executor.luau): everything an executor adds on
-- top of Roblox - UNC globals, crypt, drawing, websocket, file system,
-- console, closures/reflection, instance helpers. Instances still go through
-- this runtime's proxies, so the trace keeps recording what the script does.
---------------------------------------------------------------------------
TRAMP_ENV = ENV
for _, t in TRAMPS do R.setfenv(t, ENV) end
-- the run section is a function so its locals get a fresh register frame:
-- the top-level chunk is at the 200-local limit (Studio enforces it)
-- getgenv()/_G/shared are the script's own global table in an executor: a
-- script that snapshots them with rawget (_G.rawget, _G.type, ...) must find
-- the functions as REAL keys, not only behind __index. Refreshed just before
-- the script runs, once the whole executor surface exists.
local function snapshotGenvKeys()
	local function fill(tbl)
		-- The keys go in silently, and the shadow has to be told about them:
		-- it is what CHAIN.syncGenv diffs against. Filling only `tbl` left the
		-- shadow empty, so the first statement the script ran found ~150
		-- "new" keys in _G/shared/getgenv() and emitted them as if the script
		-- had assigned them. That is harness bookkeeping, not the script's
		-- code, and it has no place in the output.
		local shadow = CHAIN.genvShadow[tbl]
		for k, v in R.next, ENV do
			if R.rawget(tbl, k) == nil then
				R.rawset(tbl, k, v)
				if shadow then shadow[k] = v end
			end
		end
	end
	fill(GENV)
	fill(E._G)
	fill(E.shared)
end

local function runMain()
snapshotGenvKeys()
local chunk, cerr = R.loadstring(__SOURCE, "=Script")
local status
if not chunk then
	status = "compile error: " .. R.tostring(cerr)
else
	if CFG.prelude then
		-- --cfg prelude=CODE: runs first (not traced); G = _G, genv = getgenv(),
		-- e.g. "rawset(G, 'webhook', 'x')" for scripts that read settings,
		-- "setprop(game, 'PlaceId', 1)" for properties of engine objects
		local pf = R.loadstring(CFG.prelude, "=prelude")
		R.setfenv(pf, { G = E._G, genv = GENV, rawset = R.rawset, shared = E.shared, game = E.game, env = E,
			setprop = function(p, k, v) INFO[p].props[k] = v end })
		pf()
		-- the prelude's own writes are setup, not script behaviour
		for t, shadow in R.next, CHAIN.genvShadow or {} do
			for k, v in R.next, t do shadow[k] = v end
		end
	end
	-- ---------------------------------------------------------------------
	-- Stateful Roblox surface (anti-tamper corpus).
	-- Every check in that corpus does: call the API, then read the
	-- consequence back (AddTag -> GetTagged, WriteVoxels -> ReadVoxels,
	-- SetProperty -> GetProperty). Recording the call is not enough: the
	-- returned placeholder is not the object that was written, so the
	-- comparison fails and the script reports a detection. These implement
	-- the documented behaviour, keyed on the object identity used here.
	-- Nothing fakes a verdict; anything not implemented still fails honestly.
	-- ---------------------------------------------------------------------
	local ST = { tags = {}, mem = {}, encrypted = {}, encryptedOrder = {}, voxels = {}, props = {} }
	local function sid(x) return R.tostring(x) end

	CHAIN.stateful = {}
	local function patch(class, impls)
		for name, fn in R.pairs(impls) do
			CHAIN.stateful[class .. "." .. name] = fn
		end
	end

	patch("CollectionService", {
		AddTag = function(self, instance, tag)
			if R.type(tag) ~= "string" then R.error("AddTag expects a string tag", 2) end
			ST.tags[tag] = ST.tags[tag] or {}
			ST.tags[tag][sid(instance)] = instance
		end,
		RemoveTag = function(self, instance, tag)
			if ST.tags[tag] then ST.tags[tag][sid(instance)] = nil end
		end,
		GetTagged = function(self, tag)
			local out = {}
			for _, inst in R.pairs(ST.tags[tag] or {}) do R.insert(out, inst) end
			return out
		end,
		GetTags = function(self, instance)
			local out = {}
			for tag, set in R.pairs(ST.tags) do
				if set[sid(instance)] then R.insert(out, tag) end
			end
			return out
		end,
		HasTag = function(self, instance, tag)
			return ST.tags[tag] ~= nil and ST.tags[tag][sid(instance)] ~= nil
		end,
		GetAllTags = function(self)
			local out = {}
			for tag in R.pairs(ST.tags) do R.insert(out, tag) end
			return out
		end,
	})

	patch("Players", {
		-- The offline world starts with no connected clients; return a real empty
		-- array just as Players:GetPlayers() does in a zero-player server.
		GetPlayers = function(self) return {} end,
	})

	patch("MemStorageService", {
		SetItem = function(self, key, value) ST.mem[R.tostring(key)] = R.tostring(value) end,
		GetItem = function(self, key) return ST.mem[R.tostring(key)] end,
		RemoveItem = function(self, key) ST.mem[R.tostring(key)] = nil end,
		GetKeys = function(self)
			local out = {}
			for k in R.pairs(ST.mem) do R.insert(out, k) end
			return out
		end,
	})

	patch("ContentProvider", {
		RegisterEncryptedAsset = function(self, assetId, key)
			if type(assetId) ~= "string" or type(key) ~= "string" then
				R.error("RegisterEncryptedAsset expects two strings", 2)
			end
			if ST.encrypted[assetId] == nil then
				ST.encrypted[assetId] = 0
				R.insert(ST.encryptedOrder, assetId)
			end
			ST.encrypted[assetId] = ST.encrypted[assetId] + 1
		end,
		UnregisterEncryptedAsset = function(self, assetId)
			if ST.encrypted[assetId] then
				ST.encrypted[assetId] = ST.encrypted[assetId] - 1
				if ST.encrypted[assetId] <= 0 then
					ST.encrypted[assetId] = nil
					for i, v in R.ipairs(ST.encryptedOrder) do
						if v == assetId then table.remove(ST.encryptedOrder, i) break end
					end
				end
			end
		end,
		ListEncryptedAssets = function(self) return table.clone(ST.encryptedOrder) end,
	})

	local function vkey(x, y, z) return x .. "," .. y .. "," .. z end
	local function matAir() return enumItem("Material", "Air") end
	-- components of a vector argument: real vector, or a proxy when the
	-- expression was not constant (the number is then the plausible default)
	local function v3(v, dx, dy, dz)
		if v == nil then return dx, dy, dz end
		-- real Vector3 (native vector) or a proxy: read the components
		local tt = R.typeof(v)
		if tt == "vector" or tt == "Vector3" then
			local ok, a, b, c2 = R.pcall(function() return v.X, v.Y, v.Z end)
			if ok and R.type(a) == "number" then return a, b, c2 end
		end
		local function c(k, d)
			local ok, r = R.pcall(function() return v[k] end)
			if ok and R.type(r) == "number" then return r end
			return d
		end
		return c("X", dx), c("Y", dy), c("Z", dz)
	end
	patch("Region3", {
		ExpandToGrid = function(region, resolution)
			local cx, cy, cz = v3(region.CFrame.Position, 0, 0, 0)
			local sx, sy, sz = v3(region.Size, 0, 0, 0)
			local rx, ry, rz = resolution, resolution, resolution
			if R.type(resolution) ~= "number" then rx, ry, rz = v3(resolution, 4, 4, 4) end
			if rx == 0 or ry == 0 or rz == 0 then R.error("resolution must be non-zero", 2) end
			local lx, ly, lz = math.floor((cx-sx/2)/rx)*rx, math.floor((cy-sy/2)/ry)*ry, math.floor((cz-sz/2)/rz)*rz
			local hx, hy, hz = math.ceil((cx+sx/2)/rx)*rx, math.ceil((cy+sy/2)/ry)*ry, math.ceil((cz+sz/2)/rz)*rz
			local vc = R.rawget(E, "Vector3")
			return R.rawget(E, "Region3").new(vc.new(lx,ly,lz), vc.new(hx,hy,hz))
		end,
	})
	patch("Terrain", {
		CopyRegion = function(self, region)
			-- Copy the selected cells into a detached TerrainRegion value. The
			-- voxel snapshot is kept with the returned Instance (rather than
			-- returning an empty placeholder merely to satisfy typeof()).
			local cx, cy, cz = v3(region.CFrame.Position, 0, 0, 0)
			local sx, sy, sz = v3(region.Size, 0, 0, 0)
			local minx, miny, minz = cx-sx/2, cy-sy/2, cz-sz/2
			local x0, y0, z0 = math.floor(minx/4), math.floor(miny/4), math.floor(minz/4)
			local x1, y1, z1 = math.ceil((cx+sx/2)/4)-1, math.ceil((cy+sy/2)/4)-1, math.ceil((cz+sz/2)/4)-1
			local vc = R.rawget(E, "Vector3int16")
			local v3c = R.rawget(E, "Vector3")
			local copied = newP({ kind = "name", tname = "Instance", hint = "TerrainRegion",
				className = "TerrainRegion", created = true, kids = {}, props = {
					Name = "TerrainRegion", IsSmooth = true, ExtentsMin = vc.new(x0,y0,z0),
					ExtentsMax = vc.new(x1,y1,z1), SizeInCells = v3c.new(x1-x0+1,y1-y0+1,z1-z0+1),
				} })
			INFO[copied].terrainSnapshot = {}
			for x=x0,x1 do for y=y0,y1 do for z=z0,z1 do
				local v = ST.voxels[vkey(x,y,z)]
				if v then INFO[copied].terrainSnapshot[vkey(x,y,z)] = { material=v.material, occupancy=v.occupancy }
				else INFO[copied].terrainSnapshot[vkey(x,y,z)] = { material=matAir(), occupancy=0 } end
			end end end
			return copied
		end,
		WorldToCell = function(self, position)
			local x, y, z = v3(position, 0, 0, 0)
			local ctor = R.rawget(E, "Vector3int16")
			return ctor.new(math.floor(x / 4), math.floor(y / 4), math.floor(z / 4))
		end,
		WorldToCellPreferSolid = function(self, position)
			local x, y, z = v3(position, 0, 0, 0)
			local ctor = R.rawget(E, "Vector3int16")
			return ctor.new(math.floor(x / 4), math.floor(y / 4), math.floor(z / 4))
		end,
		WorldToCellPreferEmpty = function(self, position)
			local x, y, z = v3(position, 0, 0, 0)
			local ctor = R.rawget(E, "Vector3int16")
			return ctor.new(math.floor(x / 4), math.floor(y / 4), math.floor(z / 4))
		end,
		ReadVoxelChannels = function(self, region, resolution, channels)
			local read = CHAIN.stateful["Terrain.ReadVoxels"]
			local materials, occupancies = read(self, region, resolution)
			local out = { Size = materials.Size }
			for _, channel in R.ipairs(channels or {}) do
				if channel == "SolidMaterial" then out[channel] = materials
				elseif channel == "SolidOccupancy" then out[channel] = occupancies
				else R.error("Invalid voxel channel: " .. R.tostring(channel), 2) end
			end
			return out
		end,
		GetCell = function(self, x, y, z)
			local v = ST.voxels[vkey(x, y, z)]
			if v then return v.material, v.occupancy end
			return matAir(), 0
		end,
		FillBlock = function(self, cf, size, material)
			local pos = cf.Position
			local px, py, pz = v3(pos, 0, 0, 0)
			local sx, sy, sz = v3(size, 4, 4, 4)
			local hx, hy, hz = sx / 2, sy / 2, sz / 2
			local x0 = math.floor((px - hx) / 4)
			local y0 = math.floor((py - hy) / 4)
			local z0 = math.floor((pz - hz) / 4)
			local x1 = math.floor((px + hx) / 4)
			local y1 = math.floor((py + hy) / 4)
			local z1 = math.floor((pz + hz) / 4)
			for x = x0, x1 do
				for y = y0, y1 do
					for z = z0, z1 do
						ST.voxels[vkey(x, y, z)] = {
							material = material,
							occupancy = material == matAir() and 0 or 1 }
					end
				end
			end
		end,
		WriteVoxels = function(self, region, resolution, materials, occupancies)
			local minx, miny, minz = v3(region.CFrame.Position, 0, 0, 0)
			local wx, wy, wz = v3(region.Size, 0, 0, 0)
			minx, miny, minz = minx - wx / 2, miny - wy / 2, minz - wz / 2
			for x, plane in R.ipairs(materials) do
				for y, row in R.ipairs(plane) do
					for z, m in R.ipairs(row) do
						if m ~= nil then
							local cx = math.floor((minx + (x - 0.5) * resolution) / 4)
							local cy = math.floor((miny + (y - 0.5) * resolution) / 4)
							local cz = math.floor((minz + (z - 0.5) * resolution) / 4)
							local o = occupancies[x] and occupancies[x][y] and occupancies[x][y][z]
							ST.voxels[vkey(cx, cy, cz)] = { material = m, occupancy = o or 0 }
						end
					end
				end
			end
		end,
		ReadVoxels = function(self, region, resolution)
			local rx, ry, rz = v3(region.Size, 4, 4, 4)
			local nx = math.max(1, math.ceil(rx / resolution))
			local ny = math.max(1, math.ceil(ry / resolution))
			local nz = math.max(1, math.ceil(rz / resolution))
			local cx, cy, cz = v3(region.CFrame.Position, 0, 0, 0)
			local minx, miny, minz = cx-rx/2, cy-ry/2, cz-rz/2
			local function cell(x, y, z)
				local vx = math.floor((minx + (x - 0.5) * resolution) / 4)
				local vy = math.floor((miny + (y - 0.5) * resolution) / 4)
				local vz = math.floor((minz + (z - 0.5) * resolution) / 4)
				return ST.voxels[vkey(vx, vy, vz)]
			end
			local function grid(fn)
				local a = {}
				for x = 1, nx do
					a[x] = {}
					for y = 1, ny do
						a[x][y] = {}
						for z = 1, nz do a[x][y][z] = fn(x, y, z) end
					end
				end
				local pv = R.rawget(E, "Vector3")
				a.Size = pv and pv.new(nx, ny, nz) or nil
				return a
			end
			return grid(function(x, y, z)
					local v = cell(x, y, z)
					return v and v.material or matAir()
				end),
				grid(function(x, y, z)
					local v = cell(x, y, z)
					return v and v.occupancy or 0
				end)
		end,
	})

	patch("StyleRule", {
		SetProperty = function(self, name, value)

			ST.props[sid(self)] = ST.props[sid(self)] or {}
			ST.props[sid(self)][name] = value
		end,
		GetProperty = function(self, name)
			-- the value is handed back exactly as it was set: a datatype comes
			-- back as its real value, so `== Color3.new(1, 0, 0)` is true
			local t = ST.props[sid(self)]
			local v = t and t[name]
			if v == nil then return nil end
			local real = isP(v) and REALV[v] or v
			return real
		end,
		GetProperties = function(self) return table.clone(ST.props[sid(self)] or {}) end,
	})

	patch("StyleSheet", {
		InsertStyleRule = function(self, rule)
			local key = "sheet:" .. sid(self)
			ST.props[key] = ST.props[key] or {}
			R.insert(ST.props[key], rule)
		end,
		GetStyleRules = function(self) return table.clone(ST.props["sheet:" .. sid(self)] or {}) end,
	})


	-- ReflectionService: the class metadata the engine already carries, exposed the
-- way Roblox exposes it. Not a stub: every name comes from API.classes, which
-- is the same table the runtime uses to answer property and method lookups.
do
	local SCT = {}
	SCT.__index = SCT
	SCT.__tostring = function(self)
		return "SecurityCapabilities(" .. R.tostring(self.RobloxScript) .. ")"
	end
	local current = R.setmetatable({ RobloxScript = 0, Roblox = 0, Plugin = 0, LocalUser = 0,
		RobloxSecurity = 0, NotAccessibleSecurity = 0, None = 0 }, SCT)
	local SCAPI = {}
	SCAPI.__index = SCAPI
	SCAPI.fromCurrent = function() return current end
	SCAPI.new = function(...)
		local caps = { RobloxScript = 0, Roblox = 0, Plugin = 0, LocalUser = 0,
			RobloxSecurity = 0, NotAccessibleSecurity = 0, None = 0 }
		for _, name in R.ipairs({ ... }) do
			if R.type(name) == "string" then caps[name] = 1 end
		end
		return R.setmetatable(caps, SCT)
	end
	SCAPI.set = SCAPI.new
	SCAPI.__call = SCT.__call
	E.SecurityCapabilities = R.setmetatable({}, SCAPI)
	E.SecurityCapabilities.__index = function(_, k) return SCAPI[k] end
	-- so that `SecurityCapabilities.fromCurrent()` works both as a call and as
	-- a field access
	E.SecurityCapabilities = R.setmetatable({ fromCurrent = SCAPI.fromCurrent, new = SCAPI.new }, SCAPI)

	local function collectProps(cls, out, seen)
		local guard = 0
		while cls and guard < 32 do
			guard += 1
			local c = API.classes[cls]
			if not c then break end
			for name, vt in R.pairs(c.p) do
				if not out[name] then
					out[name] = R.type(vt) == "string" and vt or "Variant"
				end
			end
			cls = c.super
		end
		return out
	end
	local function collectMembers(cls, field, out)
		local guard = 0
		while cls and guard < 32 do
			guard += 1
			local c = API.classes[cls]
			if not c then break end
			for name in R.pairs(c[field]) do out[name] = true end
			cls = c.super
		end
		return out
	end
	local function sortedNames(set)
		local list = {}
		for name in R.pairs(set) do R.insert(list, name) end
		R.sort(list)
		return list
	end
	patch("ReflectionService", {
		-- getters, in Roblox's spelling (no `Get`)
		GetClasses = function() return sortedNames(API.classes) end,
		GetPropertiesOfClass = function(self, cls, opts)
			if R.type(cls) ~= "string" then return {} end
			local props = collectProps(cls, {})
			local out = {}
			for name, vt in R.pairs(props) do
				R.insert(out, { Name = name, PropertyType = vt, Scriptability = "ReadWrite",
					Security = { RobloxScript = 0, Roblox = 0, Plugin = 0, LocalUser = 0,
						RobloxSecurity = 0, NotAccessibleSecurity = 0, None = 0 } })
			end
			R.sort(out, function(a, b) return a.Name < b.Name end)
			return out
		end,
		GetMethodsOfClass = function(self, cls)
			if R.type(cls) ~= "string" then return {} end
			local out = {}
			for name in R.pairs(collectMembers(cls, "m", {})) do
				R.insert(out, { Name = name, ReturnType = { Name = "Variant" },
					Parameters = {}, Security = { None = 0 } })
			end
			R.sort(out, function(a, b) return a.Name < b.Name end)
			return out
		end,
		GetEventsOfClass = function(self, cls)
			if R.type(cls) ~= "string" then return {} end
			local out = {}
			for name in R.pairs(collectMembers(cls, "e", {})) do
				R.insert(out, { Name = name, Parameters = {}, Security = { None = 0 } })
			end
			R.sort(out, function(a, b) return a.Name < b.Name end)
			return out
		end,
		GetSuperclass = function(self, cls)
			local c = API.classes[cls]
			return c and c.super or nil
		end,
		GetClassExists = function(self, cls) return API.classes[cls] ~= nil end,
		GetProperties = function(self, inst)
			local cls = isP(inst) and INFO[inst].className or nil
			return cls and { cls } or {}
		end,
		GetPropertyInfo = function(self, cls, name)
			if R.type(cls) ~= "string" then return nil end
			local vt = propType(cls, name)
			return vt and { Name = name, PropertyType = vt } or nil
		end,
		GetMethodInfo = function(self, cls, name)
			if R.type(cls) ~= "string" then return nil end
			return memberKind(cls, name) == "method" and { Name = name } or nil
		end,
	})
end

patch("Instance", {
		-- Roblox hands back an opaque hex string; the id is stable per instance
		GetDebugId = function(self, scopeLength)
			local k = R.tostring(self)
			if DEBIDS[k] == nil then
				DEBIDS[k] = R.fmt("%08x%08x", #k + 0x5f3759df, (DEBIDS.n or 0) + 0x2545f491)
				DEBIDS.n = (DEBIDS.n or 0) + 1
			end
			return DEBIDS[k]
		end,
		SetAttribute = function(self, name, value)
			if R.type(name) ~= "string" then R.error("SetAttribute expects a string", 2) end
			attrStore(self)[name] = value
		end,
		GetAttribute = function(self, name) return attrStore(self)[R.tostring(name)] end,
		GetAttributes = function(self) return table.clone(attrStore(self)) end,
		HasAttribute = function(self, name) return attrStore(self)[R.tostring(name)] ~= nil end,
		ClearAllAttributes = function(self) ATTRS[R.tostring(self)] = {} end,
	})


	-- Raycast against the parts the script created. The result is a real
	-- RaycastResult: Instance, Position, Normal, Distance, Material.
	patch("WorldRoot", {
		Raycast = function(self, origin, direction, params)
			local ox, oy, oz = v3(origin, 0, 0, 0)
			local dx, dy, dz = v3(direction, 0, 0, 1)
			local len = math.sqrt(dx * dx + dy * dy + dz * dz)
			if len == 0 then return nil end
			dx, dy, dz = dx / len, dy / len, dz / len
			local best, bestT = nil, math.huge
			for _, part in R.pairs(WORLD_PARTS) do
				if not INFO[part] or not INFO[part].destroyed then
					local pos = partPos(part)
					local sx, sy, sz = v3(INFO[part].props.Size, 4, 4, 4)
					if pos ~= nil then
						local px, py, pz = v3(pos, 0, 0, 0)
						-- slab test against the axis-aligned box
						local t0, t1 = 0, math.huge
						local hit = true
						for axis = 1, 3 do
							local o = axis == 1 and ox or (axis == 2 and oy or oz)
							local d = axis == 1 and dx or (axis == 2 and dy or dz)
							local c = axis == 1 and px or (axis == 2 and py or pz)
							local h = axis == 1 and sx / 2 or (axis == 2 and sy / 2 or sz / 2)
							if math.abs(d) < 1e-9 then
								if o < c - h or o > c + h then hit = false break end
							else
								local a1, a2 = (c - h - o) / d, (c + h - o) / d
								if a1 > a2 then a1, a2 = a2, a1 end
								if a1 > t0 then t0 = a1 end
								if a2 < t1 then t1 = a2 end
								if t0 > t1 then hit = false break end
							end
						end
						if hit and t0 < bestT then best, bestT = part, t0 end
					end
				end
			end
			if best == nil then return nil end
			local px, py, pz = v3(partPos(best), 0, 0, 0)
			local res = {
				Instance = best,
				Position = R.rawget(E, "Vector3").new(ox + dx * bestT, oy + dy * bestT, oz + dz * bestT),
				Normal = R.rawget(E, "Vector3").new(0, 0, -1),
				Distance = bestT,
				Material = INFO[best].props.Material or enumItem("Material", "Plastic"),
			}
			return res
		end,
		GetPartBoundsInBox = function(self, cf, size, params)
			local out = {}
			local cx, cy, cz = v3(cf and cf.Position, 0, 0, 0)
			local qx, qy, qz = v3(size, 4, 4, 4)
			local pi = INFO[params]
			if not pi then
				for proxy, real in R.next, REALV do
					if R.rawequal(real, params) then pi = INFO[proxy]; break end
				end
			end
			local filterType = pi and pi.props.FilterType or (params and params.FilterType)
			local filterList = pi and pi.props.FilterDescendantsInstances or (params and params.FilterDescendantsInstances)
			local fi = isP(filterType) and INFO[filterType]
			local include = (fi and fi.props.Name == "Include") or R.find(R.tostring(filterType), "Include", 1, true) ~= nil
			local function allowed(candidate)
				if INFO[candidate] and INFO[candidate].props.CanQuery == false then return false end
				if type(filterList) ~= "table" then return true end
				local found = false
				for _, root in R.ipairs(filterList) do
					if root == candidate or (REALV[candidate] ~= nil and R.rawequal(root, REALV[candidate])) then found = true break end
				end
				return include and found or (not include and not found)
			end
			for _, part in R.pairs(WORLD_PARTS) do
				local pos = partPos(part)
				if pos ~= nil and not (INFO[part] and INFO[part].destroyed) and allowed(part) then
					local px, py, pz = v3(pos, 0, 0, 0)
					local sx, sy, sz = v3(INFO[part].props.Size, 4, 4, 4)
					if math.abs(px - cx) <= (qx + sx) / 2 and math.abs(py - cy) <= (qy + sy) / 2
						and math.abs(pz - cz) <= (qz + sz) / 2 then R.insert(out, part) end
				end
			end
			return out
		end,
		GetPartsInPart = function(self, part, params)
			local out = {}
			local pos = partPos(part)
			if pos == nil then return out end
			local ax, ay, az = v3(pos, 0, 0, 0)
			local asx, asy, asz = v3(INFO[part].props.Size, 4, 4, 4)
			local ashape = INFO[part].props.Shape
			local ashapeName = isP(ashape) and INFO[ashape].props.Name or "Block"
			local pi = INFO[params]
			if not pi then
				for proxy, real in R.next, REALV do
					if R.rawequal(real, params) then pi = INFO[proxy]; break end
				end
			end
			local filterType = pi and pi.props.FilterType or (params and params.FilterType)
			local filterList = pi and pi.props.FilterDescendantsInstances or (params and params.FilterDescendantsInstances)
			local fi = isP(filterType) and INFO[filterType]
			local include = (fi and fi.props.Name == "Include") or R.find(R.tostring(filterType), "Include", 1, true) ~= nil
			local function allowed(candidate)
				if INFO[candidate] and INFO[candidate].props.CanQuery == false then return false end
				if type(filterList) ~= "table" then return true end
				local found = false
				for _, root in R.ipairs(filterList) do
					if root == candidate or (REALV[candidate] ~= nil and R.rawequal(root, REALV[candidate])) then found = true break end
				end
				return include and found or (not include and not found)
			end
			local function overlaps(candidate)
				local bp = partPos(candidate)
				if bp == nil then return false end
				local bx, by, bz = v3(bp, 0, 0, 0)
				local bsx, bsy, bsz = v3(INFO[candidate].props.Size, 4, 4, 4)
				local bshape = INFO[candidate].props.Shape
				local bshapeName = isP(bshape) and INFO[bshape].props.Name or "Block"
				if ashapeName == "Ball" and bshapeName ~= "Ball" then
					local dx = math.max(math.abs(bx - ax) - bsx / 2, 0)
					local dy = math.max(math.abs(by - ay) - bsy / 2, 0)
					local dz = math.max(math.abs(bz - az) - bsz / 2, 0)
					local r = math.min(asx, asy, asz) / 2
					return dx * dx + dy * dy + dz * dz <= r * r
				elseif bshapeName == "Ball" and ashapeName ~= "Ball" then
					local dx = math.max(math.abs(bx - ax) - asx / 2, 0)
					local dy = math.max(math.abs(by - ay) - asy / 2, 0)
					local dz = math.max(math.abs(bz - az) - asz / 2, 0)
					local r = math.min(bsx, bsy, bsz) / 2
					return dx * dx + dy * dy + dz * dz <= r * r
				elseif ashapeName == "Ball" and bshapeName == "Ball" then
					local r = (math.min(asx, asy, asz) + math.min(bsx, bsy, bsz)) / 2
					return (bx-ax)^2 + (by-ay)^2 + (bz-az)^2 <= r*r
				end
				return math.abs(bx-ax) <= (asx+bsx)/2 and math.abs(by-ay) <= (asy+bsy)/2
					and math.abs(bz-az) <= (asz+bsz)/2
			end
			for _, other in R.pairs(WORLD_PARTS) do
				if other ~= part and not (INFO[other] and INFO[other].destroyed) and allowed(other) and overlaps(other) then
					R.insert(out, other)
				end
			end
			return out
		end,
		Shapecast = function(self, part, direction, params)
			local pos = partPos(part)
			if pos == nil then return nil end
			local ox, oy, oz = v3(pos, 0, 0, 0)
			local dx, dy, dz = v3(direction, 0, 0, 0)
			local len = math.sqrt(dx*dx + dy*dy + dz*dz)
			if len == 0 then return nil end
			local sx, sy, sz = v3(INFO[part].props.Size, 4, 4, 4)
			local pi = INFO[params]
			if not pi then
				for proxy, real in R.next, REALV do
					if R.rawequal(real, params) then pi = INFO[proxy]; break end
				end
			end
			local filterType = pi and pi.props.FilterType or (params and params.FilterType)
			local filterList = pi and pi.props.FilterDescendantsInstances or (params and params.FilterDescendantsInstances)
			local fi = isP(filterType) and INFO[filterType]
			local include = (fi and fi.props.Name == "Include") or R.find(R.tostring(filterType), "Include", 1, true) ~= nil
			local function allowed(candidate)
				if type(filterList) ~= "table" then return true end
				local found = false
				for _, root in R.ipairs(filterList) do
					if root == candidate or (REALV[candidate] ~= nil and R.rawequal(root, REALV[candidate])) then found = true break end
				end
				return include and found or (not include and not found)
			end
			local best, bestT, normal = nil, math.huge, nil
			for _, other in R.pairs(WORLD_PARTS) do
				local op = partPos(other)
				if other ~= part and op and allowed(other) and not (INFO[other] and INFO[other].destroyed) then
					local bx, by, bz = v3(op, 0, 0, 0)
					local bsx, bsy, bsz = v3(INFO[other].props.Size, 4, 4, 4)
					local hx, hy, hz = (sx+bsx)/2, (sy+bsy)/2, (sz+bsz)/2
					-- Roblox shapecasts do not report parts already intersecting
					-- the cast shape at its starting pose.
					local initiallyOverlapping = math.abs(ox-bx) <= hx and math.abs(oy-by) <= hy and math.abs(oz-bz) <= hz
					if not initiallyOverlapping then
						local t0, t1, hit, hitNormal = 0, len, true, nil
						for axis = 1, 3 do
							local o = axis == 1 and ox or (axis == 2 and oy or oz)
							local d = axis == 1 and dx or (axis == 2 and dy or dz)
							local c = axis == 1 and bx or (axis == 2 and by or bz)
							local h = axis == 1 and hx or (axis == 2 and hy or hz)
							if math.abs(d) < 1e-9 then
								if o < c-h or o > c+h then hit = false break end
							else
							local tA, tB = (c-h-o)/d, (c+h-o)/d
							local nA = axis == 1 and (d > 0 and -1 or 1) or (axis == 2 and 0 or 0)
							if tA > tB then tA, tB = tB, tA end
							if tA > t0 then t0, hitNormal = tA, nA end
							if tB < t1 then t1 = tB end
							if t0 > t1 then hit = false break end
						end
						end
						if hit and t0 <= len and t0 < bestT then best, bestT, normal = other, t0, hitNormal end
					end
				end
			end
			if not best then return nil end
			local vctor = R.rawget(E, "Vector3")
			return { Instance = best, Position = vctor.new(ox + dx/len*bestT, oy + dy/len*bestT, oz + dz/len*bestT),
				Normal = vctor.new(normal or 0, 0, 0), Distance = bestT }
		end,
	})

	patch("Stats", {
		GetMemoryUsageMbForTag = function(self, tag) return 42.125 end,
		GetTotalMemoryUsageMb = function(self) return 1024.5 end,
	})

	if CFG.plugin_rt then
		-- --cfg plugin_rt=CODE (set by a plugin, e.g. ironbrew1's capture.luau):
		-- harness-side code that runs before the script, gets the runtime's
		-- tables and may add CHAIN.endHooks (their output goes into the result block)
		local pf, perr = R.loadstring(CFG.plugin_rt, "=plugin_rt")
		if not pf then R.error("plugin runtime: " .. R.tostring(perr)) end
		pf({ E = E, CHAIN = CHAIN, R = R, CFG = CFG, isP = isP, INFO = INFO })
	end
	-- Roblox's libraries are frozen (Script42 checks isreadonly(math))
	for _, lib in { "string", "math", "table", "os", "debug", "buffer", "utf8", "task", "bit32", "coroutine", "vector" } do
		local t = R.rawget(E, lib)
		if R.type(t) == "table" and not table.isfrozen(t) then table.freeze(t) end
	end
	R.setfenv(chunk, ENV)
	-- CatLog: el error se devuelve con SU PILA REAL. debug.traceback() llamado
	-- aqui solo ve el handler; recorriendo los niveles con debug.info sale el
	-- chunk del script con numero de linea y nombre de funcion.
	local function stackLines()
		local out = {}
		local lvl = 2
		while lvl < 64 do
			local src, line, name = debug.info(lvl, "sln")
			if not src then break end
			R.insert(out, R.fmt("  [%d] %s:%s %s", lvl, R.tostring(src), R.tostring(line),
				name ~= nil and R.tostring(name) or ""))
			lvl += 1
		end
		return R.concat(out, "\n")
	end
	local handler = function(e)
		if e == LOOP or e == ABORT or e == TAMPER then return e end
		local msg = R.tostring(e)
		local frames = stackLines()
		if frames ~= "" then msg = msg .. "\n" .. frames end
		return msg
	end
	-- Roblox runs scripts in their own thread; here that thread's globals are ENV
	local runner = coroutine.create(function()
		R.setfenv(0, ENV)
		return R.xpcall(chunk, handler)
	end)
	-- vigia: si el hilo del script no vuelve en `stall` segundos, se le quita
	-- el control (no se puede matar un hilo en Luau, pero un yield desde fuera
	-- lo deja suspendido y el run cierra con lo que tenga)
	local watchdogThread
	watchdogThread = coroutine.create(function()
		-- este hilo es andamiaje: no pasa por task.wait (que cuenta como espera
		-- del script y dispara el detector de bucles); duerme por reloj.
		local limit = CFG.stall or 8
		local slept = 0
		while true do
			slept += 0.25
			while R.clock() - (WATCHDOG_SLEEP or 0) < 0.02 do end
			WATCHDOG_SLEEP = R.clock()
			if coroutine.status(runner) ~= "suspended" and coroutine.status(runner) ~= "dead" then
				if R.clock() - (CHAIN.progressAt or WATCHDOG_START) > limit then
					ABORT_REASON = "no progress for " .. limit .. "s (script spinning outside the environment)"
					R.pcall(coroutine.yield, ABORT)
					break
				end
			else
				break
			end
		end
	end)
	SILENT_CALLS[watchdogThread] = true
	E.task.spawn(watchdogThread)
	local rs = table.pack(script_resume(runner))
	if rs[1] and rs[2] == ABORT and coroutine.status(runner) == "suspended" then rs = { false, ABORT, n = 2 } end
	R.pcall(CHAIN.syncGenv)
	local mainOk = rs[1] and rs[2] ~= false or (rs[1] and coroutine.status(runner) == "suspended")
	local r2 = coroutine.create(function()
		R.setfenv(0, ENV)
		if mainOk then runDeferred() end
		runHandlers()
	end)
	coroutine.resume(r2)
	local ok, err
	if not rs[1] then
		ok, err = false, rs[2]
	elseif coroutine.status(runner) == "suspended" then
		ok, err = true, nil
	else
		ok, err = rs[2], rs[3]
	end
	popTo(1)
	if CFG.inline_probe and not ok and err ~= TAMPER and E.__OPDUMP then
		CFG.dump_last = CFG.dump_err or 3000
		E.__OPDUMP()
	end
	if ok then
		status = "finished"
	elseif err == LOOP then
		status = "stopped in an endless loop (truncated)"
	elseif err == ABORT then
		status = "aborted: " .. R.tostring(ABORT_REASON)
	elseif err == TAMPER then
		status = "the obfuscator anti-tamper triggered in the main thread (run stopped)"
	else
		-- Keep the first error line; a traceback can contain temporary host paths.
		local message = R.tostring(err)
		status = "script error: " .. (R.match(message, "^[^\r\n]*") or "script failed")
	end
end

local body = render()
local header = {}
-- ---------------------------------------------------------------------------
-- Diagnostico del entorno: que se ejecuto, que falta y donde se paro. Es la
-- cabecera de la salida y la lista de trabajo para cerrar huecos.
-- Public header: only what the person reading the result needs. Nothing here
-- mentions the host, the harness or the executor.
R.insert(header, "-- run status: " .. R.gsub(status, "\n", "\n--   "))
R.insert(header, R.fmt("-- %d statements recorded in %.2fs", stmtCount, R.clock() - START))
if #urls > 0 then
	R.insert(header, "-- URLs requested:")
	for _, u in R.ipairs(urls) do R.insert(header, "--   " .. u) end
end
if #remotes > 0 then
	R.insert(header, "-- remotes fired/invoked:")
	for _, rp in R.ipairs(remotes) do R.insert(header, "--   " .. exprOf(rp)) end
end
-- The environment's own diagnostics go to the run log, never into the output:
-- the output is the script's code, and a line describing the mock next to it
-- is confusing at best (it reads like the script does something it does not).
DIAGS = {}
if #unknownGlobals > 0 then
	R.insert(DIAGS, "non-standard globals touched: " .. R.concat(unknownGlobals, ", "))
end
-- porque se paro la ejecucion (si se paro)
if not ok then
	local why = R.tostring(err)
	local hint = nil
	if R.find(why, "attempt to call a nil value") then
		hint = "the script called something the mock does not provide; " ..
			"see the gaps below"
	elseif R.find(why, "attempt to index nil") then
		hint = "a value the mock returned as nil was indexed; see the gaps below"
	elseif R.find(why, "Tamper Detected") then
		hint = "the obfuscator's own environment check failed: the mock differs " ..
			"from real Roblox in something it measures (see gaps/probes)"
	end
	if hint then R.insert(header, "-- stopped because: " .. hint) end
end
-- huecos del entorno: lo que el script pidio y el mock no modela. Es la lista
-- de trabajo del runtime: cada linea es una API que hay que implementar.
if #GAP_ORDER > 0 then
	local gapCalls, realGaps = 0, 0
	for _, k in R.ipairs(GAP_ORDER) do
		gapCalls += GAPS[k]
		if (GAP_LEVEL[k] or 1) == 1 then realGaps += 1 end
	end
	R.insert(DIAGS, R.fmt("environment gaps: %d missing APIs, %d probes (%d calls)",
		realGaps, #GAP_ORDER - realGaps, gapCalls))
	-- solo se detallan los huecos de APIs reales: la lista de nombres que el
	-- script SONDEA (features de executor, globals de usuario, escrituras via _G)
	-- es ruido y va resumida en una linea.
	local gapNames = {}
	for i = 1, #GAP_ORDER do
		local key = GAP_ORDER[i]
		if (GAP_LEVEL[key] or 1) == 1 then
			R.insert(header, R.fmt("--   missing: %s x%d", key, GAPS[key]))
			local bare = string.match(key, "^global (.+)$")
			R.insert(gapNames, bare or key)
		end
	end
	if #gapNames > 0 then
		R.insert(header, "--   probed:  " .. R.concat(gapNames, ", "))
	end
end

-- Cobertura de la API de Roblox que lleva el mock (dump del API): sirve para
-- saber cuanto del entorno real esta modelado sin haberlo ejercitado.
do
	local nCls, nMem = 0, 0
	for _ in R.pairs(API.classes) do nCls += 1 end
	for _, c in R.pairs(API.classes) do
		for _ in R.pairs(c.m) do nMem += 1 end
	end
	local nEnum, nItem = 0, 0
	for _, e in R.pairs(API.enums) do
		nEnum += 1
		nItem += #e.items
	end
	R.insert(DIAGS, R.fmt("API model: %d classes, %d methods, %d enums, %d enum items",
		nCls, nMem, nEnum, nItem))
end

for _, d in R.ipairs(DIAGS) do R.print("[env] " .. d) end
CFG.heartbeat = nil     -- nothing may land inside the output block
R.print("\0ENVLOG-BEGIN")
if R.rawget(E, "__TR") then
	-- research/optrace.py: ring of executed (loop, pc, op) entries
	local tr = E.__TR
	local N = tr.N
	for i = R.max(1, tr.total - N + 1), tr.total do
		R.print("\0TR " .. R.tostring(tr[(i - 1) % N + 1]))
	end
end
if TRIGGER then R.print("\0TRIGGER " .. TRIGGER) end
for _, line in R.ipairs(P2D_LOG) do R.print("\0P2D " .. line) end
if P2D_MISS then R.print("\0P2DMISS") end
for _, hook in R.ipairs(CHAIN.endHooks or {}) do
	local ok, text = R.pcall(hook)
	R.print(ok and text or ("\0HOOKERR " .. R.tostring(text)))
end
if CFG.devirt then
	local ok, js = R.pcall(CHAIN.dumpProtos)
	local fs = CHAIN.forceStats
	if fs then
		R.print(R.fmt("\0FORCE calls=%d decoded=%d in %.1fs, %d buffer patches", fs.calls, fs.got,
			R.clock() - fs.t0, fs.bufs or 0))
	end
	if (CHAIN.unscrambled or 0) > 0 then R.print("\0UNSCRAMBLED " .. CHAIN.unscrambled) end
	R.print("\0PROTOS " .. (ok and js or ("error: " .. R.tostring(js))))
end
if RECOVER ~= nil then
	if recoverFlush then R.pcall(recoverFlush) end
	R.print(R.fmt("\0RECOVER parts=%d bytes=%d code=%d blobs=%d loads=%d",
		#RECOVER.parts, RECOVER.n, #REC_CODE, #REC_BLOBS, #RECOVER.loads))
	for i, s in R.ipairs(RECOVER.parts) do
		R.print(R.fmt("\0REC %d %d", i, #s))
		R.print((R.gsub(s, ".", function(c) return R.fmt("%02x", R.byte(c)) end)))
	end
end
for _, key in R.ipairs(NEWCHUNKS) do
	R.print("\0CHUNK " .. key)
	R.print((R.gsub(NEWCHUNKS[key], ".", function(c) return R.fmt("%02x", R.byte(c)) end)))
end
R.print(R.concat(header, "\n"))
R.print("")
R.print(body)
if CFG.dump_strings then
	R.print("\0ENVLOG-STRINGS")
	local seen = {}
	for _, s in collected do
		if not seen[s] then
			seen[s] = true
			R.print(quote(s))
		end
	end
end
R.print("\0ENVLOG-END")
if CFG.serve then R.print(SERVE_PAD) end
if NATIVE then
	for _, p in R.pairs(BYID) do
		local r = REALV[p]
		if r ~= nil and R.typeof(r) == "Instance" then R.pcall(r.Destroy, r) end
	end
	return R.concat(OUTBUF, "\n")
end
end
-- --cfg serve (deob.py HarnessServer): a long-lived harness for the constant
-- rounds. The file is require()d from luau.exe's REPL, which reads requests
-- from stdin: it returns CHAIN.serve; `__S("", "", "start")` runs the script
-- once, later calls only repeat the dump for new force_req/force_buf. stdout to a
-- pipe is block-buffered and Luau cannot flush it: SERVE_PAD fills the buffer.
if CFG.serve then
	SERVE_PAD = R.rep(" ", 16384)
	CHAIN.serve = function(req, buf, mode)
		if mode == "start" then
			-- the run itself, from a REPL statement of its own: inside require()
			-- (a C function) the script would start a few C calls deeper than
			-- in a plain run, and a coroutine inherits that depth (Script42
			-- nests 197 coroutine.wrap calls, which then hit "C stack overflow")
			runMain()
			return
		end
		if mode == "fetch" then
			R.print("\0ENVLOG-BEGIN")
			local ok, js = R.pcall(function() return CHAIN.fetch(req, buf) end)
			R.print("\0FETCH " .. (ok and js or ("error: " .. R.tostring(js))))
			R.print("\0ENVLOG-END")
			R.print(SERVE_PAD)
			return
		end
		if CHAIN.fetchEnd then
			CHAIN.fetchEnd()
			CHAIN.fetchEnd = nil
		end
		CHAIN.fetch = nil
		CFG.force_req, CFG.force_buf = req, buf
		R.print("\0ENVLOG-BEGIN")
		local ok, js = R.pcall(CHAIN.dumpProtos)
		local fs = CHAIN.forceStats
		if fs then
			R.print(R.fmt("\0FORCE calls=%d decoded=%d in %.1fs, %d buffer patches", fs.calls, fs.got,
				R.clock() - fs.t0, fs.bufs or 0))
		end
		R.print("\0PROTOS " .. (ok and js or ("error: " .. R.tostring(js))))
		R.print("\0ENVLOG-END")
		R.print(SERVE_PAD)
	end
	return CHAIN.serve
end
return runMain()
