--!nocheck
-- A bounded virtual-time TweenService approximation. The host supplies the
-- clock, scheduler, mock instances and signals; this is not frame accurate.
local Tween = {}

function Tween.new(deps, api)
    local Enum = deps.roblox.Enum
    local infos, states, active = {}, {}, {}
    local playback = Enum.PlaybackState

    local function enumOf(value, family)
        return deps.typeof(value) == 'EnumItem' and value.EnumType == family
    end
    local function finite(value)
        return type(value) == 'number' and value == value and value ~= math.huge and value ~= -math.huge
    end
    local function newInfo(duration, style, direction, repeatCount, reverses, delay)
        duration = duration == nil and 1 or duration
        if style == nil then style = Enum.EasingStyle.Quad end
        if direction == nil then direction = Enum.EasingDirection.Out end
        repeatCount = repeatCount == nil and 0 or repeatCount
        if reverses == nil then reverses = false end
        delay = delay == nil and 0 or delay
        assert(finite(duration) and duration >= 0, 'Time must be a nonnegative finite number')
        assert(enumOf(style, Enum.EasingStyle), 'EasingStyle must be an EasingStyle')
        assert(enumOf(direction, Enum.EasingDirection), 'EasingDirection must be an EasingDirection')
        assert(finite(repeatCount) and repeatCount % 1 == 0 and repeatCount >= -1, 'invalid RepeatCount')
        assert(type(reverses) == 'boolean', 'Reverses must be boolean')
        assert(finite(delay) and delay >= 0, 'DelayTime must be a nonnegative finite number')
        local info = newproxy(true)
        local state = {Time=duration, EasingStyle=style, EasingDirection=direction,
            RepeatCount=repeatCount, Reverses=reverses, DelayTime=delay}
        infos[info], api.mockTypes[info] = state, 'TweenInfo'
        local mt = getmetatable(info)
        mt.__index = function(_, key)
            if state[key] == nil then error(key .. ' is not a valid TweenInfo member', 2) end
            return state[key]
        end
        mt.__newindex = function() error('TweenInfo is read only', 2) end
        mt.__metatable = 'locked'
        return info
    end

    local function bounceOut(x)
        local n, d = 7.5625, 2.75
        if x < 1/d then return n*x*x end
        if x < 2/d then x -= 1.5/d; return n*x*x + 0.75 end
        if x < 2.5/d then x -= 2.25/d; return n*x*x + 0.9375 end
        x -= 2.625/d; return n*x*x + 0.984375
    end
    local function easeIn(x, style)
        local name = style.Name
        if name == 'Linear' then return x end
        if name == 'Quad' then return x*x end
        if name == 'Cubic' then return x*x*x end
        if name == 'Quart' then return x^4 end
        if name == 'Quint' then return x^5 end
        if name == 'Sine' then return 1-math.cos(x*math.pi/2) end
        if name == 'Exponential' then return x == 0 and 0 or 2^(10*x-10) end
        if name == 'Circular' then return 1-math.sqrt(math.max(0,1-x*x)) end
        if name == 'Back' then return 2.70158*x*x*x-1.70158*x*x end
        if name == 'Bounce' then return 1-bounceOut(1-x) end
        if name == 'Elastic' then
            if x == 0 or x == 1 then return x end
            return -(2^(10*x-10))*math.sin((x*10-10.75)*(2*math.pi/3))
        end
        error('unsupported easing style: ' .. tostring(name), 2)
    end
    local function getValue(alpha, style, direction)
        assert(finite(alpha), 'alpha must be a finite number')
        assert(enumOf(style, Enum.EasingStyle) and enumOf(direction, Enum.EasingDirection), 'invalid easing enums')
        alpha = math.clamp(alpha, 0, 1)
        if direction == Enum.EasingDirection.In then return easeIn(alpha, style) end
        if direction == Enum.EasingDirection.Out then return 1-easeIn(1-alpha, style) end
        if alpha < 0.5 then return easeIn(alpha*2, style)/2 end
        return 1-easeIn((1-alpha)*2, style)/2
    end
    local function smoothDamp(current, target, velocity, smoothTime, maxSpeed, dt)
        local kind = api.typeof(current)
        assert((kind == 'number' or kind == 'Vector2' or kind == 'Vector3')
            and api.typeof(target) == kind and api.typeof(velocity) == kind, 'unsupported or mismatched SmoothDamp values')
        assert(finite(smoothTime) and smoothTime >= 0, 'smoothTime must be a finite nonnegative number')
        if maxSpeed == nil then maxSpeed = math.huge end
        if dt == nil then dt = 1/30 end
        assert(type(maxSpeed) == 'number' and maxSpeed == maxSpeed and maxSpeed >= 0, 'invalid maxSpeed')
        assert(finite(dt) and dt >= 0, 'dt must be a finite nonnegative number')
        smoothTime = math.max(0.0001, smoothTime)
        local omega = 2 / smoothTime
        local x = omega * dt
        local decay = 1 / (1 + x + 0.48*x*x + 0.235*x*x*x)
        local change = current - target
        local maxChange = maxSpeed * smoothTime
        if kind == 'number' then
            change = math.clamp(change, -maxChange, maxChange)
        else
            local magnitude = change.Magnitude
            if magnitude > maxChange then change = change * (maxChange / magnitude) end
        end
        local adjustedTarget = current - change
        local temp = (velocity + change * omega) * dt
        local nextVelocity = (velocity - temp * omega) * decay
        local result = adjustedTarget + (change + temp) * decay
        local originalDifference, overshoot = target - current, result - target
        local projection = kind == 'number' and originalDifference * overshoot or originalDifference:Dot(overshoot)
        if projection > 0 then
            result = target
            nextVelocity = kind == 'number' and 0 or velocity * 0
        end
        return result, nextVelocity
    end
    local validTypes = {number=true, Vector2=true, Vector3=true, Color3=true, CFrame=true, UDim=true, UDim2=true}
    local function interpolate(a, b, alpha, kind)
        if kind == 'number' then return a + (b-a)*alpha end
        if kind == 'UDim' then
            return deps.roblox.UDim.new(a.Scale + (b.Scale-a.Scale)*alpha,
                a.Offset + (b.Offset-a.Offset)*alpha)
        end
        return a:Lerp(b, alpha)
    end
    local function create(instance, info, goals)
        assert(api.objects[instance] and infos[info] and type(goals) == 'table', 'invalid TweenService:Create arguments')
        local targets = {}
        for key, target in pairs(goals) do
            assert(type(key) == 'string', 'tween property name must be a string')
            assert(api.canTween(instance, key), 'property cannot be tweened: ' .. key)
            local current = instance[key]
            local kind = api.typeof(current)
            assert(validTypes[kind] and api.typeof(target) == kind, 'unsupported or mismatched tween property: ' .. key)
            targets[key] = {goal=target, kind=kind}
        end
        local obj = api.make('Tween')
        api.properties[obj].PlaybackState = playback.Begin
        api.properties[obj].TweenInfo = info
        api.properties[obj].Instance = instance
        states[obj] = {instance=instance, info=infos[info], targets=targets, generation=0,
            elapsed=0, cycle=0, reverse=false, stage='delay', owners=false}
        return obj
    end
    local function setState(obj, value)
        if api.properties[obj].PlaybackState == value then return end
        api.properties[obj].PlaybackState = value
        api.fireProperty(obj, 'PlaybackState')
    end
    local function release(obj, state)
        local owners = active[state.instance]
        if owners then
            for name in pairs(state.targets) do if owners[name] == obj then owners[name] = nil end end
        end
        state.owners = false
    end
    local function stopWorker(state)
        local thread = state.thread
        state.thread = nil
        if thread and coroutine.status(thread) == 'suspended' then api.task.cancel(thread) end
    end
    local function finish(obj, state, result)
        state.generation += 1
        stopWorker(state)
        release(obj, state)
        setState(obj, result)
        api.fireCompleted(obj, result)
    end
    local function cancel(obj)
        local state = assert(states[obj], 'invalid tween')
        local current = api.properties[obj].PlaybackState
        if current == playback.Playing or current == playback.Delayed or current == playback.Paused then
            finish(obj, state, playback.Cancelled)
        end
    end
    local function pause(obj)
        local state = assert(states[obj], 'invalid tween')
        local current = api.properties[obj].PlaybackState
        if current == playback.Playing or current == playback.Delayed then
            state.generation += 1
            stopWorker(state)
            setState(obj, playback.Paused)
        end
    end
    local function play(obj)
        local state = assert(states[obj], 'invalid tween')
        local current = api.properties[obj].PlaybackState
        if current == playback.Playing or current == playback.Delayed then return end
        local restarting = current ~= playback.Paused
        if restarting then
            state.elapsed, state.cycle, state.reverse, state.stage = 0, 0, false, 'delay'
            for name, target in pairs(state.targets) do
                local start = state.instance[name]
                assert(api.typeof(start) == target.kind, 'tween property changed type: ' .. name)
                target.start = start
            end
        end
        local owners = active[state.instance]
        if not owners then owners = {}; active[state.instance] = owners end
        local conflicts = {}
        for name in pairs(state.targets) do if owners[name] and owners[name] ~= obj then conflicts[owners[name]] = true end end
        for other in pairs(conflicts) do cancel(other) end
        for name in pairs(state.targets) do owners[name] = obj end
        state.owners = true
        state.generation += 1
        local generation = state.generation
        local info = state.info
        setState(obj, state.stage == 'delay' and info.DelayTime > 0 and playback.Delayed or playback.Playing)
        local worker = api.task.spawn(function()
            while state.generation == generation do
                local duration = state.stage == 'delay' and info.DelayTime or info.Time
                if state.stage == 'delay' and duration == 0 then
                    state.stage, state.elapsed = 'forward', 0
                    setState(obj, playback.Playing)
                elseif state.stage == 'delay' then
                    local before = api.clock()
                    api.task.wait(math.min(1/30, duration - state.elapsed))
                    if state.generation ~= generation then return end
                    state.elapsed += api.clock() - before
                    if state.elapsed >= duration then
                        state.stage, state.elapsed = 'forward', 0
                        setState(obj, playback.Playing)
                    end
                else
                    local alpha = duration == 0 and 1 or math.min(state.elapsed / duration, 1)
                    local eased = getValue(alpha, info.EasingStyle, info.EasingDirection)
                    if state.reverse then eased = 1-eased end
                    for name, target in pairs(state.targets) do
                        state.instance[name] = interpolate(target.start, target.goal, eased, target.kind)
                    end
                    if alpha >= 1 then
                        if info.Reverses and not state.reverse then
                            state.reverse, state.elapsed = true, 0
                        elseif info.RepeatCount < 0 or state.cycle < info.RepeatCount then
                            state.cycle += 1
                            state.reverse, state.elapsed, state.stage = false, 0, 'delay'
                            if info.DelayTime > 0 then setState(obj, playback.Delayed) end
                            -- Even a zero-length infinite tween must yield to
                            -- the bounded scheduler rather than spin forever.
                            if info.Time == 0 and info.DelayTime == 0 then
                                api.task.wait()
                                if state.generation ~= generation then return end
                            end
                        else
                            finish(obj, state, playback.Completed)
                            return
                        end
                    else
                        local before = api.clock()
                        api.task.wait(math.min(1/30, duration - state.elapsed))
                        if state.generation ~= generation then return end
                        state.elapsed += api.clock() - before
                    end
                end
            end
        end)
        if state.generation == generation and coroutine.status(worker) ~= 'dead' then
            state.thread = worker
        end
    end
    return {TweenInfo={new=newInfo}, create=create, play=play, pause=pause, cancel=cancel,
        getValue=getValue, smoothDamp=smoothDamp, onDestroy=function(obj) if states[obj] then cancel(obj) end end}
end

return Tween
