local steps = 0
task.spawn(function()
    steps += 1
    local elapsed = task.wait(0.1)
    assert(type(elapsed) == "number" and elapsed >= 0)
    steps += 1
end)
assert(steps == 1, "spawn should yield at task.wait")
local elapsed = task.wait(0.2)
assert(type(elapsed) == "number" and elapsed >= 0)
assert(steps == 2, "scheduled task should resume")
print("task wait semantics passed")
