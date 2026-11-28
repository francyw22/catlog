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
If the main execution ends in an uncaught error after observed statements,
CatLog records a synthetic terminal `error` containing the message observed by
Lune, so replay does not silently continue past the failure. This is not the
original source call and may not preserve the original error object's type or
stack; the result remains a partial trace, not a completed dump.
If a possible HTTP loader fails before any dynamic code is loaded, a lexical
heuristic instead keeps its original source verbatim and labels it incomplete;
it does not recover or claim to recover the remote payload.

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
