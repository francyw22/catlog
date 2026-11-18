# CatLog

CatLog runs an obfuscated Roblox script **once** inside a fake Roblox/executor
and writes back everything the script actually did, as readable Luau. It ships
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

`.l` also works as a **reply** to a message that carries the file, so you do not
have to upload it twice.

Every delivered file carries **exactly one comment**, and it is this one:

```lua
-- Logged with Catmio | https://discord.gg/2aDSEyhcq
```

## Install

```bash
pip install -r requirements.txt          # discord.py + lupa
scripts/build_luau.sh                    # builds luau + luau-compile for THIS CPU
cp .env.example .env                     # then edit it
python run.py
```

### The Luau binaries are not in this repo, on purpose

They are compiled C++ for one CPU. A binary built on x86-64 is useless on
aarch64 (a Raspberry Pi, an ARM VPS, a Graviton instance) and dies with
`Exec format error` — or, worse, `FileNotFoundError` from somewhere deep in
`subprocess`. The official Luau release only ships **x86-64** (ubuntu, windows)
and a universal macOS build, so on ARM there is nothing to download.

| your machine | do this |
|---|---|
| x86-64 Linux | `scripts/fetch_luau.sh` (downloads the release, ~6 MB) |
| aarch64 / arm64 / armv7 | `scripts/build_luau.sh` (git + cmake + C++ compiler, ~3 min) |
| anywhere, no network rules | `scripts/build_luau.sh` always works if the toolchain is there |

Both install into `.luau-local/` (gitignored). `LUAU_BIN=/some/dir` overrides
the lookup. The bot checks **architecture**, not just presence: if `luau` was
built for another CPU it says so in one sentence, and `.l` refuses with
"CatLog cannot run right now: luau is built for x86_64, this machine is
aarch64", instead of leaking a traceback to the user.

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
| `catlog/catlog.luau` | the runtime: fake Roblox + executor inside a real Luau VM, records every call, property write, remote and error |
| `catlog/harness.py` | builds the harness, runs it, collects the trace |
| `catlog/engine.py` | turns the trace into readable Luau and keeps the recovered payloads |
| `catlog/redact.py` | strips every comment, keeps the banner, and refuses to deliver code that no longer compiles |
| `bot/archive.py` | reads a `.zip` in memory (no extraction to disk) and hands its files back |
| `bot/chunker.py` | splits an oversized result at a point that cannot be inside a string |
| `bot/` | Discord front end: prefix commands only, no slash commands, no voice |

## Security (tested, not promised)

`tests/test_security.py` — 15 checks, all passing:

| attack | defence |
|---|---|
| script reads `../../bot/main.py` / `.env` | the executor's filesystem is an **in-memory table**; there are no disk calls to abuse |
| script calls `io.popen` / `os.execute` | that library is not present; the call is recorded as text and nothing runs |
| script reads `DISCORD_TOKEN` | the token is removed from the child process environment before it starts |
| hostile attachment filename (`; rm -rf ~`) | argv is a **list**, the file is written to a temp dir with a fixed name, and no shell is involved |
| traceback leaks paths | users only ever see fixed sentences; tracebacks go to the log |
| source disclosure | there is no `eval/exec/sh/cat/ls/env/debug/source` command, by design |
| zip traversal (`../../etc/passwd`) | refused and reported, never used as a path |
| zip bomb | capped per member and in total, refused rather than decompressed |
| output pollution | comments stripped by a real lexer (strings and long brackets respected), result must still compile |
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

`.l` and `.get` (and `.detect`) accept a URL in the message. Because the bot is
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

Upload a `.zip` and you get back the CatLog result **plus** the other scripts
inside it, as ordinary attachments. Nothing is extracted on the host, no
temporary file is created, and you get the files in one message instead of
running `unzip` yourself.

* the entry point is `init.lua` / `main.lua` / `index.lua`, else the biggest script;
* only `.lua`, `.luau`, `.txt` are read — a `.png` or a `.md` is listed as skipped, not guessed at;
* members that point outside the archive (`../../etc/passwd`, `/etc/passwd`, `C:/…`) are refused and reported;
* a member over 2 MB, an archive over 6 MB, or more than 40 files: refused by reading the header, never decompressed;
* Discord allows 10 files per message, so the result plus the first 9 files go out; the rest are named in the embed.

## Tests

```bash
scripts/run_tests.sh
```

| suite | what it proves |
|---|---|
| `tests/test_bot.py` — 30 checks | zips (entry point, traversal, bombs, corrupt archives), splitting, hostile filenames, reply-to-attachment, startup (intents, silence of the voice warning, missing binaries), deployment sanity |
| `tests/test_flow.py` — 5 checks | `.l` and `.detect` run end to end with a fake context; the uploaded bytes are read back from the file object, which is how the closed-file bug was caught |
| `tests/test_security.py` — 15 checks | the attack table below |

## What the output is

The result is what the script did during one run, written back as Luau. Not
every obfuscator can be followed to the end; when CatLog cannot finish, the file
says so instead of pretending otherwise.

## Prometheus preset envlog fixtures

CatLog runs generated Prometheus samples through its normal instrumented Luau
runtime; it does not dispatch these inputs to a source deobfuscator. The
fixture corpus records `print("ENVLOG_OK", 42, "Prometheus preset sample")`
for all six presets in the upstream preset table: Minify, Weak, Cff, Vmify,
Medium and Strong. Cff and Vmify are upstream test/custom-pipeline presets;
Minify, Weak, Medium and Strong are the advertised presets. The inputs, output
hashes and pinned upstream revision are documented in
`tests/fixtures/prometheus_presets/`.

Prometheus is not vendored into CatLog; only generated test fixtures are kept.
Based on Prometheus by Elias Oelschner, https://github.com/prometheus-lua/Prometheus

## Project links

* Support: https://discord.gg/2aDSEyhcq
* Engine notes: `docs/ENGINE.md`
