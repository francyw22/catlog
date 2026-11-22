# CatLog

CatLog runs an obfuscated Roblox script **once** inside a fake Roblox/executor
and writes observed supported operations as readable Luau. It ships
with a Discord bot that does the same thing from a chat upload.

```
.l          dump a script: attach it, paste it in a ``` code block ``` (or
            `inline`), reply `.l` to a message that has one, or paste a link —
            a whole loadstring(game:HttpGet("https://…"))() line works
.get        fetch the script behind a link and send it back untouched
.detect     name the obfuscator, nothing is executed
.help       what the bot does (two-page panel)
.links      every official link
.support    support link + a private ticket modal
.ticket     open the ticket modal directly
```

`.l` also works as a **reply** to a message that carries a file.

Every `.l` result carries **exactly one comment**, and it is this one:

```lua
-- Logged with Catmio | https://discord.gg/2aDSEyhcq
```

## Install

```bash
pip install -r requirements.txt          # discord.py
# Install Lune 0.11.1 for your architecture from https://github.com/lune-org/lune/releases
# Put the executable at .lune/bin/lune, or set LUNE_BIN to its absolute path.
cp .env.example .env                     # then edit it
python run.py
```

### Runtime requirements

The engine is [Aspect](catlog/) (`catlog/4sp3ct.luau`, the environment
logger leaked by @feariosz0 on Discord; this copy is the
`aspect-dumper-full-fixed` build). It needs Lune 0.11.1, built for the host
CPU, looked up at `.lune/bin/lune` or via the absolute `LUNE_BIN` path, and
`catlog/core/io/apidump.json` (the Roblox API dump its mock is built from).
`luau-compile` is optional: the bot uses it to double-check its
comment-cleaned output and skips that check when it is absent. The compiler
is found in `.luau-local/`, `LUAU_BIN` or `PATH`; `scripts/build_luau.sh`
builds it, and `scripts/fetch_luau.sh` supports x86-64. Binaries are not
committed.

Execution spawns the engine directly with a reduced environment, hard CPU,
memory, file-size and process limits, and a wall-clock timeout; it does not
inherit host environment variables beyond `PATH`. These measures are defense
in depth, **not a validated security sandbox**. Run a publicly accessible bot
only in an additional disposable, locked-down container or VM with no host
credentials, sensitive mounts or network access for jobs.

### Install on Termux (Android)

The official Lune release for linux-aarch64 does **not** run on Termux: it is
a glibc binary (`/lib/ld-linux-aarch64.so.1`), and Termux is Bionic. There is
no musl build either. The runtime must be compiled on the phone itself, which
works because Lune's TLS stack is rustls (no OpenSSL):

```bash
pkg install git cmake ninja clang rust python3
sh scripts/install_termux.sh
```

The script builds Lune 0.11.1 with cargo and the Luau tools from source, then
runs the same engine check `run.py` does at startup. Expect a couple of hours
and a few GB of disk on a phone; run it inside `tmux` so a phone call or a
closed terminal does not kill the build. `luau-compile` takes another source
build (`scripts/build_luau.sh`, same toolchain) but is optional for `.l`.

These failures are Termux quirks, not Lune bugs, and the script
handles all of them before the long compile:

- ``crate `std` required to be available in rlib format`` — an interrupted
  `pkg upgrade` desyncs `rustc` from the `rust-std-aarch64-linux-android`
  rlibs, killing every build script seconds in, before any Lune code
  compiles (termux-packages issue #30426). The rlibs live in the
  `rust-std-*` package, **not** in `rust`, so `dpkg -L rust | grep rlib`
  finding nothing is normal — and their filenames carry no version, so
  presence or name checks cannot detect the desync. The script probes
  behavior instead: if rustc cannot compile `fn main() {}` (a build
  script links std exactly the same way), it stops with the fix
  (`pkg upgrade` + reinstall `rust-std-*`) instead of wasting an hour.
- `undefined symbol: __clear_cache` — rustc links with `-nodefaultlibs` and
  never adds compiler-rt, so the cache-flush call is unresolved.
  The archive ships in the `libcompiler-rt` package, which `clang` does not
  depend on; the script installs it and routes the link through a `cc`
  wrapper that appends the archive (shadowed via `PATH` only, so cargo's
  fingerprints stay valid and a retry relinks instead of recompiling).
- `undefined symbol: std::__ndk1::__hash_memory` — the build references
  an internal of a newer libc++ than the installed `libc++_shared.so`
  (Termux ships clang and libc++ independently). The script upgrades
  `libc++` when the installed one lacks the symbol; if it still lacks it,
  run `pkg upgrade`.

A run that dies at the link is not wasted: the script reuses cargo's build
directory from the failed attempt, so the retry relinks in minutes.

### Resource limits on Android

The engine applies its rlimits with one platform difference: on Android
(detected via `/system/bin/sh`) it sets `RLIMIT_CPU` and `RLIMIT_FSIZE` but
**not** `RLIMIT_AS` or `RLIMIT_NPROC`. Bionic's allocator reserves more
address space than glibc, so a 1 GiB address-space cap aborts the Lune
binary during startup — before the first Luau opcode — which looks exactly
like a broken build (the preflight reports the runtime as failed). On
Android the memory budget is carried by the CPU cap, the file-size cap, the
wall-clock timeout and the output size limit instead; `RLIMIT_NPROC` is
redundant there because each app uid already sees only its own processes.
On every other Linux host all four limits apply as before.

### The Luau JIT on aarch64 (SIGTRAP, no stderr)

`lune run` turns Luau's native codegen **on by default** (lune's CLI reads
`LUNE_LUAU_JIT`; anything but `0`, `false` or `off` leaves it on). On some
aarch64 hosts — Termux among them — the generated native code can trap
mid-run with SIGTRAP and no stderr at all: a Rust panic always prints, so a
silent signal death is native code hitting a `brk`, not a script error and
not a broken build (`lune --version` runs fine, and small scripts pass too —
the trap only fires on real workloads). The bot therefore always passes
`LUNE_LUAU_JIT=0` in the engine's environment: static analysis does not
need the codegen, and the interpreter gives the same dump without the
native-code risk. The preflight runs with the same environment, so "engine
ready" is a statement about the real `.l` path.

If a `.l` run still dies by signal after that, `scripts/diagnose_lune.sh`
bisects it in two phases: one tiny probe per lune std library, then the
real engine under the runner's exact environment with the JIT on and off —
the pair of lines names the culprit. Its output is safe to paste anywhere.

### Path jail (the 2026-11 audit)

A pentest of the engine through the real bot runner found one root cause
behind several doors: every file API the traced script can call
(`readfile`, `writefile`-family, `dofile`/`loadfile`, `isfile`, `listfiles`,
`getcustomasset`, ...) forwarded the attacker's path to the real lune `fs`
unchanged. `readfile("/home/you/.env")` returned the bot's Discord token
inside the dump the bot then uploads to Discord; `dofile` executed host
files; `isfile` was an existence oracle for host paths.

The fix is one gate: `jailpath()` in the engine normalizes separators,
resolves `.`/`..` lexically, rejects absolute paths, drive letters, UNC
leads and NUL, and returns a workspace-relative path — every fs-touching
mock passes through it, and refusals are a generic error that never echoes
the path back. The engine's own reads (apidump, output) use engine-chosen
literals. Regression doors are pinned in `tests/test_path_jail.py`
(absolute, `..`, `.env` read, `dofile`/`loadfile` execution, `isfile`
oracle, `getcustomasset` echo, error echo, plus benign round-trips that
must keep working). The attack battery itself lives in
`scripts/pentest_catlog.py`; run it against any future engine change.

### Extended API surface (francyw22/ROBLOX 2016 source)

The engine's API awareness now extends beyond the Roblox ApiDump: the
2016-era C++ source (github.com/francyw22/ROBLOX) is parsed for its
Reflection descriptors — `DescribedCreatable` class declarations,
`BoundProp`/`PropDescriptor` properties, `BoundFuncDesc` /
`BoundYieldFuncDesc` functions, `EventDesc` events and `EnumDesc` pairs —
and merged into `core/io/apidump.json` by `scripts/extend_apisurface.py`
(the engine consumes the dump unchanged). Noise is filtered (C++-internal
verbs, settings pages, `prop_`/`desc_` variables) and 2016 names are
aliased to their modern class names where they differ (`DoubleValue` ->
`NumberValue`, `ModelInstance` -> `Model`, `ChatService` -> `Chat`, ...).

Coverage gained: 14 classes the modern dump lacks (DialogRoot,
DecalTexture, MegaClusterInstance, RenderHooksService, GameBasicSettings
family...), 152 members on existing classes (the `NumberValue`/`IntValue`
`Value`+`Changed` family, HttpService's studio functions...), and twelve
2016-era service names accepted by `game:GetService` (`ChatService`,
`DebrisService`, `StatsService`, `StarterGuiService`, `PersonalServerService`,
...) so scripts of that era trace the way they were written. The service
list also lands in `core/io/repo_services.txt` for future tooling. Pinned
by `tests/test_api_surface.py`. Re-run the extractor against a repo
checkout to refresh; nothing in the engine needs to change.

### Troubleshooting ARM64 / UserLAnd

On ARM64, `/lib64` may be absent; the runtime does not require it. CatLog
startup probes the actual engine with a fixed benign script, so a broken
loader or a wrong-architecture binary is caught at boot, not mid-command.
Failed runs report a fixed diagnostic instead of exposing paths or script
errors to Discord.

**Runtime model.** The bot spawns Lune directly from Python (no
shell in the command line, so input can never become shell code) with a
reduced environment, the job's private working directory, hard resource
limits (address space, CPU, process count, file size) and a wall-clock
timeout. The job directory is throwaway: the engine's `core/io/apidump.json`
reaches it as a read-only symlink and the script never sees the checkout.
The Aspect mock blocks `@lune/*` requires and host modules from the traced
script; its sandboxed `request`/`HttpGet` can reach the network, so the outer
container note above is not optional. On a host with unprivileged
namespaces you can add your own outer sandbox (systemd-nspawn, Docker, a VM)
if you serve strangers; on restricted hosts like UserLAnd/PRoot everything
above works as-is with no configuration. The limits and the mock are defense
in depth, not a validated sandbox: keep the bot on a locked-down host without
credentials you care about.

**Developer Portal → Bot → Privileged Gateway Intents → Message Content Intent: ON.**
A prefix bot cannot see `.l` without it. The bot asks for that intent and nothing
else — no members, no presences, no reactions, no voice. If it is off, Discord
refuses the connection and `run.py` prints exactly that sentence instead of a
traceback.

**No voice.** There is no voice code in this project, so `PyNaCl`/`davey` are not
needed and the "voice will NOT be supported" warning is switched off — it
advertised a feature that was never offered.

```dotenv
DISCORD_TOKEN=...                         # required
SUPPORT_SERVER=https://discord.gg/2aDSEyhcq
WEBSITE=
SOURCE_REPO=
DOCS_URL=
```

## How it works

| piece | what it does |
|---|---|
| `catlog/` | the engine: Aspect's Roblox-environment logger (`4sp3ct.luau`), the API dump its mock is built from, plus the redaction and preflight helpers |
| `bot/runner.py` | spawns the bounded Lune engine with resource limits and classifies its run |
| `catlog/redact.py` | comment cleaning and compile checking for bot output |
| `bot/` | Discord front end |

The trace contains supported operations observed during one execution, not
original source, untaken branches or code that never ran. A script that never
compiled, or one that raised before producing code, is delivered as a failure
with a fixed sentence — never as an empty dump.

## Security boundaries

| attack | defence |
|---|---|
| script reads `../../bot/main.py` / `.env` | the traced script runs inside a throwaway job directory; the checkout reaches it only as a read-only API-dump symlink |
| script calls `io.popen` / `os.execute` | not present; `@lune/*` requires are forbidden and host modules are blocked |
| script reads `DISCORD_TOKEN` | the child environment is rebuilt from scratch (only `PATH`); the token is never handed over |
| hostile attachment filename (`; rm -rf ~`) | argv is a **list**, the file is written to a temp dir with a fixed name, and no shell is involved |
| traceback leaks paths | users only ever see fixed sentences; tracebacks go to the log |
| source disclosure | there is no `eval/exec/sh/cat/ls/env/debug/source` command, by design |
| zip traversal (`../../etc/passwd`) | refused and reported, never used as a path |
| zip bomb | capped per member and in total, refused rather than decompressed |
| output pollution | comments are stripped with a lexer; the engine's own banner never survives into the delivered file |
| hostile zip member | path refused and reported; nothing is ever extracted to disk |
| attachment name as a path | collapsed to `input.<allowed ext>`; the name never reaches the filesystem |

Run the bot as a **non-root user** in a container with no inbound ports and no
other secrets in its environment. Nothing here replaces that.

## Three ways to give it a script

| you send | what happens |
|---|---|
| a `.lua`/`.luau`/`.txt` attachment | dumped |
| ``` ```lua … ``` ``` in the message (or a single `inline` span) | dumped; the command word, the prose around it and the fence are not part of the script |
| a link, or a whole `loadstring(game:HttpGet("…"))()` line | fetched, then dumped (`.get` sends it back untouched instead) |
| `.l` as a **reply** to any of the above | same, without uploading twice |

Precedence when a message has several: attachment, then pasted code, then link —
the link is last because it is the only source that leaves the machine. A URL
*inside* the pasted script is never mistaken for a link.

## Links

`.l`, `.get` and `.detect` accept a URL in the message. Because the bot is
the one making the request, every hop is checked first — a bot that fetches
whatever it is given is a server-side request forgery hole:

| what someone tries | what happens |
|---|---|
| `http://127.0.0.1:8080/admin` | refused: points to a private address |
| `http://169.254.169.254/latest/meta-data/` (cloud credentials) | refused, before any connection |
| `http://[::1]/`, `http://10.x`, `http://192.168.x`, `*.internal`, `*.local` | refused |
| `http://2130706433/`, `http://0x7f000001/`, `http://127.1/` | refused after resolution |
| `http://127.0.0.1.nip.io/` (DNS rebinding) | refused: the resolved address is checked and pinned |
| `file://`, `ftp://`, `data:`, `javascript:` | refused by scheme |
| `http://user:pass@host/x` | refused: credentials in a URL are not fetched |
| redirects | followed by hand, max 3, every hop re-checked |
| a 10 GB response | cut off at the size limit while streaming |
| an image or a video | refused by content type |
| `https://ipinfo.io/json`, `ipify.org`, `ifconfig.me`, `icanhazip.com`, `ip-api.com`, `httpbin.org/ip`, `checkip.amazonaws.com`, `/cdn-cgi/trace` | refused: they exist to report the caller's address |
| `CATLOG_FETCH=off` | no link is fetched at all |
| `CATLOG_FETCH_ALLOW=raw.githubusercontent.com` | only those hosts |
| `CATLOG_FETCH_BLOCK=…` | extra hosts to refuse |

`.get` sends the bytes **exactly** as served — no rewriting, no comments, no
execution. `.l` runs the downloaded script through the engine like any other.

**The address of the machine is still the address of the machine.** A blocklist
cannot cover a service someone sets up themselves, so the only real fix is that
the address is not your home line: run the bot on a VPS, or through WireGuard/Tor.
`docs/SERVER.md` has the three setups and says plainly which part code cannot
solve. Nothing about the caller is written to the log: no hostname, no port, no
IP, no URL.

## A zip, without asking you to unzip it

With `.l`, upload a `.zip` and you get back the CatLog result **plus** the other
scripts inside it, as ordinary attachments. Nothing is extracted on the host; archive contents stay
in memory.

* the entry point is `init.lua` / `main.lua` / `index.lua`, else the biggest script;
* only `.lua`, `.luau`, `.txt` are read — a `.png` or a `.md` is listed as skipped, not guessed at;
* members that point outside the archive (`../../etc/passwd`, `/etc/passwd`, `C:/…`) are refused and reported;
* a member over 2 MB, an archive over 6 MB, or more than 40 files: refused by reading the header, never decompressed;
* Discord allows 10 files per message, so the result plus the first 9 files go out; the rest are named in the embed.

## What the output is

The result is what the script did during one run, written back as Luau. Not
every obfuscator can be followed to the end; when CatLog cannot finish, the file
says so instead of pretending otherwise. The engine's own banner is stripped
and replaced by the single CatLog comment above.

## Project links

* Support: https://discord.gg/2aDSEyhcq
* Engine notes: `docs/ENGINE.md`
