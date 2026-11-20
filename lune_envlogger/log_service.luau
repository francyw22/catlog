--!nocheck
-- Bounded in-memory output history. No Studio output window or host logs are
-- accessed. Timestamps use the mock scheduler's virtual clock, not wall time.
local LogService = {}
function LogService.new(api)
    local history = {}
    local kinds = api.enum and api.enum.MessageType
    local function kind(name) return kinds and kinds[name] or name end
    local function append(message, messageType, context)
        local record = {message=message, messageType=messageType, timestamp=api.clock()}
        if context then record.context = table.clone(context) end
        if #history == 512 then table.remove(history, 1) end
        table.insert(history, record)
        api.onMessage(message, messageType)
    end
    local function render(message, context)
        if not context then return message end
        return (string.gsub(message, '{([%w_]+)}', function(key)
            local value = context[key]
            if value == nil then return '{' .. key .. '}' end
            return tostring(value)
        end))
    end
    local function structured(level, message, context)
        assert(type(message) == 'string' and (context == nil or type(context) == 'table'), 'invalid log message or context')
        local rendered = render(message, context)
        append(rendered, level, context)
        if level == kind('MessageError') then
            local errorObject = {message=rendered, template=message, context=context and table.clone(context), stack=''}
            setmetatable(errorObject, {__tostring=function(self) return self.message end})
            error(errorObject, 0)
        end
    end
    local function ordinary(name, ...)
        local values, parts = table.pack(...), {}
        for i = 1, values.n do parts[i] = tostring(values[i]) end
        append(table.concat(parts, '\t'), kind(name == 'warn' and 'MessageWarning' or 'MessageOutput'))
    end
    local function snapshot()
        local result = {}
        for i, record in ipairs(history) do
            result[i] = table.clone(record)
            if record.context then result[i].context = table.clone(record.context) end
        end
        return result
    end
    return {kind=kind, ordinary=ordinary, structured=structured, snapshot=snapshot,
        clear=function() table.clear(history) end}
end
return LogService
