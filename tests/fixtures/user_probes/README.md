# Conversation-supplied Roblox probes

These are durable, executable regression fixtures for the probes pasted on
2026-11-13. They check behavior through CatLog's own harness; they do not patch
or rewrite output verdicts. The debug API anti-tamper check is deliberately
excluded: its Roblox result is DTC, per the user's correction; CatLog does not
try to invert that behavior.

`values_and_members.lua` intentionally asserts Luau's measured
`math.clamp(math.huge, 0, 10) == 10` behavior. The pasted detector treats a
successful clamp as its `ud` branch; CatLog must not alter `math.clamp` to force
its opposite branch. It also verifies that `EnableSLIMAvatars` is a Workspace
property, not a StarterPlayer property.

Run with the normal host-built runtime:

```sh
LUAU_BIN=.luau-local python3 -m pytest tests/test_user_probes.py -q
```
