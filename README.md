# CatLog

## Despliegue en X Systems / hosting con comando fijo

Selecciona runtime **Python 3.12 o 3.13**, Linux x86_64/glibc, rama **main** y **Main file: `wispbyte.py`**. Ese archivo instala dependencias en el primer arranque y después inicia el bot, sin cambiar el comando del egg.

Configura el token y canal de forma privada en el host, nunca en este repo. Lee **[HOSTING.md](HOSTING.md)** antes de iniciar: solo entradas de confianza, no es un sandbox. El éxito en X Systems aún requiere validación en su consola.

---

# Linux support

This project now includes native Linux x86_64 builds of **Lune** and **Lute** instead of the original Windows `.exe` files.

## Requirements

For a local Linux run, install Python 3.10 or newer, Node.js 20 or newer, and the Python dependencies:

```bash
python3 -m venv .venv
. .venv/bin/activate
python -m pip install -r requirements.txt
cd v1sexy
npm ci --omit=dev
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
Script HTTP is disabled by default. The mocked runtime is not an OS sandbox.
The service controls link availability and its own handling of submitted data.

### File names and security limitation

The Discord bot does not send the specifically named files `.env` and
`.main.luau`. Its virtual executor filesystem also rejects these names.
Other code is not redacted by keyword. This is not system isolation: renamed,
encoded, or indirectly accessed files are not protected, and a script with
network access can transmit data directly. Never use untrusted scripts on a
host containing secrets. Executor `request`, `syn.request`, `http.request`, `game:HttpGet` and
`game:HttpPost` do not access the network unless the operator explicitly sets
`CATLOG_HTTP=on`. **This opt-in is unrestricted**: it can reach local/private
addresses and external services, and is not covered by the URL fetcher's SSRF
checks. Leave it off for untrusted scripts. Stellar's special submission has
its own independent opt-in. Keep secrets off the execution host.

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


## Local fixes and Orvyn backend

`.ticket` and `.cfg` have been removed (including the dead ticket modal).
`.l` now selects the engine from the input. The legacy `.d` chooser also has
an **orvyn** button. CLI usage:

```bash
python3 router.py input.lua output.lua --orvyn
```

Orvyn selection takes priority even if `envlog` or `prom` was requested: a
recognized Orvyn build is never silently executed by the tracer as a fallback.
Unknown builds receive an explicit unsupported diagnosis, with no source file.

### Scope, not a universal deobfuscator

`catlog/orvyn` is a versioned profile registry plus data decoder, a 73-handler
semantic lifter and a CFG structurer. The installed profile is
`orvyn-arx73-59474`, tested with the supplied fixture: **43 functions, 1700
instructions, entry 37**. It accepts the same executable scaffold after
whitespace/comment/semicolon changes and equivalent string quoting. Only the
16 encrypted page literals are variable; other literals are hash-checked.
Different variable names, seeds, page counts, container layouts or handlers
require a separately audited profile and a real test sample. No other build
has been verified. The fixture is test data: do not run its original entry.

Uploads are tokenized, never evaluated. A trusted installed Lua decoder
receives only matching string values, authenticates/decrypts the container and
decodes instructions without invoking VM handlers or the original entry.
The reconstructed source preserves numbered registers, closures/upvalues,
varargs, calls and control flow, not original author names or comments.
Irreducible/unrecognized CFG regions retain the semantic block lift rather
than inventing structured control flow. Authentication/lifting failure produces
an error, not a claimed recovery. Actual Roblox and downloaded payload behavior
has not been verified.

To add support, audit a new decoder template, add a JSON profile with its exact
token signature and fixed-literal hashes, implement/verify its handler schema,
and add a real fixture, corrupted-input tests and independent semantic/CFG
checks. Do not loosen the matcher merely to accept a new watermark.

### Shared execution policy

Both Discord entrypoints and `router.py` now use `bot.runner`: private job cwd,
environment allowlist, wall/CPU/file/address-space/process limits on supported
Linux hosts, bounded logs/results and process-group termination on timeout or
cancellation. Prometheus runs with explicit Wasm bounds checks to avoid a large
virtual-memory reservation incompatible with RLIMIT_AS. On Android the existing
AS/NPROC exceptions remain. This is defense in depth, **not OS isolation**.
The engine still has the filesystem permissions of its OS account.

Legacy URL jobs now use the validated, DNS-pinned fetcher; the alternate bot
honors MAX_INPUT_BYTES and has a per-user command concurrency guard before
fetching. The legacy queue is bounded to 128 jobs and reuses one worker across
Discord reconnects. Script HTTP defaults to off in the engine and child env.
Docker now uses UID 10001, drops capabilities and sets process/memory/CPU limits.
Before using the bind mount, make `bot_tmp` writable to that UID:

```bash
mkdir -p bot_tmp
sudo chown 10001:10001 bot_tmp
docker compose up --build -d
```

The Discord process needs outbound networking; these settings do **not** provide
a network namespace per job or block host/private routes at the OS level.
For hostile inputs deploy workers in a separate disposable sandbox with no
secrets, read-only code and externally enforced egress restrictions. The Docker
build and a live Discord session were not exercised in this local patch.

### Tests

```bash
python -m pip install -r requirements.txt pytest pytest-subtests
npm ci --omit=dev --prefix v1sexy
python -m pytest -q
```

Optional official Luau compile, 1290 CFG trace comparisons and 20 mocked semantic
checks (neither original nor reconstructed entry is invoked):

```bash
LUAU_COMPILE_BIN=/path/to/luau-compile LUAU_TEST_BIN=/path/to/luau \
  python -m pytest -q tests/test_orvyn_backend.py
```

### Output comments

Delivered Lua source and Orvyn CLI output keep only the Catmio banner. Other Lua comments are removed lexically; comment-looking content inside string literals is preserved as program data. Malformed source is retained rather than rewritten speculatively. Status and verification details remain outside the source file.

## Voltfuscator v8.1: audited exact specimen + partial scaffold support

Selected by `.l`, the legacy `.d` chooser, or CLI `--volt`.
The exact supplied `volt.txt` (SHA-256 prefix `e811fd16`) now receives its
statically reconstructed Lua result, without the payload VM, with exit code 0.
**This is a hash-locked, stored result for one audited specimen, NOT a generic
Voltfuscator VM devirtualizer.** The runner authenticates both input and output.

Other matching inputs retain partial string-layer unpacking: 93 outer strings
and 97 inner lookups for the fixture, VM retained, explicit partial status,
CLI exit 2. Unsupported scaffolds fail closed, never falling back to tracing.
Only the Catmio banner is emitted as a code comment. See
[VOLT_SUPPORT_ES.md](VOLT_SUPPORT_ES.md) for recovery provenance and limitations.


## Extracción estática genérica

La extracción estática es una etapa interna de `.l`; no añade comandos al bot.
Para diagnóstico local: `python router.py entrada.lua salida.lua --generic`.
Extrae candidatos sin ejecutar la muestra; nunca afirma desvirtualización universal.
Consulta [GENERIC_SUPPORT_ES.md](GENERIC_SUPPORT_ES.md) para cobertura, límites y estados parciales.


## Mejoras del envlogger

La interfaz del bot no añade comandos: se ha retirado el alias añadido anteriormente.
Jerarquías, clonación, destrucción recursiva y señales tienen nuevas pruebas de regresión.
Consulta [ENVLOGGER_MEJORAS_ES.md](ENVLOGGER_MEJORAS_ES.md) para el alcance real y las limitaciones de emulación.


## Environment v2

Tanda v2: CollectionService funcional, búsquedas coherentes, DataStores por trabajo, JSON acotado e inventario de APIs pendientes.
Consulta [ENVIRONMENT_V2_ES.md](ENVIRONMENT_V2_ES.md) para límites y pruebas. No es emulación completa de Roblox.


## Environment v3

MemoryStoreHashMap/SortedMap con estado local, TTL virtual, rangos y páginas; ContextActionService conserva enlaces sin ejecutar callbacks al registrarlos; validación adicional de atributos y señales de propiedades.

**357 tests pasados, 11 omitidos y 39 subtests pasados.** La simulación de backend y los callbacks no observados mantienen estado parcial: no se afirma emulación completa de Roblox ni desvirtualización universal. Consulta [ENVIRONMENT_V3_ES.md](ENVIRONMENT_V3_ES.md) para contratos, límites y pendientes.


## Environment v4

Colas MemoryStore con prioridad/FIFO, recibos, invisibilidad, TTL y esperas virtuales finitas; Debris con destrucción programada y capacidad acotada, sin consumir el cupo de tareas de usuario.

**387 tests pasados, 11 omitidos y 39 subtests pasados.** La simulación sigue siendo local; las esperas indefinidas no resolubles se rechazan y el uso de backend mantiene estado parcial. Consulta [ENVIRONMENT_V4_ES.md](ENVIRONMENT_V4_ES.md) para contratos, límites y diferencias con Roblox.


## Environment v5

Registro sincronizado con los 352 servicios del dump, más 20 nombres de compatibilidad identificados por separado. Inventario completo de sus 975 clases, 8473 miembros y 717 enums en `docs/environment_api_catalog.json`.

PhysicsService añade 15 operaciones locales de grupos de colisión; el fallback de APIs desconocidas no ejecuta callbacks ni crea hijos ficticios. **Inventariar no equivale a implementar todas las APIs.** Las simulaciones y aproximaciones conservan estado parcial.

**409 tests pasados, 11 omitidos y 39 subtests pasados.** Consulta [ENVIRONMENT_V5_ES.md](ENVIRONMENT_V5_ES.md) para cobertura, límites, APIs pendientes y reproducción de los informes.


## Environment v6

MessagingService añade suscripciones y entrega local acotada, desconexión, copias por receptor y publicaciones anidadas sin recursión de despacho. Teams/Players consultan la jerarquía representada y manejan asignaciones locales Team/TeamColor/Neutral sin fabricar jugadores.

**433 tests pasados, 11 omitidos y 39 subtests pasados.** No son todas las APIs: las simulaciones, métodos pendientes y diferencias del motor se detallan en [ENVIRONMENT_V6_ES.md](ENVIRONMENT_V6_ES.md). La interfaz del bot sigue sin nuevos comandos.


## Environment v7

RunService conserva bindings de render sin ejecutarlos al registrar, permite cancelarlos/reemplazarlos por nombre y añade bindings seriales de Animation/Simulation con StepFrequency y conexiones desconectables. Siete señales de frame y sus esperas usan un reloj virtual acotado de 60 Hz.

**464 tests pasados, 11 omitidos y 39 subtests pasados**, incluyendo 31 pruebas nuevas. Los límites de frames/callbacks producen estado parcial explícito; no se afirma equivalencia con el scheduler nativo ni implementación de todas las APIs. Consulta [ENVIRONMENT_V7_ES.md](ENVIRONMENT_V7_ES.md) para fases, contratos y pendientes.

## Reported `.l` regression fixes

See [DUMPER_FIXES_ES.md](DUMPER_FIXES_ES.md) for ContentId defaults, Markdown link intake, HTML rejection, missing Prom dependency diagnostics, offline loader status and worker shutdown fixes, including the samples that remain incomplete.
