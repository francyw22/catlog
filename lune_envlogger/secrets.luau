--!nocheck
-- Portable opaque Secret values. This module does not fetch secrets or send
-- network requests; the caller supplies the value and owns its lifecycle.
-- This is an API model, not a secure vault or a sandbox.
local Secrets = {}
function Secrets.new(mockTypes, maxBytes)
    local values = setmetatable({}, {__mode='k'})
    maxBytes = maxBytes or 8192
    local function construct(value)
        assert(type(value) == 'string' and #value <= maxBytes, 'invalid or oversized secret')
        local secret = newproxy(true)
        values[secret] = value
        mockTypes[secret] = 'Secret'
        local mt = getmetatable(secret)
        mt.__index = function(self, key)
            if key == 'AddPrefix' then return function(obj, prefix)
                assert(values[obj] ~= nil and type(prefix) == 'string', 'AddPrefix requires a Secret and string')
                assert(#prefix + #values[obj] <= maxBytes, 'oversized secret')
                return construct(prefix .. values[obj])
            end end
            if key == 'AddSuffix' then return function(obj, suffix)
                assert(values[obj] ~= nil and type(suffix) == 'string', 'AddSuffix requires a Secret and string')
                assert(#suffix + #values[obj] <= maxBytes, 'oversized secret')
                return construct(values[obj] .. suffix)
            end end
            error(tostring(key) .. ' is not a valid member of Secret', 2)
        end
        mt.__newindex = function() error('Secret is immutable', 2) end
        mt.__tostring = function() return '<Secret>' end
        mt.__metatable = 'locked'
        return secret
    end
    -- unwrap is deliberately kept on the host side, never exposed to scripts.
    local function unwrap(secret)
        assert(values[secret] ~= nil, 'expected a Secret')
        return values[secret]
    end
    return {new=construct, unwrap=unwrap}
end
return Secrets
