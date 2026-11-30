# Linux support

This project now includes native Linux x86_64 builds of **Lune** and **Lute** instead of the original Windows `.exe` files.

## Requirements

For a local Linux run, install Python 3.10 or newer, Node.js 20 or newer, and the Python dependencies:

```bash
python3 -m venv .venv
. .venv/bin/activate
python -m pip install -r requirements.txt
cd v1sexy
npm install --omit=dev
cd ..
```

The Prometheus obfuscator menu also uses the `lua` command, so install Lua 5.1 if that menu option is needed. The bundled `lune` and `lute` files are already executable; if permissions were lost during copying, run:

```bash
chmod +x lune lute
```

Set the Discord settings in `.env`. On Linux, `HOOKOP_BIN` should be `lute`, not `lute.exe`.

For `python3 bot.py bot`, keep your existing `CHANNEL_ID` and add more channels
as a comma-separated list in `CHANNEL_IDS`, for example:

```dotenv
CHANNEL_ID=YOUR_EXISTING_CHANNEL_ID
CHANNEL_IDS=1570100656994521150,ANOTHER_CHANNEL_ID
```

Replace the placeholders with numeric Discord channel IDs, with no quotes or
brackets, and omit extra placeholders if not needed. The bot listens to the
union of `CHANNEL_ID` and `CHANNEL_IDS`; restart it after editing `.env`.
Do not put your actual `.env` or token in Git or chat. The alternate bot reads
these settings from its process environment; when neither variable is set,
that entrypoint retains its previous behavior of accepting any channel.

## Run

Use the interactive menu with:

```bash
python3 bot.py
```

To start the Discord bot directly:

```bash
python3 bot.py bot
```

To run the command-line router directly:

```bash
python3 router.py input.lua output.lua
```

## Daily job limit

The Discord owner `209741563213905920` can use `.daylimit on` and
`.daylimit off` in a channel where the bot listens. Only that ID can change
it. It is **off by default**. When on, every user (including the owner and
`BOT_NO_RATELIMIT` users) may start three jobs in any rolling 24-hour
period. Each job frees one slot exactly 24 hours after it was accepted; there
is no fixed midnight reset or local timezone requirement. Existing cooldowns
and other limits still apply. The server clock must be set correctly.

A job is one script queued for processing (`.l`, `.prom`, or `.d` in the
main bot; `.l` or `.detect` in the alternate bot) or one `.get` download in
the alternate bot. Each accepted attempt counts even if the download or
processing subsequently fails. Help, support, settings, invalid commands and
requests with no source do not count. In the main bot a message with multiple
scripts costs one job per script; it is accepted only if all fit in the
remaining quota. A `.d` menu consumes quota when the engine is selected, not
when the menu opens. Jobs while the limit is off do not count; switching off
and back on does not erase usage still within its 24-hour window.

The setting and counts persist across restarts in `bot_tmp/daylimit.sqlite3`.
Docker Compose already mounts `bot_tmp` to the host; if running a container
without Compose, mount `/app/bot_tmp` as a persistent volume. Optionally set
`CATLOG_DAYLIMIT_DB` in the **process environment** to use another SQLite
path and persist its directory instead. All bot processes sharing the limit
must point to the same local database on a filesystem that supports SQLite
locking. If storage is unavailable, jobs are refused rather than bypassing
the limit. The database contains Discord user IDs and job timestamps; it is not
checked into Git. Removing it resets the setting and all counts.

When upgrading from the old Madrid-calendar limit, stop all old bot processes
before starting the new version. The enabled setting is preserved. Old data
only records dates, not job times, so recent old counts are conservatively
carried over for 24 hours starting with the first job request after upgrade.
This may temporarily block users longer than necessary, but avoids giving extra
jobs during migration. Older counts remain in the database for compatibility.

## Discord code blocks and execution traces

Send `.l` followed by a Discord code block, or reply with `.l` to a message
containing one. For example:

````text
.l ```lua
print("hello")
```
````

The resulting file records operations observed while executing in CatLog's
mock environment. It is not necessarily the original source, a complete
execution, or the behavior of real Roblox; untaken branches are not recovered.
The tracer omits the synthetic `assert(true, "env")` guard after it succeeds; the
original assertion still executes, and static source is never filtered.
Protected calls still run during tracing, but CatLog no longer adds synthetic
`pcall`/`xpcall` wrappers to the output. Some `do ... end` scopes are inserted
to keep large traces within Luau's local-variable limit. Without the original
error handling a trace may compile but fail or behave differently when replayed.

## Phone (Android / Termux)

For an **experimental native Termux option without Debian**, see [TERMUX-NATIVO.md](TERMUX-NATIVO.md). It requires a separately published third-party Lune build, explicit consent and Android ARM64 9+. The older Debian/proot setup remains available below.


The bundled `lune`/`lute` binaries are x86_64; on a phone the installer downloads the official aarch64 builds of the same versions and runs them in a Debian container (Termux is Bionic and cannot run glibc binaries natively). After running the Debian installer, one command does a dump from anywhere (the old `crock` alias remains for compatibility):

```bash
catmio script.lua out.lua
```

See [MOBILE.md](MOBILE.md) for the full guide — install, daily use, lute on the phone, the bot on the phone, updates and uninstall.

## Docker

The Dockerfile installs the Linux Lune runtime, copies the native `lute` binary, installs the Python and Node dependencies, and starts the bot with:

```bash
docker compose up --build -d
```

Keep `.env` private because it contains the Discord token and channel configuration.

## Portability details

The Python launcher retains its Windows fallback logic, but Linux selects the extensionless `lune` and `lute` binaries. Process-tree termination uses `taskkill` on Windows and process groups on Linux. The bot also imports `asyncio` explicitly so its queue can be initialized correctly on a clean Linux installation.

The native runtime files were obtained from the official releases of [Lune](https://github.com/lune-org/lune/releases/tag/v0.8.9) and [Lute](https://github.com/luau-lang/lute/releases/tag/v1.0.0).

## Optional Stellar results upload

Set `CATMIO_STELLAR_POST=1` in the bot's environment or `.env` to enable
publishing when a traced script calls `request`/`syn.request` with **POST** to
`https://trystellar.wtf/api/submit`. Direct runs use, for example,
`CATMIO_STELLAR_POST=1 ./lune run main.luau input.lua output.lua`. The bot
passes this one flag to its job process. The feature is off by default. Only
turn it on for scripts/results you consent to publish: the third-party service
may expose them publicly, including a paste on another domain.

The script's request is queued and the POST runs **after its main coroutine
finishes**, because CatLog's virtual scheduler cannot safely wait for Lune's
network future inline. Consequently the immediate `request` return has
`Success=false`, `StatusCode=0`, and `StatusMessage="Stellar upload queued"`;
the script itself does not receive the eventual response. On successful HTTP
response containing a valid HTTPS `url`, CatLog adds a labelled `print` with
that real URL to the generated output. If the upload fails, or returns no URL,
the output reports the failure instead. A script error (such as the UNC's own
`assert(stellar, final_link)`) is still reported; a result link does not make
an incomplete trace successful. A nonterminating script is not uploaded.

This is intentionally not unrestricted HTTP for executor scripts. Stellar
requests must use the exact URL above, `POST`, a JSON body with a string
`content` field, and be at most 4 MiB. Script-supplied headers are discarded.
The common UNC footer repeats its failed checks; only those repeated footer
lines are removed before publishing so Stellar does not count them twice.
Other HTTP mock paths retain their previous behavior. Existing `game:HttpGet`
and other parts of the engine are not a complete network or security sandbox.
The service controls link availability and its own handling of submitted data.

### File names and security limitation

The Discord bot does not send the specifically named files `.env` and
`.main.luau`. Its virtual executor filesystem also rejects these names.
Other code is not redacted by keyword. This is not system isolation: renamed,
encoded, or indirectly accessed files are not protected, and a script with
network access can transmit data directly. Never use untrusted scripts on a
host containing secrets. Executor `request`, `syn.request`, `http.request`, `game:HttpGet` and
`game:HttpPost` use real HTTP. Set `CATLOG_HTTP=off` to disable these script
requests. Stellar's special submission remains explicitly opt-in. A script can
send data to external services and reach local addresses; keep secrets off the
host and only run scripts you trust.

## Repeated traces and formatting

The env logger records observed behaviour; it does not recover the original
source automatically and its Roblox/executor environment remains simulated.
Contiguous writes of the same integer buffer type are batched into equivalent
byte strings. Short or noncontiguous writes remain separate. The replayed bytes
and order are preserved, but observers that hook each individual buffer write
will see different calls. Repeated simple `task.wait` and `debug.setupvalue`
statements may be represented as a **bounded** loop with the observed count;
no repetitions are silently removed. Other statements remain unchanged.

To stop some spinning traces, selected identical calls (including interleaved
`print`, `warn`, console printing, `task.wait`, and `debug.setupvalue`) are
capped at 1,024 occurrences by default. This heuristic may stop a legitimate
finite program and does not catch every loop. Set `CATMIO_REPEAT_LIMIT` to an
integer from 128 to 1,000,000 to adjust it. A hit is reported as an incomplete
trace, never a successful bypass. Non-yielding loops still need the process
wall-clock timeout. Dynamically loaded Lua is no longer rewritten to skip loops.

Long non-binary trace lines up to 512 KiB are formatted automatically on bot
delivery when StyLua is available. `cd v1sexy && npm install --omit=dev`
installs its optional package where supported, or set `CATMIO_STYLUA` to a
compatible StyLua binary. It runs in Luau mode with `--verify` and a four-second
limit; on absence, error, timeout, oversized input or binary data, the original
trace is retained. Static/verbatim source is not reformatted. The engine still
performs basic indentation; no formatter proves the output is a complete source.

Upvalue, constant, prototype, local and stack debug operations now call the
corresponding native runtime primitive if available; otherwise they fail
explicitly and the result is marked incomplete rather than fabricating data or
claiming a mutation succeeded. Lune 0.8.9 does not provide most of these APIs.
Other executor/Roblox compatibility functions are still simulations and have
not all been converted to real executor primitives. Nothing here certifies a
real bypass or equivalence with a Roblox executor.
