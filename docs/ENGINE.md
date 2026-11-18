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
The output is the script's code and nothing else. The environment's own
diagnostics (`environment gaps`, `non-standard globals touched`, the API model
size) are **not** in the file: they go to the run log as `[env] …` lines, where
`catlog/deob.py` prints them. A line about the mock sitting next to the script's
code reads like the script does something it does not, and it should never be
mistaken for the script's behaviour.

Two things that used to leak into the output and no longer do:

* the ~150 assignments the harness made while preparing `_G` / `shared` /
  `getgenv()` (`snapshotGenvKeys` filled the tables but not the mirror the diff
  uses, so the first statement the script ran reported every global as new);
* the runtime's own scheduler threads (`task.spawn(function() end)`, the
  watchdog) and the legacy globals it installs.

What the script does write stays: `getgenv().x = …`, `_G.y = …` and
`shared.z = …` are traced exactly as before, once each.

## What the trace cannot see, and what it does about it

Three things a trace cannot observe, and how the output stays honest anyway:

* **`break`.** Nothing is called when a loop body leaves by `break`, so the
  block stayed open and everything recorded afterwards read as if it had run
  inside that loop. `4k dtc` (4096 checks, two `for ... in ipairs(...)` with a
  `break` each) came out 1250 levels deep, and that alone made the file
  uncompilable. Now the script's own source is scanned once for the line each
  `for` ends on, and a statement coming from past that line closes the block.
  A statement from another call frame closes it too. Past 40 levels the tree
  stops nesting (live loops are also capped at 4 open at a time).
* **Indentation of a body inside a body.** A function token expands to its
  recorded body; that body can hold tokens again. Past 12 nested expansions the
  body is written as `function(...) --[[ ... ]] end` instead of repeating a tree
  the trace cannot vouch for.
* **Time inside pure script code.** The runtime proves it is alive with a
  heartbeat (`\0HB`); the harness reads silence longer than `CATLOG_STALL`
  (default 20 s) as a hang. Nothing here needs it any more: the folding pass
  used to be quadratic (`4k dtc`: 85 s); it now re-renders each statement once
  and the same dump takes **under 4 s**, so the whole run fits in the timeout
  the bot gives it.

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
| Prometheus / WeAreDevs | bundled MIT static backend; sample fixture reconstructs and compiles; output is not byte-for-byte original source |
| 77fuscator, SynapseXen | not solved yet |

11 of 12 families run with **zero** environment gaps.

## Anti-tamper corpus

`tests/fixtures/dtc/corpus.py` holds twelve anti-tamper detectors taken from
scripts in the wild. They are not ours and they are not edited: each one calls
Roblox APIs and decides from what comes back. The engine has to answer
correctly, so the mock is built to be *real*, not to be quiet.

    python3 tests/fixtures/dtc/matrix.py            # all of them
    python3 tests/fixtures/dtc/matrix.py raycast    # one, by substring

Exit code is 1 unless **every** detector prints its own "clean" word. A run
that dies, prints nothing, or prints something unrecognised counts as a
failure — "no verdict" is never rounded up to a pass.

One trap worth knowing: `ud` means *undetected* in most of these, but the
IkControl detector inverts its condition and prints `ud` when it found a
problem. So the word each detector considers clean is recorded per detector in
`CLEAN`, and the scorer never guesses from the spelling. `tests/test_antitamper.py`
pins both the score and that rule.

What each detector forced (none of it is a special case for the detector; the
APIs behave this way for any script):

| detector | what the mock had to get right |
|---|---|
| `lighting_identity` | `Lighting.Technology` is `Enum.LightingTechnology.Legacy`; a property whose read is RobloxSecurity-only raises at identity 0, with `RobloxScriptSecurity` in the message, and stops raising at identity 8 |
| `debugid_string` | `Instance:GetDebugId()` is a stable hex string |
| `coregui_debugid` | same, over CoreGui children |
| `memstorage_collection` | `MemStorageService` pages round-trip, CollectionService tags survive |
| `terrain_voxels` | `Terrain:FillBlock` then `GetCell` returns `SmoothPlastic`/1 |
| `faces_handles` | `Faces.new(Top, Bottom)`, a rejected write to it, `TweenInfo`, `Enum.LeftRight.Center.Value == 1` |
| `stylerule_property` | `StyleRule:GetProperty("TextColor3")` returns the value set |
| `raycast_filter` | `RaycastParams.FilterType = Include`, and `Raycast` honours it |
| `path2d_worldmodel` | `WorldModel` inherits the raycast/bounds methods from `WorldRoot` |
| `datatypes_math` | `Vector3` arithmetic, `Magnitude`, `Unit`, `Dot`, `Cross` in the VM itself |
| `ikcontrol_constraints` | ten numeric/textual fields on `IKControl`, read back verbatim |
| `luraph_executor_probe` | `getgenv().wait ~= task.wait`, fresh closures from `Enum.FromName`, two indexings of one signal compare equal but are not `rawequal` |

## Building Luau

Run `scripts/build_luau.sh`; it clones Luau, applies the one patch described in
the script, builds, and installs into `.luau-local/`. The patch is not
cosmetic: stock Luau raises `attempt to index vector with 'Magnitude'`, so an
anti-tamper check that reads `v.Magnitude` correctly concludes the host is
fake. Releases from upstream are x86-64 only, which is the other reason to
build: on ARM there is nothing to download.

## Luau core and optional Lune oracle

CatLog keeps the target execution and instrumentation in **Luau**: the engine
needs its fake executor environment, mutable `getfenv`/`loadstring` behavior,
proxy hooks, and statement logger. Lune is not a drop-in replacement for that
runtime. A local compatibility check with Lune 0.11.1 found that the generated
CatLog harness exceeds Lune's 200-local register limit; Lune also does not
install Roblox datatype globals in a plain script by default.

Instead, Lune is used where its strengths are real and independently testable:
its `@lune/roblox` module supplies Roblox datatype implementations, so an
optional differential test runs one stable datatype fixture both through
CatLog's instrumented Luau model and through those reference implementations.
It does not execute user scripts as a substitute for CatLog, nor is a Lune run
counted as a recovered source dump.

```sh
LUAU_BIN=.luau-local LUNE_BIN=/path/to/lune \
  python3 -m pytest -q tests/test_lune_parity.py
```

The Lune check skips when `LUNE_BIN` is unset and `lune` is not on `PATH`.
The `AnsweredSmitty.lua` regression fixture also records an important failure
mode: its VM finishes without any observed statements or recovered source.
CatLog now returns no dump in that case; successful termination alone is not a
PASS and an environment banner is never uploaded as script code.

## Prometheus / WeAreDevs

`catlog/backends/prometheus_leakd` vendors LeakD's MIT-licensed static
analyzer, pinned to upstream commit `c07ee55e8c7a5c3b2498ff6ead6e8d85c40b6ff4`.
A strong Prometheus fingerprint selects it automatically; no `--allow-external`
flag is needed because this is bundled code, not an arbitrary system tool.
Node.js 18+ is required. The engine accepts the result only when it is
non-empty and parses as Luau. The deobfuscator normalizes formatting and local
names, so the result is a source reconstruction, not byte-for-byte original
source.

`tests/fixtures/prometheus_wearedevs_1_0_0.lua` is the stable v1.0.0 sample.
It reconstructs code that probes executor `listfiles` and `readfile` for
`/bot.py` and `/app/bot.py`. Neither the protected sample nor its output is
executed by CatLog or its regression test; treat the recovered code as
untrusted and do not run it on a machine containing sensitive files.
