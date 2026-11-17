# The engine

`deob.py <script> -o out.lua [--recover] [--http] [--timeout N]`

Requires `luau` and `luau-compile` built for the host CPU
(`scripts/build_luau.sh`). The engine refuses to start, in one sentence and with
no paths, when they are missing or built for another architecture.

1. **Load** — the script is placed in `catlog.luau`, a fake Roblox + executor
   runtime, and executed in a real Luau VM.
2. **Record** — instances, property writes, method calls, remotes, errors,
   event handlers, and the payload strings the script builds.
3. **Render** — the recorded operations become readable Luau. Unvisited branches
   do not appear; when the script stops early, the reason and the stack are in
   the header. Errors carry the **real** stack (`debug.info` level by level),
   not the handler's own frame.
4. **Recover** — `--recover` writes every payload string the script built to
   `<out>.recovered/`, with an index, even if the run died afterwards.

## Reading a result

| header line | meaning |
|---|---|
| `-- run status: finished` | the script ran to the end |
| `-- run status: script error: …` + frames | it stopped; the frames are the script's own |
| `-- environment gaps: N missing APIs` | the mock lacks N APIs the script asked for — that is our bug, not the script's |
| `-- non-standard globals touched:` | globals the script read that Roblox does not have |

## Known state per obfuscator

Honest, measured with `tests/test_families.py`:

| obfuscator | state |
|---|---|
| Boronide | runs to completion, full GUI trace |
| IronBrew2, Ironbrew1 | runs to completion (trivial samples) |
| Luraph v1 | runs to completion, 17 remote calls recorded |
| Hercules | starts the GUI, stops on a property the mock returns nil |
| PSU | stops on a nil call inside its own code |
| MoonVeil | its VM decodes its bytecode (1 396 reads), then asks for 100 bytes from a 69-byte blob: the sample is truncated |
| MoonSec | its loader fetches a pastebin that now returns 404 |
| Prometheus, 77fuscator, SynapseXen | not solved yet |

11 of 12 families run with **zero** environment gaps.
