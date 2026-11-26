# Security first

**Run untrusted scripts only through the Python bot/router in this hardened
version**, on Linux with Landlock ABI 2+ and libseccomp2. Direct commands such
as `lune run main.luau ...` bypass the worker sandbox and must not be used on
untrusted scripts. See [SECURITY-HARDENING.md](SECURITY-HARDENING.md) for
requirements, network restrictions, disabled features and incident response.
No sandbox guarantees the absence of vulnerabilities. Prometheus is disabled;
Windows/Android without these Linux isolation primitives fail closed. URL fetch
is limited by default to HTTPS/443 and an exact list of trusted hosts.

# Linux support

The source-only security archive does not include native binaries. Install a trusted Linux Lune runtime or use the Docker build. Lute is not required by the hardened worker.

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

If a trusted local Lune binary is supplied, make it executable and set `LUNE_BIN` if needed:

```bash
chmod +x lune
```

Set the Discord settings in `.env`. Do not reuse an exposed token.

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

The Dockerfile installs Lune, Python dependencies and libseccomp, uses a
non-root user, and copies an explicit file allowlist. Compose supplies a
read-only root filesystem, resource limits, dropped capabilities and tmpfs.
The host must allow the Landlock syscalls; otherwise script execution is
refused. The container has not been validated on every host configuration.
Start it with:

```bash
docker compose up --build -d
```

Keep `.env` private because it contains the Discord token and channel configuration.

## Portability details

The hardened worker requires Linux with Landlock and seccomp. Windows and
Android without those features fail closed; the historical phone instructions
above describe earlier, less-isolated versions and are not sufficient for
running untrusted scripts securely.

The native runtime files were obtained from the official releases of [Lune](https://github.com/lune-org/lune/releases/tag/v0.8.9) and [Lute](https://github.com/luau-lang/lute/releases/tag/v1.0.0).

## Optional Stellar results upload

Set `CATMIO_STELLAR_POST=1` in the bot's environment or `.env` to enable
publishing when a traced script calls `request`/`syn.request` with **POST** to
`https://trystellar.wtf/api/submit`. The offline job queues a bounded body;
the trusted parent broker posts it to the fixed endpoint, with DNS validation
and no redirects. The feature is off by default. Only
turn it on for scripts/results you consent to publish: the third-party service
may expose them publicly, including a paste on another domain.

The script's request is queued and the POST runs **after its main coroutine
finishes**, because CatLog's virtual scheduler cannot safely wait for Lune's
network future inline. Consequently the immediate `request` return has
`Success=false`, `StatusCode=0`, and `StatusMessage="Stellar upload queued"`;
the script itself does not receive the eventual response. On successful HTTP
response containing a valid `https://trystellar.wtf/results/...` URL, CatLog
adds a labelled `print` with that real URL to the generated output. If the
upload fails, no URL is claimed. A script error (such as the UNC's own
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
