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
pip install -r requirements.txt          # discord.py + lupa
# Install Lune 0.11.1 for your architecture from https://github.com/lune-org/lune/releases
# Put the executable at .lune/bin/lune, or set LUNE_BIN to its absolute path.
scripts/build_luau.sh                    # builds the Luau tools, including luau-compile
cp .env.example .env                     # then edit it
python run.py
```

### Runtime requirements

The active logger requires Lune 0.11.1, built for the host CPU. Lune is looked
up at `.lune/bin/lune` or via the absolute `LUNE_BIN` path. `luau-compile` is
optional: the bot uses it to double-check its comment-cleaned output and skips
that check when it is absent. The compiler is found in `.luau-local/`,
`LUAU_BIN` or `PATH`; `scripts/build_luau.sh` builds it, and
`scripts/fetch_luau.sh` supports x86-64. Binaries are not committed.

Execution spawns the logger directly with a reduced environment, hard CPU,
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

Two final-link failures are Termux quirks, not Lune bugs, and the script
handles both before the long compile:

- `undefined symbol: __clear_cache` — rustc links with `-nodefaultlibs` and
  never adds compiler-rt, so the Luau JIT's cache-flush call is unresolved.
  The archive ships in the `libcompiler-rt` package, which `clang` does not
  depend on; the script installs it and routes the link through a `cc`
  wrapper that appends the archive (shadowed via `PATH` only, so cargo's
  fingerprints stay valid and a retry relinks instead of recompiling).
- `undefined symbol: std::__ndk1::__hash_memory` — the Luau C++ references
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
wall-clock timeout and the 20 MB protocol limit instead; `RLIMIT_NPROC` is
redundant there because each app uid already sees only its own processes.
On every other Linux host all four limits apply as before.

If the bot on your phone still prints a message telling you to set
`CATLOG_ALLOW_UNISOLATED=1` or complaining about namespaces, your checkout
predates the current architecture: the shell runner with `unshare`/chroot is
gone, the engine is spawned directly from Python with the limits above, and
nothing requires namespaces anymore. `git pull` and restart.

### Troubleshooting ARM64 / UserLAnd

On ARM64, `/lib64` may be absent; the runtime does not require it. CatLog
startup probes the actual engine with a fixed benign script, so a broken
loader or a wrong-architecture binary is caught at boot, not mid-command.
To diagnose manually:

```bash
printf 'print("hola")\n' > /tmp/catlog-smoke.lua
python3 catlog/deob.py /tmp/catlog-smoke.lua -o /tmp/catlog-smoke-out.lua --timeout 20
```

A successful result is a trace file and `run status: finished`. Failed runs
report a fixed diagnostic instead of exposing paths or script errors to
Discord.

**Runtime model.** The bot spawns the Lune logger directly from Python (no
shell in the command line, so input can never become shell code) with a
reduced environment, the job's private working directory, hard resource
limits (address space, CPU, process count, file size) and a wall-clock
timeout. The environment logger mocks the Roblox API and exposes no host
filesystem or network API to the script. On a host with unprivileged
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

## Lune environment logger

The CLI and the bot both use [`lune_envlogger/`](lune_envlogger/README.md), a
partial mock of Roblox. It reports observed behavior, not original source.
It captures `loadstring` arguments as raw bytes when `--recover` or `--chunks`
is used; it does not recover general strings, untaken paths, or original source.
`--studio`, `--http`, `--input-text`, `--executor`, `--cfg`, `--keep-harness`,
`--allow-external`, and a separate `--budget` are unsupported and rejected
rather than silently ignored. Script HTTP requests are not fetched by the mock;
this is separate from the bot's guarded fetching of a user-provided link.
See the compatibility matrix for limits and known behavioral differences.

## How it works

| piece | what it does |
|---|---|
| `lune_envlogger/` | Lune runtime, partial Roblox mock and observed-operation recorder |
| `catlog/lune_engine.py` | spawns the bounded Lune logger with resource limits and converts its protocol to a trace |
| `catlog/traceout.py` | formats the trace |
| `catlog/redact.py` | comment cleaning and compile checking for bot output |
| `bot/` | Discord front end using the same CatLog CLI |

## Security boundaries

| attack | defence |
|---|---|
| script reads `../../bot/main.py` / `.env` | the mock exposes no host filesystem API; the runtime runs in a separate restricted filesystem (not a security guarantee) |
| script calls `io.popen` / `os.execute` | that library is not present; the call is recorded as text and nothing runs |
| script reads `DISCORD_TOKEN` | the token is removed from the child process environment before it starts |
| hostile attachment filename (`; rm -rf ~`) | argv is a **list**, the file is written to a temp dir with a fixed name, and no shell is involved |
| traceback leaks paths | users only ever see fixed sentences; tracebacks go to the log |
| source disclosure | there is no `eval/exec/sh/cat/ls/env/debug/source` command, by design |
| zip traversal (`../../etc/passwd`) | refused and reported, never used as a path |
| zip bomb | capped per member and in total, refused rather than decompressed |
| output pollution | comments are stripped with a lexer; compile checking is attempted when available, but failures can result in the original trace being sent |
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
says so instead of pretending otherwise.

## Obfuscated samples

All samples use the same Lune logger. Some cannot execute or yield useful traces;
see `lune_envlogger/CORPUS.md` for measured results. No original source recovery
is implied.

## Project links

* Support: https://discord.gg/2aDSEyhcq
* Engine notes: `docs/ENGINE.md`
