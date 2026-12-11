local function lp_dbg(msg)
    local on = false
    pcall(function() on = getgenv().LUAPROTECT_DEBUG == true end)
    if not on then return end
    local line = "[luaprotect-debug] " .. msg
    print(line)
    pcall(function() if appendfile then appendfile("luaprotect-debug.txt", line .. "\n") end end)
end

local function lp_get(url)
    local err
    for i = 1, 3 do
        local t0 = os.clock()
        local ok, res = pcall(game.HttpGet, game, url)
        local good = ok and type(res) == "string" and res ~= ""
        local ex = "unknown"
        pcall(function() ex = tostring(identifyexecutor and identifyexecutor() or "unknown") end)
        lp_dbg(string.format("try %d/3 %s %.0fms %s (%s)", i, url, (os.clock() - t0) * 1000, good and (#res .. " bytes") or ("FAILED: " .. tostring(ok and "empty reply" or res)), ex))
        if good then return res end
        err = ok and "empty reply" or res
        if i < 3 then task.wait(0.4 * i) end
    end
    error("[BRNL] Could not reach the server (" .. tostring(err) .. "). Execute again.", 0)
end

local function lp_run(url)
    return loadstring(lp_get(url))()
end

local PlaceId = tostring(game.PlaceId)
local GameId = tostring(game.GameId)

local scripts = {
    {
        name = "BRNL - 99 Nights in the Forest",
        url = "https://cdn.luaprotect.dev/u/8926cb/YSp0n08dJMC-6Qm1",
        placeIds = { ["79546208627805"] = true },
        universeIds = { ["7326934954"] = true }
    },
    {
        name = "BRNL - Bear Alpha",
        url = "https://cdn.luaprotect.dev/u/8926cb/vhVHRRM8YZStofvn",
        placeIds = { ["3203685552"] = true },
        universeIds = { ["1157126388"] = true }
    }
}

-- An exact Place ID must win over a Universe match. Places of one experience
-- (a game and its Trading Plaza, say) share a GameId, so a single combined
-- check ran whichever script came first in the list instead of the one that
-- lists the place the player is actually in.
for _, s in ipairs(scripts) do
    if s.placeIds[PlaceId] then
        return lp_run(s.url)
    end
end

-- No place matched: fall back to the Universe. placeIds[GameId] covers locks
-- saved as a Universe ID, which resolve to no place of their own.
for _, s in ipairs(scripts) do
    if GameId ~= "0" and (s.universeIds[GameId] or s.placeIds[GameId]) then
        return lp_run(s.url)
    end
end
warn("[BRNL] This game is not supported.")
