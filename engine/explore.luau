--!nocheck
--[[
Path exploration and rendering.

One execution of a script (or callback) is a flat list of events plus the
decisions it took. For every decision the same code is replayed with that
decision forced the other way; the two runs share everything before it, so
comparing them gives the body of the `if` and of its `else`. The result is a
tree, rendered as Luau.
]]
local world = require("./world")

local M = {}
local clock = os.clock
local MAX_FLIPS_PER_ROOT = 64
local MAX_FLIPS_PER_CONDITION = 3
local MAX_HEAP = 2.3e6 -- KB; the bot gives the engine 4 GB of address space

--- Text of an event with run-specific details (counters, function ids) removed.
local function signature(x, i)
	local sigs = x.sigs
	if not sigs then
		sigs = {}
		x.sigs = sigs
	end
	local hit = sigs[i]
	if not hit then
		local ev = x.events[i]
		local t = ev.t or ev.id or ""
		if ev.t then
			-- long fractions come from random numbers and clocks
			t = ev.t:gsub("_%d+", ""):gsub("%d+%.%d%d%d%d%d+", "~"):gsub(world.ENTRY .. "(%d+)" .. world.EXIT, function(id)
				local r = x.w.refs[tonumber(id)]
				return "<" .. (r.site or r.where) .. ">"
			end)
		end
		hit = ev.k .. t .. (ev.v == nil and "" or tostring(ev.v))
		sigs[i] = hit
	end
	return hit
end

local function sameRun(a, b)
	if a.n ~= b.n then return false end
	for i = 1, a.n do
		if signature(a, i) ~= signature(b, i) then return false end
	end
	return true
end

function M.new(opts)
	local E = { runs = 0, flips = 0, branches = 0, callbacks = 0, skipped = 0, unfinished = 0 }
	local ENTRY, EXIT = world.ENTRY, world.EXIT

	local function finishExec(W, x)
		x.w = W
		if x.ret and x.ret.n > 0 then
			local any = false
			for k = 1, x.ret.n do any = any or x.ret[k] ~= nil end
			if any then
				local out = {}
				for k = 1, x.ret.n do out[k] = W.ser(x.ret[k]) end
				x.n += 1
				x.events[x.n] = { k = "S", t = "return " .. table.concat(out, ", ") }
			end
		end
		if x.err ~= nil then
			x.n += 1
			x.events[x.n] = { k = "C", t = "error: " .. (type(x.err) == "string" and x.err or W.ser(x.err)):sub(1, 400) }
		elseif x.timeout then
			x.n += 1
			x.events[x.n] = { k = "C", t = "stopped here: time budget for this path used up" }
		elseif x.truncated then
			x.n += 1
			x.events[x.n] = { k = "C", t = "stopped here: too many statements on this path" }
		end
		return x
	end

	--- Run the whole script in a fresh world.
	function E.runMain(source, forced, budget)
		E.runs += 1
		local W = world.new(opts)
		local x = W.newExec(forced)
		x.deadline = math.min(opts.deadline, clock() + budget)
		W.exec, x.w = x, W
		local f, err, entry = W.compile(source, "Script", true)
		if not f then return nil, err end
		x.entry = entry
		W.light = entry.light
		W.resume(W.start(x, f))
		W.drain()
		return finishExec(W, x)
	end

	--- Run one captured function.
	local function runRef(r, forced)
		E.runs += 1
		local W = r.world
		if r.live and not r.liveUsed and #forced == 0 then
			r.liveUsed = true
			r.names, r.shown = r.names or table.clone(W.names), ""
			return finishExec(W, r.live)
		end
		r.names = r.names or table.clone(W.names)
		W.names = table.clone(r.names)
		W.queue, W.resumes = {}, 0
		local x = W.newExec(forced)
		x.deadline = math.min(opts.deadline, clock() + (opts.callbackBudget or 1.5))
		local saved = W.exec
		W.exec = x
		local args, shown
		if r.args then
			args, shown = r.args, ""
		else
			args = { n = 0 }
			local count, vararg = debug.info(r.fn, "a")
			local names = {}
			if r.source and not (r.source == "..." and r.params and #r.params > 0) then
				for name in r.source:gmatch("[^,]+") do names[#names + 1] = name end
			elseif r.params then
				for k, p in r.params do
					local rest = p.Name == "..." or p.Type and p.Type.Name == "Tuple"
					if rest and (count > 0 and not vararg) then break end
					if count == 0 or k <= count or vararg then names[k] = p.Name end
				end
				for k = #names + 1, count do names[k] = "arg" .. k end -- it takes more than the reflection data lists
			else
				for k = 1, count do names[k] = "arg" .. k end
				if vararg and count == 0 then names[1] = "arg1" end
			end
			-- `function(...)`: the caller's values get names, the renderer folds unused ones back
			local last = r.params and r.params[#names]
			local tuple = last and last.Type and last.Type.Name == "Tuple"
			local tail
			if vararg and count == 0 and (#names <= 1 and (#names == 0 or names[1] == "..." or names[1] == "arg1" or tuple) or tuple) then
				names[math.max(#names, 1)] = nil
				tail = #names + 1
				for k = tail, tail + 4 do names[k] = "arg" .. k end
			end
			local out = {}
			for k, name in names do
				if name == "..." then
					out[k] = "..."
					local p = r.params and r.params[k]
					args.n += 1
					args[args.n] = W.param(p, "...", true)
				else
					out[k] = W.alloc(name)
					args.n += 1
					args[args.n] = W.param(not (tail and k >= tail) and r.params and r.params[k] and r.params[k].Name == name and r.params[k] or nil, out[k])
				end
			end
			if tail then r.tail = r.tail or table.move(out, tail, #out, 1, {}) end
			shown = table.concat(out, ", ")
			r.generic = tail ~= nil or not r.source and not r.params
		end
		r.shown = r.shown or shown
		W.direct(r.fn)
		W.resume(W.start(x, r.fn), table.unpack(args, 1, args.n))
		W.drain(x)
		W.exec = saved
		return finishExec(W, x)
	end

	-- tree building ---------------------------------------------------------------
	local function loopEnd(x, i, j)
		local depth = 0
		for k = i, j do
			local e = x.events[k].k
			if e == "O" then
				depth += 1
			elseif e == "/" then
				depth -= 1
				if depth < 0 then return k end
			end
		end
		return nil
	end
	local function siteEnd(x, i, j, id)
		for k = i, j do
			if x.events[k].k == "X" and x.events[k].id == id then return k end
		end
		return nil
	end
	local function balancedTo(x, i, j)
		local depth = 0
		for k = i, j do
			local e = x.events[k].k
			if e == "O" then depth += 1 elseif e == "/" then depth -= 1 end
		end
		return depth == 0
	end

	--- Length of a repeating group starting at i, and how often it repeats.
	local function repeats(x, i, j)
		local bestP, bestR = 0, 0
		local first = signature(x, i)
		for p = 1, math.min(80, (j - i + 1) // 3) do
			if signature(x, i + p) == first and signature(x, i + 2 * p) == first and balancedTo(x, i, i + p - 1) then
				local n = p -- matching events after the first group
				while i + n <= j and signature(x, i + n) == signature(x, i + n - p) do n += 1 end
				local r = n // p
				if r >= 3 and r * p > bestR * bestP then bestP, bestR = p, r end
			end
		end
		return bestP, bestR
	end

	-- a number inside a name, a decimal or an escape is not a counter; inside a string it can be
	-- is position `s` inside a string literal? asked with growing positions, so it continues where it stopped
	local function quoteScanner(text)
		local at, inside = 1, false
		return function(s)
			while true do
				local q = text:find('[\\"]', at)
				if not q or q >= s then return inside end
				if text:byte(q) == 92 then
					at = q + 2
				else
					inside = not inside
					at = q + 1
				end
			end
		end
	end
	local function fixedNumber(text, s, e, inString)
		if e - s > 14 then return true end
		local prev, following = text:sub(s - 1, s - 1), text:sub(e + 1, e + 1)
		if inString(s) then return prev == "\\" or prev == "." or following == "." or text:sub(s, s) == "0" and e > s end
		return prev:find("[%w_%.\\" .. ENTRY .. "]") ~= nil or following:find("[%.%w_]") ~= nil
	end
	-- counting loops: groups that only differ in numbers growing by one step
	local function numbers(text)
		local shape, values = {}, {}
		local at = 1
		local inString = quoteScanner(text)
		while true do
			local s, e = text:find("%d+", at)
			if not s then break end
			local prev = text:sub(s - 1, s - 1)
			if fixedNumber(text, s, e, inString) then
				local keep = text:sub(at, e)
				shape[#shape + 1] = prev == "_" and keep:gsub("%d+$", "#") or keep
			else
				shape[#shape + 1] = text:sub(at, s - 1)
				values[#values + 1] = tonumber(text:sub(s, e))
				shape[#shape + 1] = "\1"
			end
			at = e + 1
		end
		shape[#shape + 1] = text:sub(at)
		return table.concat(shape), values
	end
	local function counting(x, i, j)
		if x.events[i].k ~= "S" then return nil end
		x.shapes = x.shapes or {}
		local function shapeOf(k)
			local hit = x.shapes[k]
			if not hit then
				local ev = x.events[k]
				local text, values = ev.k, {}
				-- a statement of several KB is packed data, not the body of a counting loop
				local usable = ev.k == "S" and #ev.t <= 4000 and not ev.t:find(ENTRY, 1, true)
				if usable then text, values = numbers(ev.t) end
				hit = { text, values, usable }
				x.shapes[k] = hit
			end
			return hit
		end
		for p = 1, math.min(24, (j - i + 1) // 4) do
			local ok, step = true, nil
			for k = 0, p - 1 do
				local a, b = shapeOf(i + k), shapeOf(i + k + p)
				if not a[3] or a[1] ~= b[1] or #a[2] ~= #b[2] then
					ok = false
					break
				end
				for v = 1, #a[2] do
					local d = b[2][v] - a[2][v]
					if d ~= 0 then
						if step and step ~= d then ok = false end
						step = d
					end
				end
			end
			if ok and step then
				local r = 1
				while i + (r + 1) * p - 1 <= j do
					local same = true
					for k = 0, p - 1 do
						local a, b, c = shapeOf(i + k), shapeOf(i + k + p), shapeOf(i + k + r * p)
						if a[1] ~= c[1] or #a[2] ~= #c[2] then
							same = false
							break
						end
						for v = 1, #a[2] do
							if c[2][v] ~= a[2][v] + (b[2][v] - a[2][v]) * r then same = false end
						end
					end
					if not same then break end
					r += 1
				end
				if r >= 4 then return p, r, step end
			end
		end
		return nil
	end
	local function countingBody(x, i, p, r, step)
		local base
		local var = "i_"
		for k = 0, p - 1 do
			local a, b = x.shapes[i + k][2], x.shapes[i + k + p][2]
			for v = 1, #a do
				if a[v] ~= b[v] and not base then base = a[v] end
			end
		end
		local nodes = {}
		for k = 0, p - 1 do
			local ev = x.events[i + k]
			local a, b = x.shapes[i + k][2], x.shapes[i + k + p][2]
			local n, at, out = 0, 1, {}
			local inString = quoteScanner(ev.t)
			while true do
				local s, e = ev.t:find("%d+", at)
				if not s then break end
				local literal = fixedNumber(ev.t, s, e, inString)
				if not literal then n += 1 end
				out[#out + 1] = ev.t:sub(at, s - 1)
				if literal or a[n] == b[n] then
					out[#out + 1] = ev.t:sub(s, e)
				else
					local offset = a[n] - base
					local text = offset == 0 and var or string.format("(%s %s %d)", var, offset < 0 and "-" or "+", math.abs(offset))
					out[#out + 1] = inString(s) and '" .. ' .. text .. ' .. "' or text
				end
				at = e + 1
			end
			out[#out + 1] = ev.t:sub(at)
			local text = table.concat(out):gsub('"" %.%. ', ""):gsub(' %.%. ""', "")
			nodes[#nodes + 1] = { k = "S", t = text, d = ev.d, w = x.w }
		end
		local last = base + step * (r - 1)
		return { k = "Loop", t = string.format("for %s = %d, %d%s do", var, base, last, step == 1 and "" or ", " .. step), body = nodes, w = x.w }
	end

	local function group(t, op, n)
		return (n.op and n.op ~= op) and "(" .. t .. ")" or t
	end
	--- An `if`, joined with its only child when that is really `a and b` / `a or b`.
	local function makeIf(node)
		local a, b = node.a, node.b
		local function same(p, q) return p == q or (#p == 0 and #q == 0) end
		local inner = #a == 1 and a[1].k == "If" and a[1]
		if inner and same(inner.b, b) then
			return { k = "If", op = "and", t = group(node.t, "and", node) .. " and " .. group(inner.t, "and", inner), a = inner.a, b = b, w = node.w }
		end
		if inner and same(inner.a, b) then -- a and not b
			return { k = "If", op = "and", t = group(node.t, "and", node) .. " and " .. (inner.neg or "not (" .. inner.t .. ")"), a = inner.b, b = b, w = node.w }
		end
		inner = #b == 1 and b[1].k == "If" and b[1]
		if inner and #a > 0 and same(inner.a, a) then
			return { k = "If", op = "or", t = group(node.t, "or", node) .. " or " .. group(inner.t, "or", inner), a = a, b = inner.b, w = node.w }
		end
		if inner and #a > 0 and same(inner.b, a) then
			return { k = "If", op = "or", t = group(node.t, "or", node) .. " or " .. (inner.neg or "not (" .. inner.t .. ")"), a = a, b = inner.a, w = node.w }
		end
		return node
	end

	local build
	--- `limit` is where the enclosing block really ends (j may stop earlier inside a repeat).
	function build(root, x, i, j, limit)
		limit = limit or j
		-- the same remaining events were already explored: share the result
		local key
		if j - i >= 2 then
			local parts = {}
			for k = i, j do
				if x.events[k].k ~= "X" then parts[#parts + 1] = signature(x, k) end
			end
			key = table.concat(parts, "\n")
			root.memo = root.memo or {}
			if root.memo[key] then return root.memo[key] end
		end
		local nodes = {}
		while i <= j do
			local ev = x.events[i]
			if j - i >= 2 and ev.k ~= "/" and ev.k ~= "X" then
				local p, r = repeats(x, i, j)
				if r >= 3 then
					local body = build(root, x, i, i + p - 1, limit)
					local waits = false
					for k = i, i + p - 1 do waits = waits or (x.events[k].t or ""):find("[wW]ait%(") ~= nil end
					local endless = waits and r >= 35
					if #body > 0 then
						nodes[#nodes + 1] = { k = "Loop", t = endless and "while true do" or "for _ = 1, " .. r .. " do", body = body, w = x.w }
					end
					i += p * r
					if endless and j - i + 1 < p + 2 then break end -- a cut-off iteration
					continue
				end
				if j - i >= 3 then
					local cp, cr, step = counting(x, i, j)
					if cp then
						nodes[#nodes + 1] = countingBody(x, i, cp, cr, step)
						i += cp * cr
						continue
					end
				end
			end
			if ev.k == "S" then
				nodes[#nodes + 1] = { k = "S", t = ev.t, d = ev.d, w = x.w, silent = ev.silent }
				i += 1
			elseif ev.k == "C" then
				nodes[#nodes + 1] = { k = "C", t = ev.t, w = x.w }
				i += 1
			elseif ev.k == "O" then
				local e = loopEnd(x, i + 1, j) or j + 1
				nodes[#nodes + 1] = { k = "Loop", t = ev.t, d = ev.d, close = ev.close, w = x.w, body = build(root, x, i + 1, e - 1) }
				i = e + 1
			elseif ev.k == "D" then
				local name = ev.t:gsub("_%d+", "")
				local tries = root.tried[name] or 0
				local y, at
				if tries < MAX_FLIPS_PER_CONDITION and root.flips < MAX_FLIPS_PER_ROOT and clock() < root.deadline and gcinfo() < MAX_HEAP then
					root.tried[name] = tries + 1
					root.flips += 1
					E.flips += 1
					local forced = table.move(x.decisions, 1, ev.i - 1, 1, {})
					forced[ev.i] = not ev.v
					for _ = 1, root.main and 1 or 3 do
						y = root.run(forced)
						for k = 1, y and y.n or 0 do
							if y.events[k].k == "D" and y.events[k].i == ev.i then
								at = y.events[k].t == ev.t and k or nil
								break
							end
						end
						if at then break end
						root.other = root.other or y -- state kept in upvalues sent this call elsewhere
					end
				end
				if not at then
					nodes[#nodes + 1] = { k = "Given", t = ev.t, neg = ev.neg, v = ev.v, w = x.w }
					i += 1
				else
					local ex, ey = limit, loopEnd(y, at + 1, y.n)
					ey = ey and ey - 1 or y.n
					local yend = ey
					local cx, cy = nil, nil
					if ev.id then
						cx, cy = siteEnd(x, i + 1, ex, ev.id), siteEnd(y, at + 1, ey, ev.id)
					end
					local function silent(run, from, to)
						for k = from, to do
							if run.events[k].k ~= "X" then return false end
						end
						return true
					end
					-- an `if` that only moves a VM's program counter shows its effect later on
					if cx and cy and not (silent(x, i + 1, cx - 1) and silent(y, at + 1, cy - 1)) then
						ex, ey = cx - 1, cy - 1
					else
						-- no common end marker: whatever both runs finish with follows the `if`
						while ex > i and ey > at and signature(x, ex) == signature(y, ey) do
							ex -= 1
							ey -= 1
						end
						while ex < limit and not (balancedTo(x, i + 1, ex) and balancedTo(y, at + 1, ey)) do
							ex += 1
							ey += 1
						end
						ex = math.min(ex, j)
					end
					local a = build(root, x, i + 1, ex, limit)
					local b = build(root, y, at + 1, ey, yend)
					if not ev.v then a, b = b, a end
					if #a == 0 and #b == 0 and not (root.told and root.told[name]) then -- `if d < best then best = d end`
						root.told = root.told or {}
						root.told[name] = true
						if ev.v then a = { { k = "C", t = "only changes variables", w = x.w } } else b = { { k = "C", t = "only changes variables", w = x.w } } end
						if not ev.v then a, b = b, a end
					end
					if #a > 0 or #b > 0 then
						nodes[#nodes + 1] = makeIf({ k = "If", t = ev.t, neg = ev.neg, a = a, b = b, w = x.w })
					end
					i = ex + 1
				end
			else
				i += 1
			end
		end
		if key and clock() < root.deadline then root.memo[key] = nodes end
		return nodes
	end

	-- reachable functions, breadth first ---------------------------------------------
	local function eachRef(nodes, visit)
		for _, n in nodes do
			if n.t then
				for id in n.t:gmatch(ENTRY .. "(%d+)" .. EXIT) do visit(n.w.refs[tonumber(id)]) end
			end
			if n.a then
				eachRef(n.a, visit)
				eachRef(n.b, visit)
			end
			if n.body then eachRef(n.body, visit) end
		end
	end

	-- what a run does, without the literals in it
	local function shape(x)
		local out = {}
		for k = 1, x.n do
			local e = x.events[k]
			if e.k ~= "X" then out[#out + 1] = e.k .. (e.t or ""):gsub('"[^"]*"', ""):gsub("%d+", "") end
		end
		return table.concat(out, "\n")
	end
	local function recorded(r)
		r.seen, r.paths = r.seen or {}, r.paths or {}
		return function(forced)
			local x = runRef(r, forced)
			r.seen[shape(x)] = true
			if #r.paths < 8 and x.nd == #forced then r.paths[#r.paths + 1] = table.clone(forced) end
			return x
		end
	end
	local function exploreRef(r)
		r.visited = true
		if clock() > opts.deadline then
			r.tree = { { k = "C", t = "not explored: time budget used up", w = r.world } }
			E.unfinished += 1
			return
		end
		E.callbacks += 1
		local root = { tried = {}, flips = 0, deadline = math.min(opts.deadline, clock() + (opts.rootBudget or 6)), run = recorded(r) }
		local x = root.run({})
		r.tree = build(root, x, 1, x.n)
		if root.other then
			r.again = build({ tried = {}, flips = 0, deadline = root.deadline, run = root.run }, root.other, 1, root.other.n)
		elseif not r.live and x.nd == 0 and not x.err and x.n > 0 and clock() < root.deadline then
			-- toggles keep state in upvalues: a second call can take another path
			local again = root.run({})
			if not sameRun(x, again) then
				r.again = build({ tried = {}, flips = 0, deadline = root.deadline, run = root.run }, again, 1, again.n)
			end
		end
	end
	local function exploreAll(nodes)
		local queue, head = {}, 1
		local function push(r)
			if not r.visited then
				r.visited = true
				queue[#queue + 1] = r
			end
		end
		eachRef(nodes, push)
		while queue[head] do
			local r = queue[head]
			head += 1
			exploreRef(r)
			eachRef(r.tree, push)
			if r.again then eachRef(r.again, push) end
		end
	end

	--[[
	Callbacks share state: a Heartbeat loop does nothing until a button has set
	`farm = true`. Every callback is run along its known paths, and after each
	one the others are called again to see whether they now do something new.
	]]
	local function exploreStates(W)
		local all, idle = {}, {}
		for _, r in W.refs do
			if r.seen and r.tree then
				all[#all + 1] = r
				if #r.tree == 0 then idle[#idle + 1] = r end
			end
		end
		local limit = math.min(opts.deadline, clock() + math.min(math.max((opts.deadline - clock()) * 0.4, 0), 3))
		local ceiling = math.min(MAX_HEAP, gcinfo() + 3e5)
		local function over() return clock() > limit or gcinfo() > ceiling end
		local function check(list, changed)
			for _, r in list do
				if over() then return end
				r.more = r.more or {}
				if r ~= changed and #r.more < 4 then
					local x = runRef(r, {})
					if x.n > 0 and not r.seen[shape(x)] and not x.timeout then
						r.seen[shape(x)] = true
						local tree = build({ tried = {}, flips = 0, deadline = math.min(limit, clock() + 1), run = recorded(r) }, x, 1, x.n)
						if #tree > 0 then
							r.more[#r.more + 1] = tree
							exploreAll(tree)
						end
					end
				end
			end
		end
		check(all)
		-- many callbacks: only those that did nothing are worth asking again
		local list = #all <= 60 and all or idle
		if #list == 0 then return end
		for _, r in all do
			for _, forced in table.clone(r.paths) do
				if over() then return end
				runRef(r, forced)
				check(list, r)
			end
		end
	end

	--- Explore everything. `checkpoint(result)` is called when usable partial results exist.
	function E.explore(source, checkpoint)
		local started = clock()
		local total = opts.deadline - started
		local x, err = E.runMain(source, {}, total * 0.3)
		if not x then return nil, err end
		if x.timeout and x.entry.light and not opts.fast then
			-- a heavy VM: leave its opcode dispatch native and start over
			opts.fast = true
			table.clear(opts.codeCache)
			started = clock()
			x = E.runMain(source, {}, (opts.deadline - started) * 0.6)
		end
		if opts.wantDeep and not opts.deep then
			-- the script hooks or inspects its own functions: rewrite it so that this works
			opts.deep = true
			table.clear(opts.codeCache)
			started = clock()
			local y = E.runMain(source, {}, (opts.deadline - started) * 0.5)
			if y and not y.timeout then x = y else
				opts.deep = false
				table.clear(opts.codeCache)
			end
		end
		local W, cost = x.w, clock() - started
		local out = { w = W, main = x, worlds = { W }, light = x.entry.light }
		-- first pass: default path and all callbacks, so a hard kill still leaves a result
		local flat = { tried = {}, flips = MAX_FLIPS_PER_ROOT, deadline = 0, run = function() end }
		out.tree = build(flat, x, 1, x.n)
		checkpoint(out)
		exploreAll(out.tree)
		checkpoint(out)
		-- second pass: the main script's own branches, each in a fresh world
		local root = { main = true, tried = {}, flips = 0, deadline = opts.deadline - math.max(cost * 1.5, 0.3), run = function(forced)
			local y = E.runMain(source, forced, math.max(cost * 3, 1))
			if y then out.worlds[#out.worlds + 1] = y.w end
			return y
		end }
		if x.nd > 0 then
			out.tree = build(root, x, 1, x.n)
			exploreAll(out.tree)
		end
		-- functions the script defines but never calls
		out.uncalled = {}
		for _, r in W.refs do
			if r.site and not r.visited and not W.entered[r.site] then
				out.uncalled[#out.uncalled + 1] = r
			end
		end
		for _, r in out.uncalled do
			exploreRef(r)
			exploreAll(r.tree)
		end
		exploreStates(W)
		return out
	end

	-- rendering --------------------------------------------------------------------------
	local function indent(text)
		return "\t" .. text:gsub("\n", "\n\t")
	end

	-- identifiers that could be variables: not in strings, not member names
	local function eachWord(text, visit)
		text = text:gsub("\\.", ""):gsub('"[^"]*"', '""')
		for prev, word in text:gmatch("([%.:]?)([%a_][%w_]*)") do
			if prev == "" then visit(word) end
		end
	end
	local function declared(nodes, into)
		for _, n in nodes do
			if n.d then
				for name in n.d:gmatch("[%w_]+") do into[name] = true end
			end
			if n.a then
				declared(n.a, into)
				declared(n.b, into)
			end
			if n.body then declared(n.body, into) end
		end
		return into
	end

	-- `f(arg1, arg2, ..., arg5)` where the rest is only ever passed on reads `f(...)`
	local function foldTail(r)
		r.folded = true
		local trees = { r.tree or {}, r.again or {} }
		for _, t in r.more or {} do trees[#trees + 1] = t end
		local texts = {}
		local function own(nodes)
			for _, n in nodes do
				if n.t then texts[#texts + 1] = n end
				if n.a then own(n.a) own(n.b) end
				if n.body then own(n.body) end
			end
		end
		for _, t in trees do own(t) end
		local function mentions(name)
			local c = 0
			for _, n in texts do eachWord(n.t, function(w) if w == name then c += 1 end end) end
			return c
		end
		local nested = {}
		local seen = { [r] = true }
		local function inner(nodes)
			eachRef(nodes, function(q)
				if seen[q] or not q.tree then return end
				seen[q] = true
				for _, t in { q.tree, q.again or {} } do
					local function walk(list)
						for _, n in list do
							if n.t then eachWord(n.t, function(w) nested[w] = true end) end
							if n.a then walk(n.a) walk(n.b) end
							if n.body then walk(n.body) end
						end
					end
					walk(t)
					inner(t)
				end
			end)
		end
		for _, t in trees do inner(t) end
		for k = 1, #r.tail - 1 do
			local run = table.concat(r.tail, ", ", k)
			local total, free = 0, true
			for q = k, #r.tail do
				total += mentions(r.tail[q])
				free = free and not nested[r.tail[q]]
			end
			local hits = 0
			for _, n in texts do
				local at = 1
				while true do
					local a, b = n.t:find(run, at, true)
					if not a then break end
					if n.t:find("^%s*[%)}]", b + 1) then hits += 1 end
					at = b + 1
				end
			end
			if free and hits > 0 and total == hits * (#r.tail - k + 1) then
				for _, n in texts do
					local at = 1
					while true do
						local a, b = n.t:find(run, at, true)
						if not a then break end
						n.t = n.t:sub(1, a - 1) .. "..." .. n.t:sub(b + 1)
						at = a + 3
					end
				end
				local list = {}
				for name in (r.shown or ""):gmatch("[^,%s]+") do
					if name == r.tail[k] then break end
					list[#list + 1] = name
				end
				list[#list + 1] = "..."
				r.shown, r.trimmed = table.concat(list, ", "), true
				return
			end
		end
	end

	function E.render(out, final)
		E.branches, E.skipped = 0, 0
		if final then
			for _, W in out.worlds do
				for _, q in W.refs do
					if q.tail and q.tree and not q.folded then foldTail(q) end
				end
			end
		end
		local uses, refUses = {}, {}
		local seenRef = {}
		local count
		local function words(nodes)
			for _, n in nodes do
				if n.t and n.k ~= "C" then
					eachWord(n.t, function(word) uses[word] = (uses[word] or 0) + 1 end)
				end
				if n.a then
					words(n.a)
					words(n.b)
				end
				if n.body then words(n.body) end
			end
		end
		function count(nodes)
			words(nodes)
			eachRef(nodes, function(r)
				refUses[r] = (refUses[r] or 0) + 1
				if not seenRef[r] then
					seenRef[r] = true
					if r.tree then count(r.tree) end
					if r.again then count(r.again) end
					for _, tree in r.more or {} do count(tree) end
				end
			end)
		end
		count(out.tree)
		for _, r in out.uncalled or {} do
			if not seenRef[r] then
				seenRef[r] = true
				count(r.tree)
			end
		end

		local renderNodes
		local hoisted, active, outer = {}, {}, {}
		local live = 0 -- locals visible at this point of the function being written
		local function functionText(r, name)
			if not r.source and not r.trimmed and r.tree then
				-- VM closures declare spare parameters
				r.trimmed = true
				local list = (r.shown or ""):split(", ")
				while #list > 0 and not uses[list[#list]] and (r.generic or list[#list]:find("^arg%d")) do table.remove(list) end
				r.shown = table.concat(list, ", ")
			end
			local head = (name and "function " .. name or "function") .. "(" .. (r.shown or "") .. ")"
			if active[r] then return head .. " --[[ recursive ]] end" end
			if not r.tree then return head .. " --[[ not explored ]] end" end
			active[r] = true
			local outerLocals = live
			live = 0
			local body = renderNodes(r.tree)
			if r.again then
				local last = r.tree[#r.tree]
				if last and last.k == "S" and last.t:sub(1, 6) == "return" then body = "do\n" .. indent(body) .. "\nend" end -- nothing may follow a return
				body ..= (body == "" and "" or "\n") .. "-- called again, its state has changed:\ndo\n" .. indent(renderNodes(r.again)) .. "\nend"
			end
			for _, tree in r.more or {} do
				local text = renderNodes(tree)
				if text ~= "" then
					local last = r.tree[#r.tree]
					if last and last.k == "S" and last.t:sub(1, 6) == "return" and not r.again and body:sub(1, 3) ~= "do\n" then body = "do\n" .. indent(body) .. "\nend" end
					body ..= (body == "" and "" or "\n") .. "-- once another callback has changed the script's state:\ndo\n" .. indent(text) .. "\nend"
				end
			end
			live = outerLocals
			active[r] = nil
			if body == "" then return head .. " end" end
			return head .. "\n" .. indent(body) .. "\nend"
		end
		local function expand(n, text, lead)
			-- a plain scan: a pattern that starts at the line would be quadratic on packed 40 KB strings
			local first = text:find(ENTRY, 1, true)
			if not first then return text end
			local out, at = {}, 1
			while first do
				local id, stop = text:match("^(%d+)" .. EXIT .. "()", first + 1)
				if not id then
					out[#out + 1] = text:sub(at, first)
					at = first + 1
				else
					local before = text:sub(at, first - 1)
					local cut = 0
					while true do
						local nl = before:find("\n", cut + 1, true)
						if not nl then break end
						cut = nl
					end
					local tabs = before:match("^\t*", cut + 1)
					local r = n.w.refs[tonumber(id)]
					local code
					if (refUses[r] or 0) > 1 then
						if not hoisted[r] then
							local base = r.named and r.named:match("^[%a_][%w_]*$") or "fn_" .. r.id
							hoisted[r] = base
							lead[#lead + 1] = "local " .. functionText(r, base)
						end
						code = hoisted[r]
					else
						code = functionText(r)
					end
					out[#out + 1] = before
					out[#out + 1] = tabs ~= "" and code:gsub("\n", "\n" .. tabs) or code
					at = stop
				end
				first = text:find(ENTRY, at, true)
			end
			out[#out + 1] = text:sub(at)
			return table.concat(out)
		end

		local function ifText(n, word)
			local cond = expand(n, n.t, {})
			local a, b = n.a, n.b
			E.branches += 1
			if #a == 0 then
				a, b = b, a
				cond = n.neg or "not " .. (n.t:find("^[%w_%.:]+$") and n.t or "(" .. n.t .. ")")
			end
			local text = word .. " " .. cond .. " then\n" .. indent(renderNodes(a))
			if #b == 1 and b[1].k == "If" then
				return text .. "\n" .. ifText(b[1], "elseif")
			elseif #b > 0 then
				local body = renderNodes(b)
				if body ~= "" then text ..= "\nelse\n" .. indent(body) end
			end
			return text .. "\nend"
		end

		function renderNodes(nodes)
			local chunks = {}
			local merged = false
			local entry = live
			local function declare(names) -- Luau allows 200 locals per function; later ones become globals
				local count = select(2, (names or ""):gsub(",", "")) + 1
				if live + count > 150 then return "" end
				live += count
				return "local "
			end
			for index, n in nodes do
				local following = nodes[index + 1]
				if merged then
					merged = false
				elseif n.k == "S" and n.d and following and following.k == "S" and following.t == "return " .. n.d and uses[n.d] == 1 then
					merged = true
					local lead = {}
					local text = "return " .. expand(n, n.t, lead)
					for _, l in lead do chunks[#chunks + 1] = l end
					chunks[#chunks + 1] = text
				elseif n.k == "S" and n.silent and not uses[n.d] then
					continue
				elseif n.k == "S" then
					local lead = {}
					local text = expand(n, n.t, lead)
					if n.d then
						local used = false
						for name in n.d:gmatch("[%w_]+") do used = used or uses[name] ~= nil end
						if used then text = (outer[n.d] and "" or declare(n.d)) .. n.d .. " = " .. text end
					end
					for _, l in lead do chunks[#chunks + 1] = declare() .. l:sub(7) end
					if text:sub(1, 7) == "return " and index < #nodes then text = "do " .. text .. " end" end
					chunks[#chunks + 1] = text
				elseif n.k == "C" then
					chunks[#chunks + 1] = "-- " .. n.t:gsub("\n", "\n-- ")
				elseif n.k == "Loop" and n.close then -- a protected call
					local used = false
					for name in n.d:gmatch("[%w_]+") do used = used or uses[name] ~= nil end
					local inner = renderNodes(n.body)
					if not used then
						if inner ~= "" then chunks[#chunks + 1] = inner end
						continue
					end
					local names, list = declared(n.body, {}), {}
					local function scan(nodesAfter)
						for _, m in nodesAfter do
							if m.t then eachWord(m.t, function(word)
								if names[word] and not outer[word] then
									outer[word] = true
									list[#list + 1] = word
								end
							end) end
							if m.a then scan(m.a) scan(m.b) end
							if m.body then scan(m.body) end
							eachRef({ { t = m.t, w = m.w } }, function(q)
								if q.tree and not active[q] and not names[q] then
									names[q] = true
									scan(q.tree)
								end
							end)
						end
					end
					scan(table.move(nodes, index + 1, #nodes, 1, {}))
					if #list > 0 then
						table.sort(list)
						inner = renderNodes(n.body)
						local text = table.concat(list, ", ")
						if declare(text) ~= "" then chunks[#chunks + 1] = "local " .. text end
					end
					chunks[#chunks + 1] = declare(n.d) .. n.d .. " = " .. n.t .. "\n" .. indent(inner) .. "\nend)"
				elseif n.k == "Loop" then
					chunks[#chunks + 1] = n.t .. "\n" .. indent(renderNodes(n.body)) .. "\nend"
				elseif n.k == "Given" then
					E.skipped += 1
					if index < #nodes then
						chunks[#chunks + 1] = "-- here: " .. (n.v and n.t or n.neg or "not (" .. n.t .. ")"):gsub("\n%s*", " ")
					end
				else
					-- a variable first set inside the branches but needed after them
					if index < #nodes and #nodes < 1500 then
						local names, need = declared(n.a, declared(n.b, {})), {}
						if next(names) then
							local function scan(list, seen)
								for k = 1, #list do
									local m = list[k]
									if m.t then eachWord(m.t, function(word)
										if names[word] and not outer[word] then need[word] = true end
									end) end
									if m.a then scan(m.a, seen) scan(m.b, seen) end
									if m.body then scan(m.body, seen) end
									eachRef({ { t = m.t, w = m.w } }, function(r)
										if not seen[r] and r.tree then
											seen[r] = true
											scan(r.tree, seen)
										end
									end)
								end
							end
							scan(table.move(nodes, index + 1, #nodes, 1, {}), {})
							local list = {}
							for name in need do
								outer[name] = true
								list[#list + 1] = name
							end
							if #list > 0 then
								table.sort(list)
								local names = table.concat(list, ", ")
								if declare(names) ~= "" then chunks[#chunks + 1] = "local " .. names end
							end
						end
					end
					chunks[#chunks + 1] = ifText(n, "if")
				end
			end
			live = entry
			return table.concat(chunks, "\n")
		end

		local text = renderNodes(out.tree)
		local parts = {}
		for _, r in out.uncalled or {} do
			if not hoisted[r] and #r.tree > 0 then
				local name = r.named
				local code = functionText(r)
				parts[#parts + 1] = name and (name:find("[.:]") and "" or "local ") .. "function " .. name .. code:sub(9) or "local _ = " .. code
			end
		end
		return text, table.concat(parts, "\n")
	end

	return E
end

return M
