--!nocheck
-- Optional fixed-rate callbacks driven by the mock's virtual scheduler.
-- This is not Roblox physics, rollback, or synchronized-property enforcement.
local Fixed = {}
function Fixed.new(api)
    local bindings, sequence = {}, 0
    local hz = {Hz60=60, Hz30=30, Hz15=15, Hz10=10, Hz5=5, Hz1=1}
    local function bind(callback, frequency, priority)
        assert(type(callback) == 'function', 'simulation callback must be a function')
        assert(api.typeof(frequency) == 'EnumItem' and frequency.EnumType == api.enum.StepFrequency, 'invalid step frequency')
        assert(type(priority) == 'number' and priority == priority and math.abs(priority) < math.huge and priority % 1 == 0,
            'priority must be a finite integer')
        local rate = hz[frequency.Name]
        assert(rate, 'unsupported step frequency')
        sequence += 1
        local connection = api.connection(callback)
        table.insert(bindings, {callback=callback, connection=connection, period=1/rate,
            nextTime=api.clock() + 1/rate, priority=priority, order=sequence})
        return connection
    end
    local function nextTime()
        local earliest
        for i = #bindings, 1, -1 do
            local binding = bindings[i]
            if not binding.connection.Connected then table.remove(bindings, i)
            elseif not earliest or binding.nextTime < earliest then earliest = binding.nextTime end
        end
        return earliest
    end
    local function advance()
        local now, dispatched = api.clock(), 0
        while true do
            local earliest
            for i = #bindings, 1, -1 do
                local binding = bindings[i]
                if not binding.connection.Connected then table.remove(bindings, i)
                elseif binding.nextTime <= now + 1e-9 and (not earliest or binding.nextTime < earliest) then
                    earliest = binding.nextTime
                end
            end
            if not earliest then break end
            local due = {}
            for _, binding in ipairs(bindings) do
                if binding.connection.Connected and math.abs(binding.nextTime-earliest) < 1e-9 then
                    table.insert(due, binding)
                end
            end
            table.sort(due, function(a, b)
                if a.priority == b.priority then return a.order < b.order end
                return a.priority < b.priority
            end)
            for _, binding in ipairs(due) do
                if binding.connection.Connected then
                    binding.nextTime += binding.period
                    dispatched += 1
                    if dispatched > api.maxSteps then api.exhaust(); return end
                    api.invoke(binding.callback, binding.period)
                    if api.limited() then return end
                end
            end
        end
    end
    return {bind=bind, advance=advance, nextTime=nextTime}
end
return Fixed
