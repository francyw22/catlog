-- Optional Stellar submission transport. Nothing is sent unless enabled by
-- the host. Scripts may submit only to this exact URL, with no custom headers.
local serde = require('@lune/serde')
local stellar = {}
local ENDPOINT = 'https://trystellar.wtf/api/submit'
local MAX_BODY = 4 * 1024 * 1024

local function failure(message, code)
    return {Body = '', StatusCode = code or 0, StatusMessage = message, Headers = {}, Success = false}
end

-- This UNC emits each failure once in the check list and repeats it in a
-- footer. Stellar counts the footer as additional checks; omit ONLY repeated
-- indented failure rows immediately following that known footer heading.
local function normalizePayload(body)
    local ok, payload = pcall(serde.decode, 'json', body)
    if not ok or type(payload) ~= 'table' or type(payload.content) ~= 'string' then
        return nil
    end
    local lines, inFooter = {}, false
    for line in (payload.content .. '\n'):gmatch('(.-)\n') do
        if inFooter and line:match('^%s+%[dtc%] %d%d%d%d ') then
            -- duplicate of the check already present in the results list
        else
            inFooter = line:match('^loser you failed %d+ checks$') ~= nil
            table.insert(lines, line)
        end
    end
    payload.content = table.concat(lines, '\n')
    local encodedOk, encoded = pcall(serde.encode, 'json', payload)
    if not encodedOk or #encoded > MAX_BODY then return nil end
    return encoded
end

function stellar.prepare(opts)
    if type(opts) ~= 'table' or opts.Url ~= ENDPOINT or
        type(opts.Method) ~= 'string' or opts.Method:upper() ~= 'POST' or
        type(opts.Body) ~= 'string' or #opts.Body > MAX_BODY then return nil end
    return normalizePayload(opts.Body)
end

function stellar.submit(opts, enabled, loadNet)
    if type(opts) ~= 'table' or opts.Url ~= ENDPOINT or
        type(opts.Method) ~= 'string' or opts.Method:upper() ~= 'POST' then
        return nil -- other requests retain their existing mock behavior
    end
    if not enabled then return failure('Stellar submission disabled') end
    if type(opts.Body) ~= 'string' or #opts.Body > MAX_BODY then
        return failure('Stellar body invalid or too large')
    end
    local body = normalizePayload(opts.Body)
    if not body then return failure('Stellar body must be valid JSON with content') end
    local ok, resp = pcall(function()
        return loadNet().request({url = ENDPOINT, method = 'POST',
            headers = {['Content-Type'] = 'application/json', ['User-Agent'] = 'Catmio/1'}, body = body})
    end)
    if not ok or resp == nil then return failure('Stellar network request failed') end
    local code = resp.statusCode or 0
    return {Body = resp.body or '', StatusCode = code,
        StatusMessage = resp.statusMessage or '', Headers = resp.headers or {},
        Success = code >= 200 and code < 300}
end

return stellar
