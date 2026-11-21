--!nocheck
-- A bounded, deterministic approximation of Roblox's task scheduling.
-- This is not an OS sandbox or a frame-accurate Roblox scheduler.
local Scheduler = {}

function Scheduler.new(config)
    local now, sequence, steps = 0, 0, 0
    local queue, cancelled = {}, {}
    local root, rootError, rootFailed, limitReached = nil, nil, false, false
    local callbackErrors, scheduledCallbacks = 0, 0
    local WAIT, SIGNAL = {}, {}
    local maxSteps = config.maxSteps or 20000
    local resumeThread

    local function getThread(fn)
        if type(fn) == 'thread' then return fn end
        assert(type(fn) == 'function', 'task expects a function or thread')
        return coroutine.create(fn)
    end
    local function schedule(thread, due, arguments)
        sequence += 1
        if #queue >= maxSteps then
            limitReached = true
            return
        end
        table.insert(queue, {thread=thread, due=due, order=sequence, arguments=arguments})
    end
    local function popNext(before)
        local chosen
        for i, item in ipairs(queue) do
            if not before or item.due <= before then
                if not chosen or item.due < queue[chosen].due or
                    (item.due == queue[chosen].due and item.order < queue[chosen].order) then
                    chosen = i
                end
            end
        end
        if not chosen then return nil end
        return table.remove(queue, chosen)
    end
    resumeThread = function(thread, arguments)
        if limitReached or cancelled[thread] or coroutine.status(thread) ~= 'suspended' then return end
        steps += 1
        if steps > maxSteps then limitReached = true; return end
        local result = table.pack(coroutine.resume(thread, table.unpack(arguments, 1, arguments.n)))
        if not result[1] then
            if thread == root then rootError = result[2]; rootFailed = true else callbackErrors += 1 end
        elseif coroutine.status(thread) == 'suspended' and result[2] == WAIT then
            local elapsed = result[3]
            schedule(thread, now + elapsed, table.pack(elapsed))
        end
        -- SIGNAL or an ordinary coroutine.yield stays suspended until an
        -- explicit signal/resume; it is not silently treated as completion.
    end
    local task = {}
    function task.wait(duration)
        if duration ~= nil and type(duration) ~= 'number' then error('task.wait expects a number', 2) end
        local value = duration or 0
        if value ~= value or value == math.huge or value == -math.huge then error('invalid wait duration', 2) end
        local elapsed = math.max(1 / 30, value)
        config.onWait(duration)
        return coroutine.yield(WAIT, elapsed)
    end
    function task.spawn(fn, ...)
        local thread = getThread(fn)
        scheduledCallbacks += 1
        resumeThread(thread, table.pack(...))
        return thread
    end
    function task.defer(fn, ...)
        local thread = getThread(fn)
        scheduledCallbacks += 1
        schedule(thread, now, table.pack(...))
        return thread
    end
    function task.delay(duration, fn, ...)
        if type(duration) ~= 'number' or duration ~= duration or duration == math.huge or duration == -math.huge then
            error('task.delay expects a finite number', 2)
        end
        local thread = getThread(fn)
        scheduledCallbacks += 1
        schedule(thread, now + math.max(0, duration), table.pack(...))
        return thread
    end
    function task.cancel(thread)
        assert(type(thread) == 'thread', 'task.cancel expects a thread')
        cancelled[thread] = true
        for i = #queue, 1, -1 do
            if queue[i].thread == thread then table.remove(queue, i) end
        end
        if coroutine.status(thread) == 'suspended' then coroutine.close(thread) end
    end
    local scheduler = {task=task}
    function scheduler.clock() return now end
    function scheduler.exhaust() limitReached = true end
    function scheduler.limited() return limitReached end
    function scheduler.waitSignal() return coroutine.yield(SIGNAL) end
    function scheduler.resumeWaiter(thread, ...) resumeThread(thread, table.pack(...)) end
    function scheduler.resumeManual(thread, ...)
        steps += 1
        if steps > maxSteps then limitReached = true; return false, 'scheduler limit reached' end
        local result = table.pack(coroutine.resume(thread, ...))
        if result[1] and coroutine.status(thread) == 'suspended' and result[2] == WAIT then
            local elapsed = result[3]
            schedule(thread, now + elapsed, table.pack(elapsed))
            return true
        elseif result[1] and coroutine.status(thread) == 'suspended' and result[2] == SIGNAL then
            return true
        end
        return table.unpack(result, 1, result.n)
    end
    function scheduler.invoke(fn, ...)
        -- Model each listener in its own coroutine: a yielding listener should
        -- not block the caller or prevent other listeners from running.
        local thread = coroutine.create(fn)
        resumeThread(thread, table.pack(...))
    end
    function scheduler.run(fn)
        root = coroutine.create(fn)
        resumeThread(root, table.pack())
        -- A fully synchronous script finishes inside that first resume and
        -- never enters the loop below; flush its events here too.
        if config.onStep then config.onStep() end
        while not limitReached do
            local done = coroutine.status(root) == 'dead'
            local job = popNext(done and now or nil)
            if not job then break end
            local target = math.max(now, job.due)
            local boundary = config.nextBoundary and config.nextBoundary()
            local split = boundary and boundary > now and boundary < target
            if split then
                -- Preserve the original job's ordering while callbacks at this
                -- fixed-step boundary may schedule earlier work.
                table.insert(queue, job)
                target = boundary
            end
            local delta = target - now
            now = target
            if delta > 0 and config.onAdvance then config.onAdvance(delta) end
            if not split then resumeThread(job.thread, job.arguments) end
            -- Between steps the host may mirror the trace so far to disk;
            -- this is the only yield-safe point (never inside a script
            -- coroutine, whose suspension state the loop just consumed).
            if config.onStep then config.onStep() end
        end
        local state = limitReached and 'scheduler_limit' or
            (coroutine.status(root) ~= 'dead' and 'suspended' or (rootFailed and 'script_error' or 'finished'))
        return state, rootError, callbackErrors, scheduledCallbacks, #queue
    end
    return scheduler
end

return Scheduler
