# Catlog engine

`engine/` is the environment logger behind `.l`. It replaces the single-path
tracer in `main.luau`, which now only runs when the new engine recovers nothing.

    lune run engine/main.luau input.lua output.lua   # needs core/io/apidump.json in the cwd

| file | job |
| --- | --- |
| `rewrite.luau` | Luau parser; puts hooks around comparisons, conditions and loops, keeping line numbers |
| `world.luau` | sandboxed Roblox and executor environment built on symbolic values |
| `explore.luau` | replays the script with each decision reversed, merges the runs into `if`/`else`, renders code |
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

## What a dump contains

Code first, then functions that are defined but never called, readable stages
in full, and decrypted strings that did not appear in the code. The header
lists urls, missing globals and how many paths were left unexplored.

## Limits

- Code inside a custom VM that nothing ever calls cannot be shown as code; its
  strings still appear in the string list.
- Local names, comments and formatting do not survive obfuscation.
- A stage kept on a server needs `CATLOG_HTTP=on` and a server that still
  returns it. The engine does not get past key checks done on a server.
- `CATMIO_ENGINE_TIMEOUT` bounds exploration. A heavy VM that is too slow is
  rerun with its opcode dispatch left native.
