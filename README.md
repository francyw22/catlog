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

The active logger requires Lune 0.11.1 and `luau-compile`, both built for the
host CPU. Lune is looked up at `.lune/bin/lune` or via the absolute `LUNE_BIN`
path. The Luau compiler is found in `.luau-local/`, `LUAU_BIN` or `PATH`;
`scripts/build_luau.sh` builds it, and `scripts/fetch_luau.sh` supports x86-64.
Binaries are not committed.

Execution requires Linux user, mount, network and PID namespaces, mount,
`prlimit`, `timeout` and `/usr/sbin/chroot`. The deployment must allow
unprivileged namespaces and mounts. The runner uses an isolated temporary
filesystem, no network, limited CPU, memory and output, and does not inherit
host environment variables. If isolation is unavailable it fails closed; it
never runs the sample directly or falls back to the old logger. These measures
are defense in depth, **not a validated security sandbox**. Run a publicly
accessible bot only in an additional disposable, locked-down container or VM
with no host credentials, sensitive mounts or network access for jobs.

### Troubleshooting ARM64 / UserLAnd

On ARM64, `/lib64` may be absent; the isolated runner does not require it.
`unshare ... /bin/true` returning zero does not prove that mounts, chroot, the
runtime loader, or even genuinely new namespaces work. CatLog startup probes
the actual isolated runner with a fixed benign script. To diagnose manually:

```bash
printf 'print("hola")\n' > /tmp/catlog-smoke.lua
tools/run_lune_isolated.sh /tmp/catlog-smoke.lua
```

A successful result is JSON with status `finished`. If setup fails, the fixed
diagnostic identifies isolation setup instead of exposing paths or script errors
to Discord. Restricted environments (UserLAnd/PRoot, some containers) may refuse
to mount a new procfs instance even when user namespaces and bind mounts work.
There the runner falls back to a synthetic proc filesystem: Lune only reads
`/proc/self/exe` to locate its own binary, so the chroot gets exactly that
symlink and nothing else — no host PIDs and no host proc files.

**Isolation policy: always the most protective mode this kernel allows.** The
runner tries full isolation first (namespaces, tmpfs chroot, read-only binds,
rlimits, hard timeout). If the kernel itself refuses the namespaces or mounts —
common under UserLAnd/PRoot on Android — it automatically retries once with the
reduced-safety mode: resource limits (`prlimit`), a hard timeout, a clean
environment and a private work directory, but **no namespaces, chroot or private
filesystem**. No configuration is needed; on a host with real namespaces nothing
changes. The fallback only triggers when the kernel refused the setup itself,
never after the sample already started running: the setup writes a marker
outside the chroot that the sample cannot reach, and the parent only retries
when that marker is absent. Every fallback run prints
`CATLOG_UNISOLATED_FALLBACK` to the log, and startup prints a warning when the
host can only offer the reduced mode.

To refuse the reduced-safety mode instead — for a multi-user host where a
fail-closed bot is better than a less isolated one — set:

```dotenv
CATLOG_STRICT_ISOLATION=1
```

Then `.l` fails closed when the kernel does not provide real namespaces.
`CATLOG_FORCE_UNISOLATED=1` does the opposite: it skips the isolated attempt
entirely (useful when the failed attempt is slow). The environment logger still
mocks the Roblox API and exposes no host filesystem API to the script, but the
reduced mode is one accident away from the host: prefer a real Linux VM or
ARM64 host with namespaces for anything exposed to strangers. The namespace
checks and chroot are defense in depth, not a validated sandbox.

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
| `tools/run_lune_isolated.sh` | Linux namespace/chroot runner and resource limits |
| `catlog/lune_engine.py` | converts the bounded driver protocol to a trace and captures loadstring chunks |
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
