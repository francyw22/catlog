# Catlog engine

`engine/` is the environment logger behind `.l`. It runs first on every script,
whatever obfuscated it; the static unpackers only answer when it recovers
nothing. The old tracer in the top-level `main.luau` is no longer run by anything.

    lune run engine/main.luau input.lua output.lua   # needs core/io/apidump.json in the cwd

| file | job |
| --- | --- |
| `rewrite.luau` | Luau parser; puts hooks around comparisons, conditions and loops, keeping line numbers |
| `world.luau` | sandboxed Roblox and executor environment built on symbolic values |
| `explore.luau` | replays the script with each decision reversed, merges the runs into `if`/`else`, renders code |
| `simulate.luau` | living behaviour of objects the script made: events, tweens, joints, rays, curves, clamps |
| `api.luau` | Roblox reflection data |
| `main.luau` | command line, HTTP broker client, dump layout |

## How it works

1. The script, and every `loadstring` stage it unpacks, is rewritten so that
   `a == b`, `if x`, `not x` and similar reach the engine.
2. Roblox objects are symbols that remember the expression that made them.
   Using one writes code; branching on one records a decision.
3. For each decision the script (or callback) runs again with the opposite
   answer. The two traces are compared to recover both sides of the `if`.
4. Every function handed to an event, a UI library, `task.*`, a hook or a
   global is run the same way with symbolic arguments.
5. Repeated events are folded into loops.

A lookup such as `games[game.PlaceId]` or `commands[message]` asks one question
per key, so every game and command in the table is dumped. A table whose values
are all the same (`{ [id] = true }`) is shown whole in a single condition.

## Environment checks

HoneyLUA and Orvyn mix the results of real Roblox behaviour into their
decryption key, so a wrong answer yields garbage instead of an error.
`world.luau` therefore gives exact results for objects the script created
itself (clones, attributes, tags, `Resize`, bounding boxes, locked parents,
read-only properties, defaults), for `CFrame`, `TweenService:GetValue`,
`DateTime`, `Font`, `Content`, `SharedTable`, translators and curve keys, and
hides its own frames from `debug.info`. `Vector3` acts as a native vector:
equal values are the same table key.

The Eunc v5 benchmark scores 1074 of 1076 with strict values, which is what VM or
minified code gets. The two misses: `GetPlayers` stays symbolic on purpose so
player loops are still dumped, and one enum differs in the API dump.

Checks learned from real samples: `islclosure("name")` raises like an executor
does (MoonSec); in packed code `RunService` signals tick during a wait,
`workspace.DistributedGameTime` advances, `getfenv(9999)` is an invalid level and
`FindService` returns nil for a service nobody created yet (Oxyfuscator).

When a new protector exits silently, look for the check it failed and make that
behaviour exact; do not special-case the protector.

## What a dump contains

Code first, then functions that are defined but never called, readable stages
in full, and decrypted strings that did not appear in the code. The header
lists urls, missing globals and how many paths were left unexplored.

## Tested protectors

HoneyLUA, Orvyn, Ink, euzo, MoonSec V3, Oxyfuscator 0.9, Firefly (Lua VirtualBox),
POTATOHOOK, Prometheus (all presets, old and current), every Hercules module, Lua 5.1 bytecode VMs (FiOne, the IronBrew model) and the
usual loaders: xor, base64, hex, buffers, byte tables, `setfenv`, coroutines.

- Empty endless loops, used to freeze a tampered script, are skipped.
- Stages written with Lua 5.3 bitwise operators are translated to `bit32`.

## Reaching code that hides

- **Shared state.** A Heartbeat loop that waits for a button to set a flag is
  called again after every other callback has run (`exploreStates`).
- **Failure paths.** `pcall`/`xpcall` around a remote, download, file or
  `require` can fail, so the code for that case is explored too.
- **Own closures.** When a script hooks or inspects its own functions it is
  rewritten in `deep` mode, which knows the upvalues of every function.
- **VM callbacks.** `function(...)` gets several named arguments; the unused
  ones are folded back into `...`.

## Speed

- In packed code a comparison used as a condition is one hook call, and an
  `if op == n .. elseif` chain tests `op` for being a symbol once, then runs natively.
- Loop turns are counted in place; the engine is called every 512th.
- Rendering must stay linear in the length of a statement: packed scripts hold
  40 KB string literals. Do not run patterns such as `[^\n]*x` over event text.
- Traced threads catch their own errors. Letting the host describe a coroutine
  that died from a stack overflow takes seconds.

## Limits

- Code inside a custom VM that nothing ever calls cannot be shown as code; its
  strings still appear in the string list.
- Local names, comments and formatting do not survive obfuscation.
- A stage kept on a server needs `CATLOG_HTTP=on` and a server that still
  returns it. The engine does not get past key checks done on a server.
- `CATMIO_ENGINE_TIMEOUT` bounds exploration. A heavy VM that is too slow is
  rerun with its opcode dispatch left native.
- Luraph is not supported: its VM uses up the time budget before reaching the script.
