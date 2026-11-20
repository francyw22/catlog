# Experimental Lune environment logger

This independent Lune logger is used by both the CatLog CLI and bot through
`tools/run_lune_isolated.sh`. It is incomplete, is **not a validated security
sandbox**, and must not be exposed to untrusted scripts on a privileged or
sensitive host. Deploy inside an additional disposable isolated environment
with no credentials, network access, host mounts or sensitive files. A Luau
global allowlist alone is not a security boundary. `@lune/roblox` datatypes and
this model do not implement Roblox 1:1.
The model implements a subset of the instance hierarchy, userdata-shaped
instances, parenting, cloning, child destruction, descendant signals, timed child
waits, attribute validation, partial reflection-backed property validation,
DataModel-scoped collection tags, selected services, coupled part transforms,
model bounding boxes, pivots and limited part-only scaling, a joint-reference
graph, mass for selected primitive shapes, oriented-box raycasts and overlap
queries with collision-group filtering, camera projection with a configurable
simulated viewport, simplified GUI layout and focus, headless input and action
registry, a bounded LogService history, lighting clock, JSON, delayed debris,
virtual-time property tweens, limited free-flight ballistics with approximate constant angular velocity, logical sound transport,
UUID v4 generation, material override and variant lookup, sound listener state,
player tool parenting, accessory and rig attachment joints, Path2D cubic
sampling, local chat callbacks, localization table storage and simple key
translation, approximate DejaVu fallback text measurement, constant and linear rotation curves,
selected Humanoid state and health, client-player and scalar-property defaults,
a virtual clock, optional host-supplied static sensor snapshots and simulated server epoch, `print`/`warn`,
and bounded `loadstring` capture. The Lune driver requests the bundled
reflection database for class ancestry and defaults; the basic integration has
been exercised with Lune 0.11.1 in CI, not comprehensively verified. Network access is not simulated: an
`HttpGet` attempt is recorded and then fails without making a request. A
bounded virtual-time scheduler models a subset of `task.spawn`, `defer`,
`delay`, `cancel`, and `wait`; it is not frame-accurate and future tasks may
remain pending when the main script ends.

Embedded hosts can pass `Logger.new` the options `serverEpoch` (Unix seconds),
`internalTestCapabilities` (boolean), and `sensorSamples`. The latter accepts
`acceleration` and `gravity` as Vector3 values; rotation requires all three of
`rotation` (CFrame), `rotationPosition` (Vector3) and `rotationDelta` (Vector3).
See `sensor_spec.luau` for an executable example. These are fixtures, not device
measurements, and do not generate sensor-change events.

Embedded hosts may also supply dependency callbacks `totalMemoryUsageMb`,
`audioMixerTime`, and `physicsMetrics` (returning a table with `fps`,
`throttling`, and `awakeParts`) for real data from their own backends. Missing
providers explicitly error; no Roblox engine, audio mixer, or physics telemetry
is implied. The `memoryCategoryNames` option supplies a list for the
InternalTest-only category query; see `host_services_spec.luau` for examples.
Virtual input reports unavailable (`nil`) and an untextured beam offset is a
no-op; textured beam animation is not implemented. A bounded planar join planner
supports explicit weldable surfaces on aligned blocks; unsupported geometry
errors instead of silently inventing joints.

Optional `deps.adapters` callbacks bridge selected commerce prompts, avatar
inspection and descriptions, particle/trail commands, local audio, controller
images, and mesh updates. `host_bridges_spec.luau` defines the callback contract
and tests validation, dispatch, copying, and failures. The standalone driver
installs **none** of these backends: calls fail rather than pretend to purchase,
render or play audio. A host adapter is trusted code and may cause real side
effects, including purchases. Never connect such callbacks to untrusted scripts;
the host is responsible for authorization, consent, isolation and the backend
semantics. Mesh metadata copying alone does not supply collision geometry.

For embedded hosts, `serverMode=true` selects a **simulated** server (the standalone
driver also accepts `--server-mode=true`);
`serverPlayers` can provide explicit `{userId, name, localeId?}` fixtures.
The host can deliver a simulated receipt through `logger.deliverReceipt(...)`;
handlers are filtered and disconnectable, but there is no real purchase,
retry, transaction persistence or yielding-handler support. Server remote sends
and bulk purchase require explicit trusted transport callbacks. `studioMode=true`
permits host-backed stream clients: their lifecycle is simulated and the
backend must provide the actual connection. By default no connection is opened.
Internal Harmony controls and microphone selection require both
`internalTestCapabilities=true` and trusted backend callbacks.

In simulated server mode, DataStoreService provides per-logger in-memory stores:
Get/Set/Update/Increment/Remove, local OnUpdate notifications, simulated versions,
metadata and user IDs, plus ordered stores and sorted pages. Data is copied and
is lost when the logger is discarded. This is not Roblox cloud storage: there is
no persistence, cross-server sharing, throttling, four-second cache, real version
IDs, key/version listing or full option and size-limit enforcement. Callbacks that
yield are rejected; no external service is contacted.

An optional `deps.getSecret` callback supports opaque Secret values with prefix
and suffix transformations. No secret store or HTTP integration is built in.
This prototype is **not a vault**; do not inject actual credentials into a
logger running untrusted code. See `receipt_spec.luau`, `server_bridge_spec.luau`
and `web_stream_spec.luau` for fixture contracts and tests.

It serializes **observed operations**, not original source. Unknown values are
marked as unsupported; callbacks are approximated in separate coroutines and
their definitions are not included in the trace. Scheduling, inheritance,
errors, properties and many Roblox services remain incomplete. Spatial queries
use oriented bounding boxes even for meshes, spheres and wedges; they do not
model terrain or Roblox collision geometry. Free-flight physics excludes collisions, torque and angular acceleration,
constraints and rotational dynamics. Sounds are not loaded or rendered. Humanoid
Move and MoveTo do not simulate locomotion; camera-relative Move and path
computation explicitly error. No connected gamepads or scrolling inertia are
simulated. Sensor readings are static host-injected fixtures, not hardware data;
without them sensor queries error. The optional server epoch is a mock clock,
not a synchronized server. InternalTest memory-category access is disabled
unless explicitly enabled by the host, and returns an empty array with a warning
because memory tracking is disabled. Tool equipment does not create grips or fire equip/activation events,
and material variants do not render. Path2D has no rendering or arc-length
sampling. Text measurement is not Roblox SourceSans: it uses DejaVu Sans
advance widths without shaping or kerning and rejects other fonts. See
`DEJAVU-LICENSE.txt`. The sun direction is approximate and the moon is assumed
opposite it. Chat and localization lack delivery, filtering and cloud data;
player locale defaults to simulated en-us, not the real user account. A mock
user ID and name can be configured by the host; absent configuration, the user
ID defaults to the synthetic value `1000000000000`, not a real account. Explicit prediction On errors because rollback is unavailable. Render
callbacks run once per virtual clock advance rather than once per actual frame.
Optional fixed-step callbacks run at simulated frequencies with a finite callback
budget and interleave with virtual-time tasks; physics, rollback and
synchronized-property restrictions are not implemented. A collision-group registry filters
queries, but does not implement physical collision simulation. Input and GUI
are headless: there are no connected devices, input dispatch, touch buttons or
rendered menus. Query calls and returned results are not currently reconstructed
in emitted traces. Captured chunks
are data seen at runtime, not necessarily the original program. A logger
instance is single-use. No obfuscator original-source recovery is claimed.

With Lune 0.11.1 installed, in an isolated environment:

```sh
lune run lune_envlogger/run.luau /path/to/input.lua
python tools/bench_lune_envlogger.py /path/to/samples --runtime /path/to/lune
# Optional simulated identity (never inferred from an actual Roblox account):
lune run lune_envlogger/run.luau /path/to/input.lua --player-user-id=12345 --player-name=Fixture --locale-id=es-es
# Optional simulated fixed-step callbacks (off by default):
lune run lune_envlogger/run.luau /path/to/input.lua --fixed-simulation=true
# Simulated server clock, not a connection or synchronization:
lune run lune_envlogger/run.luau /path/to/input.lua --server-epoch=1700000000
# Linux only: adds namespaces, an isolated temporary root and resource limits.
# Options are forwarded as separate arguments, not shell-interpolated.
# This is defense in depth, not a security guarantee.
tools/run_lune_isolated.sh /path/to/input.lua --player-user-id=12345 --player-name=Fixture
```

The driver prints one JSON object: protocol `version`, status, hex-encoded
`error_hex`, `events_hex`, and `chunks_hex`, and counts for callback errors,
unsupported values, signal subscriptions, scheduled callbacks whose definitions
are not recorded, and tasks still pending at the end. `suspended` and
`scheduler_limit` statuses distinguish incomplete executions. Encoding preserves
binary strings.
Diagnostics and chunks may include untrusted input or sensitive data; do not
publish the raw JSON to other users. The host must impose process, memory and
output limits; the event/chunk limits are not a substitute. The benchmark adds
an execution timeout, not an OS sandbox or memory limit.

The core's portable tests use stock Luau with a small loader adapter:

```sh
luau lune_envlogger/spec.luau
python tools/bench_lune_envlogger.py /path/to/samples --runtime /path/to/luau --portable
```

Lune already executes Luau; this prototype runs the same portable core contract
with both Lune and the standalone Luau CLI. The `--portable` adapter uses a
Luau native vector for basic Vector3 support, but does **not** provide Lune's
reflection or Roblox datatype library. It is not a bridge that gives standalone
Luau access to Lune modules. The runtimes' compatibility scores cannot be
compared as if they exposed the same APIs. Lune is installed locally at
`.lune/bin/lune` in this workspace; the ignored binary is not committed. CI
builds a pinned Luau CLI, runs the shared contract on both runtimes, and runs
the real Lune driver and pinned corpus in restricted containers. Those tests do
not verify the security of this design or full Roblox compatibility. See `COMPATIBILITY.md` for the current behavior
matrix and `CORPUS.md` for corpus results and limitations.
