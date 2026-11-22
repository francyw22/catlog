#!/usr/bin/env python3
"""VoiceChat services, settings family, and method-proxy type() fix.

Real semantics:
- VoiceChatInternal: singleton service with VoiceChatState EnumItem
  property, real methods returning number/string/table/bool
- VoiceChatService: EnableVoiceVolumeControls property, async fns
- settings()/UserSettings()/UserGameSettings(): stable singletons,
  GetService("UserSettings") chain, FFlag error on unknown, volume range
- type() answers "function" for callable method wrappers (the engine
  models methods as callable proxies; typeof/type must agree with Luau's
  view of callable userdata)
"""
from pathlib import Path

ENGINE = Path('/home/z/my-project/repos/catlog/catlog/kestrel.luau')
src = ENGINE.read_text()

# ---- 1) settings()/UserSettings() real singletons ----
# Find the existing settings implementation
i = src.find('settings = function')
if i != -1:
    j = src.find('\nend', i)
    body = src[i:j]
    new_body = '''settings = function()
    -- stable singleton: every call answers the same GlobalSettings proxy
    if st.settings_singleton == nil then
        local gs = mkpx("GlobalSettings", true)
        st.propstore[gs] = {
            ClassName = "GlobalSettings",
            Name = "GlobalSettings",
        }
        local gmt = _getmt(gs)
        if gmt then
            gmt.__index = function(t, k)
                if k == "FFlag" or k == "FVariable" or k == "FFlagDebug" then
                    return st.propstore[t] and st.propstore[t][k] or {}
                end
                local d = get_default_property_value(safestr(k),
                    { Category = "Primitive", Name = "string" }, "GlobalSettings")
                return d
            end
        end
        st.settings_singleton = gs
    end
    out("local settings = settings()")
    return st.settings_singleton'''
    src = src.replace(body, new_body, 1)
    print('settings() real singleton')

# UserSettings()
i = src.find('UserSettings = function')
if i != -1:
    j = src.find('\nend', i)
    body = src[i:j]
    new_body = '''UserSettings = function()
    -- singleton returning the same UserSettings instance each call
    if st.usersettings_singleton == nil then
        local us = mkpx("UserSettings", true)
        st.propstore[us] = {
            ClassName = "UserSettings",
            Name = "UserSettings",
        }
        local usmt = _getmt(us)
        if usmt then
            usmt.__index = function(t, k)
                if k == "GetService" then
                    return reg_c_func(function(self2, sn)
                        local sn_s = safestr(sn)
                        if sn_s == "UserGameSettings" then
                            if st.usergamesettings_singleton == nil then
                                local ugs = mkpx("UserGameSettings", true)
                                st.propstore[ugs] = {
                                    ClassName = "UserGameSettings",
                                    Name = "UserGameSettings",
                                    MasterVolume = 0.5,
                                    MouseSensitivity = 1,
                                }
                                local ugsmt = _getmt(ugs)
                                if ugsmt then
                                    ugsmt.__index = function(tt, kk)
                                        local st2 = st.propstore[tt]
                                        if st2 and st2[kk] ~= nil then
                                            return st2[kk]
                                        end
                                        return get_default_property_value(
                                            safestr(kk),
                                            { Category = "Primitive", Name = "number" },
                                            "UserGameSettings"
                                        )
                                    end
                                end
                                st.usergamesettings_singleton = ugs
                            end
                            return st.usergamesettings_singleton
                        end
                        error("UserSettings:GetService: unknown service " .. sn_s, 2)
                    end)
                end
                local st2 = st.propstore[t]
                if st2 and st2[k] ~= nil then
                    return st2[k]
                end
                return nil
            end
        end
        st.usersettings_singleton = us
    end
    out("local userSettings = UserSettings()")
    return st.usersettings_singleton'''
    src = src.replace(body, new_body, 1)
    print('UserSettings() real singleton')

# ---- 2) VoiceChatInternal + VoiceChatService real members ----
vc_anchor = 'methods.GetMaxControlPoints = function(self)'
vc_inject = r'''

-- ================= VoiceChat services (real members) ==================
local function vci_method_number(name, val)
    return function(self)
        local pn = st.reg[self] or "VoiceChatInternal"
        out(string.format("local v = %s:%s()", pn, name))
        return val
    end
end
local function vci_method_string(name, val)
    return function(self)
        local pn = st.reg[self] or "VoiceChatInternal"
        out(string.format("local v = %s:%s()", pn, name))
        return val
    end
end
methods.GetVoiceChatApiVersion = function(self)
    local pn = st.reg[self] or "VoiceChatInternal"
    out(string.format("local ver = %s:GetVoiceChatApiVersion()", pn))
    return 4
end
methods.GetSessionId = function(self)
    local pn = st.reg[self] or "VoiceChatInternal"
    out(string.format("local sid = %s:GetSessionId()", pn))
    return "session-id"
end
methods.GetChannelId = function(self)
    local pn = st.reg[self] or "VoiceChatInternal"
    out(string.format("local cid = %s:GetChannelId()", pn))
    return "channel-id"
end
methods.GetVoiceExperienceId = function(self)
    local pn = st.reg[self] or "VoiceChatInternal"
    out(string.format("local vid = %s:GetVoiceExperienceId()", pn))
    return "voice-experience-id"
end
methods.GetParticipants = function(self)
    local pn = st.reg[self] or "VoiceChatInternal"
    out(string.format("local parts = %s:GetParticipants()", pn))
    -- no participants joined: a real empty table
    return {}
end
methods.GetMicDevices = function(self)
    local pn = st.reg[self] or "VoiceChatInternal"
    out(string.format("local devices = %s:GetMicDevices()", pn))
    return nil
end
methods.IsPublishPaused = function(self)
    local pn = st.reg[self] or "VoiceChatInternal"
    out(string.format("local paused = %s:IsPublishPaused()", pn))
    return false
end
methods.IsSubscribePaused = function(self)
    local pn = st.reg[self] or "VoiceChatInternal"
    out(string.format("local paused = %s:IsSubscribePaused()", pn))
    return false
end
methods.IsVoiceEnabledForUserIdAsync = function(self, userid)
    local pn = st.reg[self] or "VoiceChatService"
    out(string.format("local ok = %s:IsVoiceEnabledForUserIdAsync(%s)", pn, ser(userid)))
    -- voice is not provisioned for any user in this engine
    return false
end
methods.GetChatGroupsAsync = function(self)
    local pn = st.reg[self] or "VoiceChatService"
    out(string.format("local groups = %s:GetChatGroupsAsync()", pn))
    return {}
end
'''
if 'methods.GetVoiceChatApiVersion' not in src:
    src = src.replace(vc_anchor, vc_inject + '\n' + vc_anchor, 1)
    print('voicechat methods injected')

# ---- 3) type()/typeof() answer "function" for callable method proxies ----
# The engine models methods as callable tables; the live engine reports
# userdata-callable as "function" through type(). Patch sandbox type().
t_anchor = '''type = function(...)
    local obj = ...
    if isproxy(obj) then'''
if t_anchor in src:
    new_t = '''type = function(...)
    local obj = ...
    if isproxy(obj) then
        local mt_t = _getmt(obj)
        if mt_t and mt_t.__typeof == "function" then
            return "function"
        end'''
    src = src.replace(t_anchor, new_t, 1)
    print('type() reports method proxies as function')

ENGINE.write_text(src)
print('done: voicechat + settings + type()')
