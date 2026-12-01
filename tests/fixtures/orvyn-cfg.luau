
local cases = 0
for fid, run_structured in pairs(structured) do
    for seed = 1, 30 do
        local function harness(run)
            local trace, count, state = {}, 0, seed * 7919 + fid
            local function visit(pc)
                count += 1
                if count > 400 then error("trace limit", 0) end
                trace[count] = pc
            end
            local function branch(pc)
                state = (state * 48271 + pc * 17) % 2147483647
                return state % 2 == 1
            end
            pcall(run, visit, branch)
            return table.concat(trace, ",")
        end
        local expected = harness(function(visit, branch)
            local pc = 1
            while pc do
                visit(pc)
                local edge = graphs[fid][pc]
                if type(edge) == "table" then
                    pc = if branch(pc) then edge[1] else edge[2]
                else
                    pc = edge
                end
            end
        end)
        local actual = harness(run_structured)
        assert(expected == actual, "CFG mismatch in function " .. fid .. " seed " .. seed)
        cases += 1
    end
end
print("CFG traces matched: " .. cases)
