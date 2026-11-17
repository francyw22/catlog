# CatLog

CatLog runs an obfuscated Roblox script **once** inside a fake Roblox/executor
and writes back everything the script actually did, as readable Luau. It ships
with a Discord bot that does the same thing from a chat upload.

```
.l          (attach .lua/.luau/.txt/.zip)  →  CatLog runs it, returns the file
            (a .zip comes back as the result + every other file inside it)
.detect     identify the family, nothing is executed
.help       what the bot does (two-page panel)
.info       the engine and its limits
.links      every official link
.support    support link + a private ticket modal
.ticket     open the ticket modal directly
.ping       liveness and queue depth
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
# luau + luau-compile come with the repo, in catlog/bin/
cp .env.example .env                     # then edit it
python run.py
```

The Luau binaries are committed in `catlog/bin/` so a fresh clone runs without a
build step. To refresh them: `scripts/fetch_luau.sh` (official release) or
`scripts/fetch_luau.sh some.zip`. If they live elsewhere, point `LUAU_BIN` at
that directory; a missing binary is reported plainly instead of failing later.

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

## What the output is, honestly

A run trace is **not** the original source. Only the branches that executed
appear, and for many families CatLog cannot see the payload at all (it lives in
an encrypted constant block the VM decodes at run time). When CatLog cannot
finish, the file says so.

## Links

* Support: https://discord.gg/2aDSEyhcq
* Engine notes: `docs/ENGINE.md`

## Tests

```bash
scripts/run_tests.sh
```

The end-to-end suite runs a real obfuscated sample kept in
`tests/fixtures/sample_obfuscated.lua`, so a fresh clone needs nothing outside
this repository.
