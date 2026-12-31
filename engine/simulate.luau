--!nocheck
--[[
Living behaviour for objects the script created itself: signals that fire,
tweens that finish, joints, rays, curves, clamped properties.

Protectors run such probes and feed the answers into their key. Anything here
that would hide code in a readable script is limited to `W.light` (VM or
minified code); handlers run by these simulations are not part of the trace.
]]
local rb = require("@lune/roblox")
local api = require("./api")

return function(c)
	local W, S, METHODS = c.W, c.S, c.METHODS
	local info, real, plain, result, sym, isConst = c.info, c.real, c.plain, c.result, c.sym, c.isConst
	local emit, finish, ser, serArgs, atom, alloc, enumItem = c.emit, c.finish, c.ser, c.serArgs, c.atom, c.alloc, c.enumItem
	local V3, V2 = rb.Vector3.new, rb.Vector2.new
	local M = { count = 0 }
	-- objects the script made, oldest first; the ones it dropped are not kept alive
	local alive = setmetatable({}, { __mode = "k" })
	function M.add(o)
		M.count += 1
		alive[o] = M.count
	end
	local function made_()
		local out = {}
		for o in alive do out[#out + 1] = o end
		table.sort(out, function(a, b) return alive[a] < alive[b] end)
		return out
	end

	local function fixed(v) return result(v, ser(v), true) end
	local function isPart(i) return i.class ~= nil and api.isA(i.class, "BasePart") end
	local function made(i) return i.created == true end
	local function name(i) return plain(i.props.Name, "string") or i.name or i.class end

	-- running host work and handlers outside the trace --------------------------
	local function later(dt, f, ...)
		local x = W.newExec()
		x.deadline = math.min(os.clock() + 0.25, c.deadline)
		local co = W.start(x, f)
		W.queue[#W.queue + 1] = { co = co, at = W.now + dt, seq = #W.queue + W.resumes, args = table.pack(...), ghost = true }
	end
	local function fire(owner, key, ...)
		if not owner.handlers or not W.light and owner.class ~= "BindableEvent" then return end
		for _, h in owner.handlers[key] or {} do
			if h.live then
				if h.once then h.live = false end
				local args = table.pack(...)
				later(0, function() if h.live or h.once then h.f(table.unpack(args, 1, args.n)) end end)
			end
		end
	end
	M.fire = fire

	-- Frame events: a guard counts the heartbeats of a short wait. Only the first
	-- frames of a connection run, so a real game loop is still explored on its own.
	local FRAME = { Heartbeat = true, Stepped = true, RenderStepped = true, PreRender = true, PreAnimation = true, PreSimulation = true, PostSimulation = true }
	local frames = {}
	function M.frames(t)
		for k = #frames, 1, -1 do
			local h = frames[k]
			if not h.live or h.left <= 0 then
				table.remove(frames, k)
				continue
			end
			local n = math.min(h.left, math.floor(t * 60 + 1e-6))
			h.left -= n
			for frame = 1, n do
				later(frame / 60 - 1e-4, function()
					if not h.live then return end
					if h.once then h.live = false end
					local ok = pcall(function() if h.key == "Stepped" then h.f(W.now, 1 / 60) else h.f(1 / 60) end end)
					if not ok then h.live = false end
				end)
			end
		end
	end

	--- A handler was connected to `signal`.
	function M.connect(signal, connection, f, once)
		local owner = signal.owner and S[signal.owner]
		if owner and owner.class == "RunService" and FRAME[signal.key] and W.light and type(f) == "function" then
			local h = { f = f, live = true, once = once, left = 60, key = signal.key }
			frames[#frames + 1] = h
			S[connection].handler = h
			return
		end
		if not owner or not made(owner) or type(f) ~= "function" then return end
		owner.handlers = owner.handlers or {}
		local list = owner.handlers[signal.key] or {}
		owner.handlers[signal.key] = list
		local h = { f = f, live = true, once = once }
		list[#list + 1] = h
		S[connection].handler = h
	end
	METHODS.Disconnect = function(self, i)
		if i.handler then i.handler.live, i.handler.once = false, false end
		if W.light and i.ty == "RBXScriptConnection" then i.props.Connected = false end
		return false
	end
	METHODS.disconnect = METHODS.Disconnect

	-- property writes ------------------------------------------------------------
	local function clamp(i, k, v)
		if type(v) ~= "number" then return v end
		if i.class == "IntValue" and k == "Value" then return math.round(v) end
		if k == "Health" and i.class == "Humanoid" then
			return math.clamp(v, 0, plain(i.props.MaxHealth, "number") or 100)
		elseif k == "ImageTransparency" or k == "TextTransparency" and false then
			return math.clamp(v, 0, 1)
		elseif k == "FieldOfView" and i.class == "Camera" then
			return math.clamp(v, 1, 120)
		end
		return v
	end
	--- After `self[k] = value`.
	function M.written(self, k, value, old)
		local i = S[self]
		if i.ty ~= "Instance" then return end
		if W.light and (made(i) or i.class == "Camera") and not info(value) then
			value = clamp(i, k, value)
			i.props[k] = value
		end
		if made(i) then
			if k == "Position" or k == "CFrame" or k == "Parent" or k == "Anchored" then i.since = W.now end
			if not rawequal(old, value) then
				fire(i, "prop:" .. tostring(k))
				if api.isA(i.class, "ValueBase") then
					if k == "Value" then fire(i, "Changed", value) end
				else
					fire(i, "Changed", k)
				end
				if k == "Health" then fire(i, "HealthChanged", value) end
				if k == "Parent" then
					fire(i, "AncestryChanged", self, value)
					if info(value) then fire(S[value], "ChildAdded", self) end
				end
			end
		end
		if i.class == "Lighting" and k == "ClockTime" and type(value) == "number" then i.minutes = value * 60 end
	end
	function M.attribute(i, key, value)
		if not made(i) then return end
		fire(i, "attr:" .. tostring(key))
		fire(i, "AttributeChanged", key)
	end

	-- computed properties, asked before the documented default -------------------
	local function inWorkspace(self)
		local v, n = self, 0
		while info(v) and n < 100 do
			if S[v].class == "Workspace" then return true end
			v, n = S[v].props.Parent, n + 1
		end
		return false
	end
	local function absolute(self)
		local i = S[self]
		local parent = info(i.props.Parent) and i.props.Parent
		local pi = parent and S[parent]
		local size, at = V2(1920, 1080), V2(0, 0)
		if pi and pi.class and api.isA(pi.class, "GuiObject") then size, at = absolute(parent) end
		if api.isA(i.class, "LayerCollector") then return V2(1920, 1080), V2(0, 0) end
		local s, p, a = real(i.props.Size), real(i.props.Position), real(i.props.AnchorPoint)
		local w, h, x, y = 0, 0, at.X, at.Y
		if typeof(s) == "UDim2" then w, h = s.X.Scale * size.X + s.X.Offset, s.Y.Scale * size.Y + s.Y.Offset end
		if typeof(p) == "UDim2" then x, y = x + p.X.Scale * size.X + p.X.Offset, y + p.Y.Scale * size.Y + p.Y.Offset end
		if typeof(a) == "Vector2" then x, y = x - a.X * w, y - a.Y * h end
		return V2(w, h), V2(x, y)
	end
	function M.read(self, i, k)
		if not W.light then return nil end
		if k == "AbsoluteSize" or k == "AbsolutePosition" then
			if i.class and (api.isA(i.class, "GuiObject") or api.isA(i.class, "LayerCollector")) then
				local size, at = absolute(self)
				return fixed(k == "AbsoluteSize" and size or at)
			end
		elseif (k == "Position" or k == "CFrame" or k == "AssemblyLinearVelocity" or k == "Velocity") and i.since and isPart(i) and i.props.Anchored ~= true and W.now - i.since > 0.01 and inWorkspace(self) then
			local t = W.now - i.since
			if k == "AssemblyLinearVelocity" or k == "Velocity" then return fixed(V3(0, -196.2 * t, 0)) end
			local cf = real(i.props.CFrame)
			if typeof(cf) == "CFrame" then
				cf = cf + V3(0, -98.1 * t * t, 0)
				return fixed(k == "CFrame" and cf or cf.Position)
			end
		elseif k == "Length" and i.keys then
			return #i.keys
		elseif k == "IsLoaded" and i.class == "Sound" then
			return false
		end
		return nil
	end

	-- hierarchy --------------------------------------------------------------------
	for method, test in {
		FindFirstAncestor = function(a, n) return name(a) == n end,
		FindFirstAncestorOfClass = function(a, n) return a.class == n end,
		FindFirstAncestorWhichIsA = function(a, n) return a.class ~= nil and api.isA(a.class, n) end,
	} do
		local symbolic = METHODS[method]
		METHODS[method] = function(self, i, n)
			if not made(i) then return symbolic(self, i, n) end
			local v, wanted = i.props.Parent, plain(n, "string")
			while info(v) do
				if test(S[v], wanted) then return true, v end
				if not made(S[v]) and S[v].class ~= "Workspace" and S[v].class ~= "DataModel" then return symbolic(self, i, n) end
				v = S[v].props.Parent
			end
			return true, nil
		end
	end
	METHODS.ClearAllChildren = function(self, i)
		for _, kid in table.clone(i.kidList or {}) do
			S[kid].props.Parent, S[kid].wasIn, S[kid].locked = nil, nil, true
		end
		if i.kidList then table.clear(i.kidList) end
		return false
	end

	-- humanoids and animation --------------------------------------------------------
	METHODS.TakeDamage = function(self, i, amount)
		local d = real(amount)
		if made(i) and W.light and type(d) == "number" then
			emit(atom(self) .. ":TakeDamage(" .. ser(amount) .. ")")
			local before = plain(i.props.Health, "number") or 100
			local now = math.clamp(before - d, 0, plain(i.props.MaxHealth, "number") or 100)
			i.props.Health = now
			if now ~= before then
				fire(i, "HealthChanged", now)
				fire(i, "prop:Health")
			end
			return true
		end
		return false
	end
	METHODS.GetPlayingAnimationTracks = function(self, i)
		return made(i), {}
	end

	-- joints ---------------------------------------------------------------------------
	local function joints(self)
		local out, others = {}, {}
		for _, j in made_() do
			local ji = S[j]
			if ji.class and api.isA(ji.class, "JointInstance") or ji.class == "WeldConstraint" then
				local a, b = ji.props.Part0, ji.props.Part1
				if info(a) and info(b) and info(ji.props.Parent) and (rawequal(a, self) or rawequal(b, self)) then
					out[#out + 1] = j
					others[#others + 1] = rawequal(a, self) and b or a
				end
			end
		end
		return out, others
	end
	METHODS.GetJoints = function(self, i)
		if not made(i) then return false end
		return true, (joints(self))
	end
	METHODS.GetConnectedParts = function(self, i, recursive)
		if not made(i) then return false end
		local seen, out = { [self] = true }, { self }
		local at = 1
		while out[at] do
			local _, others = joints(out[at])
			for _, o in others do
				if not seen[o] then
					seen[o] = true
					out[#out + 1] = o
				end
			end
			if real(recursive) ~= true then break end
			at += 1
		end
		return true, out
	end

	-- space queries over the parts the script made ---------------------------------------
	local function solid()
		local out = {}
		for _, p in made_() do
			local i = S[p]
			if isPart(i) and inWorkspace(p) then
				local cf, size = real(c.index(p, "CFrame")), real(c.index(p, "Size"))
				if typeof(cf) == "CFrame" and typeof(size) == "Vector3" then out[#out + 1] = { part = p, i = i, cf = cf, size = size } end
			end
		end
		return out
	end
	local function excluded(params, part)
		local p = info(params)
		if not p then return false end
		local listed = false
		for _, item in type(p.props.FilterDescendantsInstances) == "table" and p.props.FilterDescendantsInstances or {} do
			local v = part
			while info(v) do
				if rawequal(v, item) then listed = true break end
				v = S[v].props.Parent
			end
		end
		local include = info(p.props.FilterType) and p.props.FilterType.Name == "Include"
		return listed ~= include
	end
	METHODS.Raycast = function(self, i, origin, direction, params)
		local o, d = real(origin), real(direction)
		if not W.light or typeof(o) ~= "Vector3" or typeof(d) ~= "Vector3" then return false end
		local best
		for _, s in solid() do
			if not excluded(params, s.part) then
				local lo, ld = s.cf:PointToObjectSpace(o), s.cf:VectorToObjectSpace(d)
				local t0, t1, axis, sign = 0, 1, nil, 1
				for _, k in { "X", "Y", "Z" } do
					local half = s.size[k] / 2
					if math.abs(ld[k]) < 1e-9 then
						if math.abs(lo[k]) > half then t0 = 2 end
					else
						local a, b = (-half - lo[k]) / ld[k], (half - lo[k]) / ld[k]
						if a > b then a, b = b, a end
						if a > t0 then t0, axis, sign = a, k, ld[k] > 0 and -1 or 1 end
						t1 = math.min(t1, b)
					end
				end
				if axis and t0 <= t1 and (not best or t0 < best.t) then
					local n = V3(axis == "X" and sign or 0, axis == "Y" and sign or 0, axis == "Z" and sign or 0)
					best = { t = t0, part = s.part, normal = s.cf:VectorToWorldSpace(n) }
				end
			end
		end
		if not best then return false end
		return true, finish(atom(self) .. ":Raycast(" .. serArgs(origin, direction, params) .. ")", "result", function(n)
			return sym({ expr = n, ty = "RaycastResult", closed = true, props = {
				Instance = best.part, Position = fixed(o + d * best.t), Normal = fixed(best.normal), Distance = d.Magnitude * best.t,
				Material = c.index(best.part, "Material"),
			} })
		end)
	end
	local function boundsQuery(test)
		return function(self, i, at, extent, params)
			local a, e = real(at), real(extent)
			if not W.light then return false end
			local out = {}
			for _, s in solid() do
				if not excluded(params, s.part) and test(a, e, s) then out[#out + 1] = s.part end
			end
			if #out == 0 then return false end
			return true, out
		end
	end
	METHODS.GetPartBoundsInBox = boundsQuery(function(a, e, s)
		if typeof(a) ~= "CFrame" or typeof(e) ~= "Vector3" then return false end
		local d = a:PointToObjectSpace(s.cf.Position)
		return math.abs(d.X) <= (e.X + s.size.X) / 2 and math.abs(d.Y) <= (e.Y + s.size.Y) / 2 and math.abs(d.Z) <= (e.Z + s.size.Z) / 2
	end)
	METHODS.GetPartBoundsInRadius = boundsQuery(function(a, r, s)
		if typeof(a) ~= "Vector3" or type(r) ~= "number" then return false end
		local d = s.cf:PointToObjectSpace(a)
		local h = s.size / 2
		local near = V3(math.clamp(d.X, -h.X, h.X), math.clamp(d.Y, -h.Y, h.Y), math.clamp(d.Z, -h.Z, h.Z))
		return (near - d).Magnitude <= r
	end)

	-- several results at once ----------------------------------------------------------------
	local function several(expr, hints, values)
		local names = {}
		for k, h in hints do names[k] = alloc(h) end
		emit(expr, table.concat(names, ", "))
		local out = {}
		for k, v in values do out[k] = sym({ expr = names[k], ty = typeof(v), val = v }) end
		return true, table.unpack(out, 1, #hints)
	end
	for _, method in { "WorldToViewportPoint", "WorldToScreenPoint" } do
		METHODS[method] = function(self, i, point)
			return several(atom(self) .. ":" .. method .. "(" .. ser(point) .. ")", { "screenPoint", "onScreen" }, { V3(960, 540, 20), true })
		end
	end
	METHODS.GetGuiInset = function(self)
		return several(atom(self) .. ":GetGuiInset()", { "topLeftInset", "bottomRightInset" }, { V2(0, 36), V2(0, 0) })
	end

	METHODS.GetPlayerByUserId = function(self, i, id)
		local me = i.class == "Players" and i.props.LocalPlayer
		if me and rawequal(id, S[me].props.UserId) then return true, me end
		if real(id) == 0 and not info(id) then return true, nil end
		return false
	end

	-- lighting clock -------------------------------------------------------------------------
	METHODS.SetMinutesAfterMidnight = function(self, i, m)
		local v = real(m)
		if W.light and type(v) == "number" then
			emit(atom(self) .. ":SetMinutesAfterMidnight(" .. ser(m) .. ")")
			i.minutes = v % 1440
			i.props.ClockTime = i.minutes / 60
			i.props.TimeOfDay = string.format("%02d:%02d:%02d", i.minutes // 60, i.minutes % 60 // 1, i.minutes * 60 % 60 // 1)
			return true
		end
		return false
	end
	METHODS.GetMinutesAfterMidnight = function(self, i)
		return i.minutes ~= nil and W.light, i.minutes
	end

	-- models ---------------------------------------------------------------------------------------
	METHODS.GetScale = function(self, i)
		return made(i), i.scale or 1
	end
	METHODS.ScaleTo = function(self, i, factor)
		local f = real(factor)
		if made(i) and type(f) == "number" and f > 0 then
			local by = f / (i.scale or 1)
			local pivot = real(select(2, METHODS.GetPivot(self, i)))
			local function grow(o)
				for _, kid in o.kidList or {} do
					local k = S[kid]
					if isPart(k) then
						local size, cf = real(c.index(kid, "Size")), real(c.index(kid, "CFrame"))
						local d = pivot:PointToObjectSpace(cf.Position)
						local at = pivot:PointToWorldSpace(d * by)
						k.props.Size, k.props.CFrame, k.props.Position = fixed(size * by), fixed(cf - cf.Position + at), fixed(at)
					end
					grow(k)
				end
			end
			grow(i)
			i.scale = f
		end
		return false
	end

	-- tweens ------------------------------------------------------------------------------------------
	local create = METHODS.Create
	METHODS.Create = function(self, i, target, tweenInfo, goal)
		if i.class ~= "TweenService" or not W.light or not info(target) or not info(tweenInfo) or type(goal) ~= "table" then
			if create then return create(self, i, target, tweenInfo, goal) end
			return false
		end
		return true, finish(atom(self) .. ":Create(" .. serArgs(target, tweenInfo, goal) .. ")", "tween", function(n)
			return c.instance("Tween", n, { name = "Tween", created = true, unique = true, tween = { target = target, goal = goal, run = 0 }, props = {
				Instance = target, TweenInfo = tweenInfo, PlaybackState = enumItem("PlaybackState", "Begin"),
			} })
		end)
	end
	local function state(i, s)
		i.props.PlaybackState = enumItem("PlaybackState", s)
		fire(i, "prop:PlaybackState")
	end
	METHODS.Play = function(self, i)
		local t = i.tween
		if not t then return false end
		local p = S[i.props.TweenInfo].props
		local times = (plain(p.RepeatCount, "number") or 0) + 1
		local length = (plain(p.Time, "number") or 1) * math.max(times, 1) * (p.Reverses == true and 2 or 1) + (plain(p.DelayTime, "number") or 0)
		t.run += 1
		local run = t.run
		state(i, "Playing")
		t.ends = times > 0 and W.now + length or math.huge
		if times > 0 then
			later(length, function()
				if t.run ~= run then return end
				local o = S[t.target]
				if made(o) and p.Reverses ~= true then
					for k, v in t.goal do
						local old = o.props[k]
						o.props[k] = v
						M.written(t.target, k, v, old)
					end
				end
				state(i, "Completed")
				fire(i, "Completed", i.props.PlaybackState)
			end)
		end
		return false
	end
	local function stop(final)
		return function(self, i)
			if i.tween then
				i.tween.run += 1
				state(i, final)
				if final == "Cancelled" then fire(i, "Completed", i.props.PlaybackState) end
			end
			return false
		end
	end
	METHODS.Cancel, METHODS.Pause = stop("Cancelled"), stop("Paused")
	METHODS.SmoothDamp = function(self, i, current, target, velocity, smooth, maxSpeed, dt)
		local a, b, v, s = real(current), real(target), real(velocity), real(smooth)
		if i.class ~= "TweenService" or type(a) ~= "number" or type(b) ~= "number" or type(v) ~= "number" then return false end
		local cap, step = real(maxSpeed) or math.huge, real(dt) or 1 / 60
		s = math.max(s or 0.1, 0.0001)
		local omega = 2 / s
		local x = omega * step
		local decay = 1 / (1 + x + 0.48 * x * x + 0.235 * x * x * x)
		local change = math.clamp(a - b, -cap * s, cap * s)
		local goal = a - change
		local temp = (v + omega * change) * step
		local nv = (v - omega * temp) * decay
		local out = goal + (change + temp) * decay
		if (b - a > 0) == (out > b) then out, nv = b, (b - b) / step end
		if math.abs(out - a) > cap * step then out = a + math.sign(out - a) * cap * step end
		local const = isConst(current) and isConst(target) and isConst(velocity)
		if const then return true, out, nv end
		return several(atom(self) .. ":SmoothDamp(" .. serArgs(current, target, velocity, smooth, maxSpeed, dt) .. ")", { "value", "velocity" }, { out, nv })
	end

	-- curves and paths ------------------------------------------------------------------------------------
	local function isCurve(i) return made(i) and (i.class == "FloatCurve" or i.class == "RotationCurve" or i.class == "ValueCurve") end
	METHODS.InsertKey = function(self, i, key)
		if not isCurve(i) or not info(key) then return false end
		i.keys = i.keys or {}
		local t = plain(S[key].props.Time, "number") or 0
		local at = 1
		while i.keys[at] and (plain(S[i.keys[at]].props.Time, "number") or 0) < t do at += 1 end
		local exists = i.keys[at] and plain(S[i.keys[at]].props.Time, "number") == t
		if exists then i.keys[at] = key else table.insert(i.keys, at, key) end
		emit(atom(self) .. ":InsertKey(" .. ser(key) .. ")")
		return true, { not exists, at }
	end
	METHODS.SetKeys = function(self, i, keys)
		if not isCurve(i) or type(keys) ~= "table" then return false end
		i.keys = table.clone(keys)
		table.sort(i.keys, function(a, b) return plain(S[a].props.Time, "number") < plain(S[b].props.Time, "number") end)
		emit(atom(self) .. ":SetKeys(" .. ser(keys) .. ")")
		return true, #keys
	end
	METHODS.GetKeys = function(self, i) return isCurve(i), table.clone(i.keys or {}) end
	METHODS.GetKeyAtIndex = function(self, i, at)
		if not isCurve(i) then return false end
		local k = (i.keys or {})[real(at)]
		if not k then error("Index out of range", 0) end
		return true, k
	end
	METHODS.RemoveKeyAtIndex = function(self, i, at, count)
		if not isCurve(i) then return false end
		local n = 0
		for _ = 1, real(count) or 1 do
			if table.remove(i.keys or {}, real(at)) then n += 1 end
		end
		return true, n
	end
	METHODS.GetValueAtTime = function(self, i, time)
		if not isCurve(i) or not i.keys or #i.keys == 0 then return isCurve(i), nil end
		local t = plain(time, "number")
		local keys = i.keys
		local a = S[keys[1]].props
		if t <= plain(a.Time, "number") then return true, a.Value end
		for k = 2, #keys do
			local p, q = S[keys[k - 1]].props, S[keys[k]].props
			local t0, t1 = plain(p.Time, "number"), plain(q.Time, "number")
			if t <= t1 then
				local mode = info(p.Interpolation) and S[p.Interpolation].item
				if mode == "Constant" then return true, p.Value end
				local s = (t - t0) / (t1 - t0)
				local x, y = real(p.Value), real(q.Value)
				if type(x) == "number" then
					if mode == "Cubic" then
						local m0, m1 = plain(p.RightTangent, "number") or 0, plain(q.LeftTangent, "number") or 0
						local d = t1 - t0
						return true, (2 * s ^ 3 - 3 * s ^ 2 + 1) * x + (s ^ 3 - 2 * s ^ 2 + s) * d * m0 + (-2 * s ^ 3 + 3 * s ^ 2) * y + (s ^ 3 - s ^ 2) * d * m1
					end
					return true, x + (y - x) * s
				end
				local ok, v = pcall(function() return x:Lerp(y, s) end)
				return true, ok and fixed(v) or p.Value
			end
		end
		return true, S[keys[#keys]].props.Value
	end
	METHODS.SetControlPoints = function(self, i, points)
		if not made(i) or type(points) ~= "table" then return false end
		i.points = table.clone(points)
		return false
	end
	METHODS.GetControlPoints = function(self, i) return made(i) and i.class == "Path2D", table.clone(i.points or {}) end
	METHODS.GetControlPoint = function(self, i, at) return made(i) and i.class == "Path2D", (i.points or {})[real(at)] end
	METHODS.UpdateControlPoint = function(self, i, at, point)
		if made(i) and i.points and i.points[real(at)] then i.points[real(at)] = point end
		return false
	end
	METHODS.InsertControlPoint = function(self, i, at, point)
		if made(i) then
			i.points = i.points or {}
			table.insert(i.points, math.clamp(real(at), 1, #i.points + 1), point)
		end
		return false
	end
	METHODS.RemoveControlPoint = function(self, i, at)
		if made(i) and i.points then table.remove(i.points, real(at)) end
		return false
	end
	METHODS.GetMaxControlPoints = function(self, i) return made(i), 250 end
	local function onPath(i, t)
		local pts = i.points or {}
		if #pts == 0 then return rb.UDim2.new(0, 0, 0, 0), V2(0, 0) end
		if #pts == 1 then return real(S[pts[1]].props.Position), V2(0, 0) end
		local at = math.clamp(t, 0, 1) * (#pts - 1)
		local k = math.min(at // 1, #pts - 2)
		local s = at - k
		local a, b = S[pts[k + 1]].props, S[pts[k + 2]].props
		local p0, p3 = real(a.Position), real(b.Position)
		local p1, p2 = p0 + real(a.RightTangent), p3 + real(b.LeftTangent)
		local w0, w1, w2, w3 = (1 - s) ^ 3, 3 * (1 - s) ^ 2 * s, 3 * (1 - s) * s ^ 2, s ^ 3
		local function mix(axis, part) return p0[axis][part] * w0 + p1[axis][part] * w1 + p2[axis][part] * w2 + p3[axis][part] * w3 end
		local function slope(axis)
			return 3 * (1 - s) ^ 2 * (p1[axis].Offset - p0[axis].Offset) + 6 * (1 - s) * s * (p2[axis].Offset - p1[axis].Offset) + 3 * s ^ 2 * (p3[axis].Offset - p2[axis].Offset)
		end
		local tangent = V2(slope("X"), slope("Y"))
		if tangent.Magnitude < 1e-6 then tangent = V2(p3.X.Offset - p0.X.Offset, p3.Y.Offset - p0.Y.Offset) end
		return rb.UDim2.new(mix("X", "Scale"), math.round(mix("X", "Offset")), mix("Y", "Scale"), math.round(mix("Y", "Offset"))), tangent
	end
	for _, method in { "GetPositionOnCurve", "GetPositionOnCurveArcLength" } do
		METHODS[method] = function(self, i, t) return made(i), made(i) and fixed((onPath(i, plain(t, "number")))) end
	end
	for _, method in { "GetTangentOnCurve", "GetTangentOnCurveArcLength" } do
		METHODS[method] = function(self, i, t) return made(i), made(i) and fixed((select(2, onPath(i, plain(t, "number"))))) end
	end

	METHODS.Fire = function(self, i, ...)
		if made(i) and i.class == "BindableEvent" then fire(i, "Event", ...) end
		return false
	end
	return M
end
