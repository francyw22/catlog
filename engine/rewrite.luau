--!nocheck
--[[
Source rewriter for the Catlog engine.

Luau cannot intercept `x == "text"`, `if x then` or `not x` through
metatables, so a plain environment logger is blind to every condition. This
module parses the script and inserts runtime hooks around those operators.
All edits are insertions on the original lines: line numbers survive, which
matters because obfuscators check them.

Hooks (bound by the prelude, see `PRELUDE`):
  V(x)       truth value of x, the place where a path is chosen
  I(id, x)   same, for the condition of `if` statement number id
  X(id)      that `if` statement finished
  E/NE/LT/LE/GT/GE(a, b)   comparisons
  N(x)       numeric loop bound
  L()        loop tick (budget check); L(512) after 512 turns counted in place
  Z(id)/Y(id)              before / after a `for ... in`
  F(f, name, id, params) / G(f, id, params)   declares function number id
  K(t, k)    `t[k]` read with a computed key
  M(s, name, ...)          `s:name(...)` for names of the string library
  B(id)      function number id was entered
  U(f, get, set)           upvalues of a function (only when `deep`)
  H() / Q(...)             is the running function hooked / call its hook (only when `deep`)
  T()        stands for an empty endless loop, the usual way to freeze a tampered script

  S(v)       is v a symbol?

A VM runs millions of comparisons on plain numbers, and every hook is a call.
In packed code a comparison used as a condition is therefore one call,
`E(a, b, 1)`, instead of `V(E(a, b))`; the truth of a variable is only asked
when it is not a boolean or nil; and a chain of `if op == 1 .. elseif op == 2`
tests `op` once (`__cf`) and compares natively from then on.

Dense (minified or VM-obfuscated) code is `light`: it gets no structural
markers, because its `if` statements are not the ones the author wrote. In
`fast` mode its comparisons against numeric literals also stay native: that is
opcode dispatch, and a heavy VM cannot afford a hook on every step.
]]

local M = {}

-- packed code counts its loop turns in place and only calls the engine every 512th
local TICK = " __cC+=1 if __cC>511 then __cC=0 "

M.TICK = " __cC%+=1 if __cC>511 then __cC=0 " -- the same as a pattern

M.PRELUDE = "local __cV,__cI,__cX,__cE,__cNE,__cLT,__cLE,__cGT,__cGE,__cN,__cL,__cZ,__cY,__cF,__cG,__cB,__cK,__cM,__cT,__cU,__cH,__cQ,__cS=__catlog_rt();local __cC=0;"

local KEYWORDS = {}
for w in ("and break do else elseif end false for function if in local nil not or repeat return then true until while"):gmatch("%a+") do
	KEYWORDS[w] = true
end

local THREE = { ["..."] = true, ["..="] = true, ["//="] = true }
local TWO = {}
for w in ("== ~= <= >= .. :: += -= *= /= %= ^= // ->"):gmatch("%S+") do
	TWO[w] = true
end

local function lex(src)
	local kind, text, n = {}, {}, 0
	local starts, stops = {}, {}
	local i, len = 1, #src
	local byte, sub, find = string.byte, string.sub, string.find
	if sub(src, 1, 1) == "#" then
		i = find(src, "\n", 1, true) or len + 1
	end
	local function push(k, s, e)
		n += 1
		kind[n], text[n], starts[n], stops[n] = k, sub(src, s, e), s, e
	end
	while true do
		i = find(src, "%S", i)
		if not i then
			break
		end
		local c = byte(src, i)
		local ch = sub(src, i, i)
		if ch == "-" and sub(src, i + 1, i + 1) == "-" then
			local eq = string.match(src, "^%[(=*)%[", i + 2)
			if eq then
				local _, e = find(src, "]" .. eq .. "]", i + 4 + #eq, true)
				if not e then
					error("unfinished comment")
				end
				i = e + 1
			else
				i = find(src, "\n", i, true)
				if not i then
					break
				end
			end
		elseif (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c == 95 then
			local _, e = find(src, "^[%w_]*", i)
			local w = sub(src, i, e)
			push(KEYWORDS[w] and w or "name", i, e)
			i = e + 1
		elseif (c >= 48 and c <= 57) or (ch == "." and find(src, "^%d", i + 1)) then
			local e
			if find(src, "^0[xXbB]", i) then
				_, e = find(src, "^0[xXbB][%x_]*", i)
			else
				_, e = find(src, "^[%d_]*%.?[%d_]*", i)
				local _, e2 = find(src, "^[eE][+-]?[%d_]+", e + 1)
				e = e2 or e
			end
			push("number", i, e)
			i = e + 1
		elseif ch == '"' or ch == "'" or ch == "`" then
			local p, depth = i + 1, 0
			while true do
				local q = find(src, ch == "`" and "[`\\{}]" or "[\\" .. ch .. "\n]", p)
				if not q then
					error("unfinished string")
				end
				local d = sub(src, q, q)
				if d == "\\" then
					-- \z skips any following whitespace, including newlines
					if sub(src, q + 1, q + 1) == "z" then
						p = find(src, "%S", q + 2) or len + 1
					elseif sub(src, q + 1, q + 2) == "\r\n" then
						p = q + 3
					else
						p = q + 2
					end
				elseif d == "{" then
					depth += 1
					p = q + 1
				elseif d == "}" then
					depth -= 1
					p = q + 1
				elseif d == ch then
					if ch == "`" and depth > 0 then
						-- nested template inside an interpolated expression
						local close = find(src, "`", q + 1, true)
						if not close then
							error("unfinished string")
						end
						p = close + 1
					else
						push("string", i, q)
						i = q + 1
						break
					end
				else
					error("unfinished string")
				end
			end
		else
			local eq = ch == "[" and string.match(src, "^%[(=*)%[", i)
			if eq then
				local _, e = find(src, "]" .. eq .. "]", i + 2 + #eq, true)
				if not e then
					error("unfinished long string")
				end
				push("string", i, e)
				i = e + 1
			elseif THREE[sub(src, i, i + 2)] then
				push(sub(src, i, i + 2), i, i + 2)
				i += 3
			elseif TWO[sub(src, i, i + 1)] then
				push(sub(src, i, i + 1), i, i + 1)
				i += 2
			else
				push(ch, i, i)
				i += 1
			end
		end
	end
	kind[n + 1], text[n + 1], starts[n + 1], stops[n + 1] = "eof", "", len + 1, len
	return kind, text, starts, stops, n
end
M.lex = lex

-- binary operator priorities: left, right
local PRI = {
	["or"] = { 1, 1 }, ["and"] = { 2, 2 },
	["<"] = { 3, 3 }, [">"] = { 3, 3 }, ["<="] = { 3, 3 }, [">="] = { 3, 3 }, ["~="] = { 3, 3 }, ["=="] = { 3, 3 },
	[".."] = { 5, 4 }, ["+"] = { 6, 6 }, ["-"] = { 6, 6 },
	["*"] = { 7, 7 }, ["/"] = { 7, 7 }, ["//"] = { 7, 7 }, ["%"] = { 7, 7 }, ["^"] = { 10, 9 },
}
local UNARY = 8
-- the same with the bitwise operators of Lua 5.3, which Luau lacks
local PRI53 = {
	["|"] = { 4, 4, "bor" }, ["~"] = { 5, 5, "bxor" }, ["&"] = { 6, 6, "band" }, ["<<"] = { 7, 7, "lshift" }, [">>"] = { 7, 7, "rshift" },
	[".."] = { 9, 8 }, ["+"] = { 10, 10 }, ["-"] = { 10, 10 },
	["*"] = { 11, 11 }, ["/"] = { 11, 11 }, ["//"] = { 11, 11 }, ["%"] = { 11, 11 }, ["^"] = { 14, 13 },
}
for _, op in { "or", "and", "<", ">", "<=", ">=", "~=", "==" } do PRI53[op] = PRI[op] end
local COMPARE = { ["=="] = "__cE(", ["~="] = "__cNE(", ["<"] = "__cLT(", ["<="] = "__cLE(", [">"] = "__cGT(", [">="] = "__cGE(" }
local COMPOUND = { ["+="] = true, ["-="] = true, ["*="] = true, ["/="] = true, ["//="] = true, ["%="] = true, ["^="] = true, ["..="] = true }
local STRING_METHOD = {}
for w in ("format sub rep gsub find match gmatch byte lower upper len reverse split"):gmatch("%a+") do
	STRING_METHOD[w] = true
end
local BLOCK_END = { ["end"] = true, ["else"] = true, ["elseif"] = true, ["until"] = true, eof = true }

--- Is this VM / packed code rather than something a person structured?
function M.isDense(src, ntokens)
	local _, lines = string.gsub(src, "\n", "")
	return ntokens > 1500 and ntokens / (lines + 1) > 30
end

function M.rewrite(src, fast, lua53, deep)
	local kind, text, starts, stops, n = lex(src)
	local light = M.isDense(src, n)
	local full = not light
	local pre, post, rep = {}, {}, {}
	local p, ids = 1, 0

	local function before(i, s)
		pre[i] = pre[i] and s .. pre[i] or s
	end
	local function after(i, s)
		post[i] = post[i] and post[i] .. s or s
	end
	local function fail(what)
		local _, line = string.gsub(string.sub(src, 1, starts[p]), "\n", "")
		error(string.format("line %d: expected %s near '%s'", line + 1, what, string.sub(text[p], 1, 40)), 0)
	end
	local function expect(k)
		if kind[p] ~= k then
			fail(k)
		end
		p += 1
		return p - 1
	end
	local function accept(k)
		if kind[p] == k then
			p += 1
			return true
		end
		return false
	end
	-- statement separator that never produces `;;` nor glues to a following `(`
	local function statementAfter(i, s)
		after(i, " " .. s .. (kind[i + 1] == ";" and "" or ";"))
	end

	local PRI, UNARY = PRI, UNARY
	if lua53 then -- translate only, no hooks
		PRI, UNARY, full = PRI53, 12, false
		before, after = function() end, function() end
		statementAfter = before
	end
	local function around(s, m, name) -- `a op b` becomes `bit32.name(a, b)`
		pre[s] = "bit32." .. name .. "(" .. (pre[s] or "")
		post[p - 1] = (post[p - 1] or "") .. ")"
		if m then rep[m] = "," end
	end

	-- A comparison is written before it is known whether it serves as a condition:
	-- `\1n\2` marks the place of its third argument, filled in by `resolve`.
	local packed = light and not lua53
	local asked, nasked = {}, 0
	local function resolve(t)
		if not string.find(t, "\1", 1, true) then return t end
		return (string.gsub(t, "\1(%d+)\2", function(id) return asked[tonumber(id)] and ",1" or "" end))
	end
	-- the value of tokens s..e is used as a condition
	local function truthOf(native, s, e)
		if native == true then return end
		if native then
			asked[native] = true
		elseif packed and s == e and kind[s] == "name" then
			before(s, "(" .. text[s] .. " and (" .. text[s] .. "==true or __cV(")
			after(e, ")))")
		else
			before(s, "__cV(")
			after(e, ")")
		end
	end

	-- scopes, tracked only for `deep`: which outer locals does each function use?
	local fn = { up = {}, has = {} } -- the chunk itself
	local scope, method = nil, false
	local function open()
		if deep then scope = { parent = scope, fn = fn } end
	end
	local function close()
		if deep then scope = scope.parent end
	end
	local function declare(name)
		if deep and scope then scope["$" .. name] = true end
	end
	local function refer(name)
		if not deep then return end
		local at = scope
		while at and not at["$" .. name] do at = at.parent end
		if not at then return end
		local f = fn
		while f and f ~= at.fn do
			if not f.has[name] then
				f.has[name] = true
				f.up[#f.up + 1] = name
			end
			f = f.outer
		end
	end
	local function upvalues(up)
		if #up == 0 or #up > 60 then return ",nil,nil)" end
		local set = {}
		for k, name in up do set[k] = "if __i==" .. k .. " then " .. name .. "=__v end" end
		return ",function() return " .. #up .. "," .. table.concat(up, ",") .. " end,function(__i,__v) " .. table.concat(set, " ") .. " end)"
	end

	local block, expr, body, typ

	-- types are only skipped -------------------------------------------------
	local function generics()
		if accept("<") then
			local depth = 1
			while depth > 0 do
				if kind[p] == "<" then
					depth += 1
				elseif kind[p] == ">" then
					depth -= 1
				elseif kind[p] == "eof" then
					fail(">")
				end
				p += 1
			end
		end
	end
	local function balanced(open, close)
		local depth = 0
		repeat
			if kind[p] == open then
				depth += 1
			elseif kind[p] == close then
				depth -= 1
			elseif kind[p] == "eof" then
				fail(close)
			end
			p += 1
		until depth == 0
	end
	function typ()
		if kind[p] == "|" or kind[p] == "&" then
			p += 1
		end
		while true do
			local k = kind[p]
			if k == "..." then
				p += 1
				continue
			elseif k == "<" then
				generics()
				continue
			elseif k == "(" then
				balanced("(", ")")
				if accept("->") then
					typ()
				end
			elseif k == "{" then
				balanced("{", "}")
			elseif k == "string" or k == "nil" or k == "true" or k == "false" then
				p += 1
			elseif k == "name" then
				p += 1
				if text[p - 1] == "typeof" and kind[p] == "(" then
					balanced("(", ")")
				else
					while accept(".") do
						expect("name")
					end
					generics()
				end
			else
				fail("type")
			end
			while accept("?") do
			end
			if kind[p] == "|" or kind[p] == "&" then
				p += 1
			else
				return
			end
		end
	end
	local function annotation()
		if accept(":") then
			typ()
		end
	end

	-- expressions: return true when the value is certainly a native boolean, or the number of a comparison ---
	local function args()
		if kind[p] == "string" then
			p += 1
		elseif kind[p] == "{" then
			expr(0)
		else
			expect("(")
			if kind[p] ~= ")" then
				repeat
					expr(0)
				until not accept(",")
			end
			expect(")")
		end
	end

	local function funcbody()
		generics()
		expect("(")
		local names = {}
		if kind[p] ~= ")" then
			repeat
				if accept("...") then
					names[#names + 1] = "..."
				else
					names[#names + 1] = text[expect("name")]
				end
				annotation()
			until not accept(",")
		end
		expect(")")
		annotation()
		ids += 1
		local id = ids
		if full then
			after(p - 1, " __cB(" .. id .. ");")
		end
		if deep then
			after(p - 1, " if __cH() then return __cQ(" .. table.concat(names, ",") .. ") end;")
			fn = { up = {}, has = {}, outer = fn }
			open()
			if method then declare("self") end
			method = false
			for _, name in names do declare(name) end
		end
		block()
		local up = fn.up
		if deep then
			close()
			fn = fn.outer
		end
		return id .. ',"' .. table.concat(names, ","), expect("end"), up
	end

	-- a trailing `[key]` is returned unapplied: only the caller knows if it is assigned to
	local function applyIndex(ix)
		if ix and not lua53 then
			before(ix[1], "__cK(")
			rep[ix[2]] = ","
			rep[ix[3]] = ")"
		end
	end
	local function suffixed()
		local first, pending = p, nil
		if accept("(") then
			expr(0)
			expect(")")
		else
			refer(text[expect("name")])
		end
		while true do
			local k = kind[p]
			if k == "." or k == "[" or k == ":" or k == "(" or k == "string" or k == "{" then
				applyIndex(pending)
				pending = nil
			end
			if k == "." then
				p += 1
				if kind[p] ~= "name" and not KEYWORDS[kind[p]] then
					fail("name")
				end
				p += 1
			elseif k == "[" then
				local open = p
				p += 1
				local literal = kind[p + 1] == "]" and (kind[p] == "string" or kind[p] == "number")
				expr(0)
				local close = expect("]")
				if not literal and not (fast and light) then pending = { first, open, close } end
			elseif k == ":" then
				local colon = p
				p += 1
				local name = expect("name")
				local open = p
				args()
				if STRING_METHOD[text[name]] and kind[open] == "(" and not (fast and light) and not lua53 then
					before(first, "__cM(")
					rep[colon], rep[name] = "", ',"' .. text[name] .. '"'
					rep[open] = open + 1 == p - 1 and "" or ","
				end
			elseif k == "(" or k == "string" or k == "{" then
				args()
			else
				return pending
			end
		end
	end

	local function simple()
		local k = kind[p]
		if k == "true" or k == "false" then
			p += 1
			return true
		elseif k == "number" or k == "string" or k == "nil" or k == "..." then
			p += 1
		elseif k == "{" then
			p += 1
			while kind[p] ~= "}" do
				if kind[p] == "[" then
					p += 1
					expr(0)
					expect("]")
					expect("=")
					expr(0)
				elseif kind[p] == "name" and kind[p + 1] == "=" then
					p += 2
					expr(0)
				else
					expr(0)
				end
				if not accept(",") and not accept(";") then
					break
				end
			end
			expect("}")
		elseif k == "function" or k == "@" then
			local s = p
			while accept("@") do
				expect("name")
			end
			expect("function")
			local names, e, up = funcbody()
			if full then
				before(s, "__cG(")
				after(e, "," .. names .. '")')
			end
			if deep then
				before(s, "__cU(")
				after(e, upvalues(up))
			end
		elseif k == "if" then
			p += 1
			repeat
				local s = p
				truthOf(expr(0), s, p - 1)
				expect("then")
				expr(0)
			until not accept("elseif")
			expect("else")
			expr(0)
		else
			applyIndex(suffixed())
		end
		return false
	end

	local function isNumber(s, e)
		return (s == e and kind[s] == "number") or (e == s + 1 and kind[s] == "-" and kind[e] == "number")
	end

	function expr(limit)
		local s = p
		local native = false
		if kind[p] == "not" then
			p += 1
			local o = p
			truthOf(expr(UNARY), o, p - 1)
			native = true
		elseif kind[p] == "-" or kind[p] == "#" then
			p += 1
			expr(UNARY)
		elseif lua53 and kind[p] == "~" then
			local o = p
			p += 1
			expr(UNARY)
			rep[o] = ""
			around(o, nil, "bnot")
		else
			native = simple()
		end
		if kind[p] == "::" then
			while accept("::") do
				typ()
			end
		end
		while true do
			local op = kind[p]
			local shift = lua53 and (op == "<" or op == ">") and kind[p + 1] == op and starts[p + 1] == starts[p] + 1
			if shift then op ..= op end
			local pri = PRI[op]
			if not pri or pri[1] <= limit then
				return native
			end
			local m = p
			p += 1
			if shift then
				rep[p] = ""
				p += 1
			end
			local rs = p
			local rnative = expr(pri[2])
			if pri[3] then
				around(s, m, pri[3])
				native = false
			elseif op == "and" or op == "or" then
				truthOf(native, s, m - 1)
				native = native == true and rnative == true
			elseif COMPARE[op] then
				if fast and light and (isNumber(s, m - 1) or isNumber(rs, p - 1)) then
					native = true
				else
					before(s, COMPARE[op])
					if not lua53 then rep[m] = "," end
					if packed then
						nasked += 1
						after(p - 1, "\1" .. nasked .. "\2)")
						native = nasked
					else
						after(p - 1, ")")
						native = false
					end
				end
			else
				native = false
			end
		end
	end

	local function condition(id)
		local s = p
		local native = expr(0)
		if native == true then return end
		if id then
			before(s, "__cI(" .. id .. ",")
			after(p - 1, ")")
		else
			truthOf(native, s, p - 1)
		end
	end

	-- statements ---------------------------------------------------------------
	-- `if op == 1 then .. elseif op == 2 then ..`, how a VM picks an instruction.
	-- Is there `name <op> literal then` at token i? Returns the name.
	local function dispatch(i)
		if packed and kind[i] == "name" and COMPARE[kind[i + 1]] and (kind[i + 2] == "number" or kind[i + 2] == "string") and kind[i + 3] == "then" then return text[i] end
		return nil
	end
	-- an `if` right after `then`/`else` of a tested name can rely on the same test: nothing ran in between
	local carried, carriedAt = nil, 0
	local function tested(i) -- the condition at token i, on a name whose test is in `__cf`
		local a, op, b = text[i], kind[i + 1], text[i + 2]
		before(i, "(if __cf then " .. COMPARE[op] .. a .. "," .. b .. ",1) else ")
		after(i + 2, ")")
		p = i + 3
	end
	local function statement()
		local k = kind[p]
		if k == "if" then
			ids += 1
			local id = full and ids or nil
			p += 1
			local first = p
			local name = dispatch(first)
			local owner, uses = nil, false -- the chain that declares `__cf`
			if name then
				owner = carriedAt == first - 1 and carried and carried.name == name and carried or { name = name, root = first }
				uses = owner.used == true or kind[first + 4] == "if" and dispatch(first + 5) == name
			end
			carried = nil
			if uses then
				owner.used = true
				tested(first)
			else
				condition(id)
			end
			expect("then")
			carried, carriedAt = owner, p
			block()
			while accept("elseif") do
				if owner and dispatch(p) == name then
					owner.used = true
					tested(p)
				else
					condition(id)
				end
				expect("then")
				carried, carriedAt = owner, p
				block()
			end
			if accept("else") then
				carried, carriedAt = owner, p
				block()
			end
			if owner and owner.used and owner.root == first then
				before(first - 1, "local __cf=__cS(" .. name .. ") ")
			end
			local e = expect("end")
			if full then
				statementAfter(e, "__cX(" .. id .. ")")
			end
		elseif k == "while" and (kind[p + 1] == "true" or kind[p + 1] == "number") and kind[p + 2] == "do" and kind[p + 3] == "end" and not lua53 then
			for q = p, p + 3 do rep[q] = "" end
			statementAfter(p + 3, "__cT()")
			p += 4
		elseif k == "repeat" and kind[p + 1] == "until" and (kind[p + 2] == "false" or kind[p + 2] == "nil") and not lua53 then
			for q = p, p + 2 do rep[q] = "" end
			statementAfter(p + 2, "__cT()")
			p += 3
		elseif k == "while" then
			p += 1
			local s = p
			condition()
			if light then
				after(expect("do"), TICK .. "if not __cL(512) then break end end ")
			else
				-- a parenthesis keeps `a or b` conditions intact behind `and`
				before(s, "__cL() and (")
				after(p - 1, ")")
				expect("do")
			end
			block()
			expect("end")
		elseif k == "repeat" then
			after(p, light and TICK .. "__cL(512) end " or " __cL();")
			p += 1
			block(true)
			expect("until")
			condition()
			close()
		elseif k == "do" then
			p += 1
			block()
			expect("end")
		elseif k == "for" then
			local f = p
			p += 1
			local loop = { text[expect("name")] }
			annotation()
			if accept("=") then
				repeat
					local s = p
					expr(0)
					if not isNumber(s, p - 1) then
						before(s, "__cN(")
						after(p - 1, ")")
					end
				until not accept(",")
				if full then
					after(expect("do"), " __cL();")
				else
					expect("do")
				end
				open()
				for _, name in loop do declare(name) end
				block()
				close()
				expect("end")
			else
				while accept(",") do
					loop[#loop + 1] = text[expect("name")]
					annotation()
				end
				expect("in")
				repeat
					expr(0)
				until not accept(",")
				expect("do")
				open()
				for _, name in loop do declare(name) end
				block()
				close()
				local e = expect("end")
				if full then
					ids += 1
					before(f, "__cZ(" .. ids .. ");")
					statementAfter(e, "__cY(" .. ids .. ")")
				end
			end
		elseif k == "function" or k == "@" then
			while accept("@") do
				expect("name")
			end
			if accept("local") then
				p -= 1
				return statement()
			end
			expect("function")
			local name = text[expect("name")]
			local access = name
			refer(name)
			while kind[p] == "." or kind[p] == ":" do
				local sep = text[p]
				method = sep == ":"
				p += 1
				local part = text[expect("name")]
				name ..= sep .. part
				access ..= "." .. part
			end
			local names, e, up = funcbody()
			if deep then statementAfter(e, "__cU(" .. access .. upvalues(up)) end
			if full then
				statementAfter(e, "__cF(" .. access .. ',"' .. name .. '",' .. names .. '")')
			end
		elseif k == "local" then
			p += 1
			if accept("function") then
				local name = text[expect("name")]
				declare(name)
				local names, e, up = funcbody()
				if deep then statementAfter(e, "__cU(" .. name .. upvalues(up)) end
				if full then
					statementAfter(e, "__cF(" .. name .. ',"' .. name .. '",' .. names .. '")')
				end
			else
				local new = {}
				repeat
					new[#new + 1] = text[expect("name")]
					if accept("<") then
						expect("name")
						expect(">")
					end
					annotation()
				until not accept(",")
				if accept("=") then
					repeat
						expr(0)
					until not accept(",")
				end
				for _, name in new do declare(name) end
			end
		elseif k == "return" then
			p += 1
			if not BLOCK_END[kind[p]] and kind[p] ~= ";" then
				repeat
					expr(0)
				until not accept(",")
			end
			return true
		elseif k == "break" then
			p += 1
			return true
		else
			local t, nk = text[p], kind[p + 1]
			if k == "name" and t == "continue" and (BLOCK_END[nk] or nk == ";") then
				p += 1
				return true
			end
			if k == "name" and (t == "type" or t == "export") and nk == "name" then
				if t == "export" then
					p += 1
				end
				p += 1
				if accept("function") then
					expect("name")
					funcbody()
					return false
				end
				expect("name")
				generics()
				expect("=")
				typ()
				return false
			end
			local target = suffixed()
			if COMPOUND[kind[p]] then
				p += 1
				expr(0)
			elseif kind[p] == "=" or kind[p] == "," then
				while accept(",") do
					suffixed()
				end
				expect("=")
				repeat
					expr(0)
				until not accept(",")
			else
				applyIndex(target)
			end
		end
		return false
	end

	function block(keep) -- `keep` leaves the scope open for the condition of `repeat`
		open()
		while not BLOCK_END[kind[p]] do
			local last = statement()
			accept(";")
			if last then
				break
			end
		end
		if not keep then close() end
	end

	block()
	if kind[p] ~= "eof" then
		fail("end of file")
	end

	local out, o, at = {}, 0, 1
	for i = 1, n do
		if pre[i] or post[i] or rep[i] then
			o += 1
			out[o] = string.sub(src, at, starts[i] - 1)
			o += 1
			if pre[i] and starts[i] > 1 and string.find(src, "^[%w_]", starts[i] - 1) then
				out[o] = " " -- `if(x)` must not become `if__cI(x)`
				o += 1
			end
			out[o] = (pre[i] or "") .. (rep[i] or text[i]) .. resolve(post[i] or "")
			at = stops[i] + 1
		end
	end
	out[o + 1] = string.sub(src, at)
	local code = table.concat(out)
	if string.sub(code, 1, 1) == "#" then
		code = "--" .. code
	end
	return code, light, n
end

return M
