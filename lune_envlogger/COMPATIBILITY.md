# Experimental Lune mock compatibility matrix

This matrix describes the **independent** `lune_envlogger/` implementation,
not the older CatLog engine. It is a prioritization report, not an exhaustive
Roblox API inventory or a certification. Status refers to the behavior listed,
not to the entire API or every edge case:

- **PASS**: the listed scenarios pass a focused regression test on Lune 0.11.1.
- **FAIL**: the unmodified user-provided eunc test reports a failure.
- **UNSUPPORTED**: no functional implementation is present.
- **INCORRECT MOCK BEHAVIOR**: implemented approximately or a known deviation.

| API / behavior | Status | Current behavior and coverage | Missing functionality / cause |
|---|---|---|---|
| Instance creation, inheritance, parenting, descendants | PASS | Reflection-backed `IsA`, userdata identity and basic tree operations, covered in `tests/test_lune_prototype.py` and `spec.luau`. | Reflection metadata and local class fallback are not a complete runtime; event ordering and reentrant mutations need more validation. |
| `Clone`, `Destroy`, `ClearAllChildren` | PASS | Tree cloning, descendant destruction and parent/child events have focused tests. | Engine-managed resources and all Roblox lifecycle edge cases are not modeled. |
| Property write validation | PASS | Lune reflection class/property inheritance, common datatype and enum checks, `Ref` and readonly checks; regression covers unknown writes and invalid types. | This is not a complete descriptor implementation: unknown reads still return nil, some datatypes and runtime/security rules are not enforced, and portable mode lacks full metadata. |
| Attributes | PASS | Attribute storage, snapshots, signals, valid name and type checks have focused regressions. | Not every Roblox datatype or edge-case limit is verified. |
| `RBXScriptSignal`, connection, scheduler | INCORRECT MOCK BEHAVIOR | `Connect`, `Once`, `Disconnect`, `Wait`, bounded tasks and callback isolation are tested. | Scheduling uses deterministic virtual time, not Roblox frame timing; coroutine and concurrent event semantics remain approximate. |
| Roblox datatypes and `Enum` | INCORRECT MOCK BEHAVIOR | Lune's `@lune/roblox` provides many actual datatype and enum implementations; eunc and Lune smoke tests exercise a subset. | Not all Roblox datatypes exist in Lune; version gaps and serialization differences remain. `DateTime` and `Random` are not implemented here. |
| `Workspace:Raycast`, spatial overlap and collision groups | INCORRECT MOCK BEHAVIOR | Rotated box queries, filters and a 32-group registry with collision matrix, renaming and unregistration are tested. Groups filter ray and overlap queries. | Treats geometry as oriented boxes; terrain and mesh collision are not implemented. The registry does not simulate physical collisions. Queries are not reconstructed in output traces. |
| `Model` pivots, bounding box and scaling | INCORRECT MOCK BEHAVIOR | Parts are transformed by relative `CFrame`; rotated bounds and simple part-only model scaling are tested. Persistent-player membership is stored with client-side lookup. | No streaming or replication; scaling rejects hierarchies with attachments, joints, constraints, meshes or nested models; other model behavior is incomplete. |
| Camera and GUI absolute layout | INCORRECT MOCK BEHAVIOR | Camera projection, FOV conversion, Scriptable camera roll, non-VR render CFrame and nested rectangular GUI layout are tested against a fixed viewport. | Viewport is simulated (default 800×600); FOV clamps and signal behavior need further validation. No VR head transform, screen cutouts, rendering or full layout engine. |
| Attachment transforms and constraints | INCORRECT MOCK BEHAVIOR | Local and world CFrame, position, orientation and axis reads, nested attachments, moving parents and constraint reference snapshots have Lune tests. | Axis setters explicitly fail; animated Bone transforms and derived-property change notifications are not implemented. Constraints do not drive physics. |
| `HttpService` JSON and URL encoding, Lighting clock, Debris | PASS | JSON round trip, URL encoding, random UUID v4 generation, clock conversion and timed destruction tested. | Network requests remain disabled; other service features are incomplete. |
| `LogService`, print and warn | INCORRECT MOCK BEHAVIOR | Bounded 512-entry history, message signal, clear, severity and structured messages/errors are tested with both Lune and standalone Luau. | Uses virtual timestamps, not wall time; no Studio output window, host log history or full structured-error stack. Context tables and callbacks are not reconstructed in traces. |
| `Teams` and `RunService` mode | INCORRECT MOCK BEHAVIOR | Team list tracks child Team instances; mode reports an executing non-Studio client without rollback. Both runtimes exercise the portable cases. | No team replication, frame engine, Studio simulation or server session. |
| Player lookup | INCORRECT MOCK BEHAVIOR | Lookup by user ID and character searches the mock player list; tested with explicitly configured IDs. | The mock does not know the real local player identity or replicate players. |
| Humanoid health and state | INCORRECT MOCK BEHAVIOR | Health, damage, ForceField, explicit state transitions, enabled-state storage, accessory addition/removal, matching attachment weld creation and signals have tests. | Move stores a horizontal intended direction and speed; camera-relative movement errors explicitly. MoveTo detects an already-reached target or times out after eight virtual seconds, but neither moves the character; physics, animation and the real engine state machine are absent; accessory welds do not simulate a rig or forces; enabled flags do not drive simulated physics. With no animation playback support, the playing-track list is always empty. |
| Headless input, context actions and GUI focus | INCORRECT MOCK BEHAVIOR | No devices are connected; input queries return empty snapshots. Context action bindings/metadata, navigation flags, TextBox focus transitions and StarterGui core GUI flags/signals are tested. GUI menu settings are stored. | No host input injection, event dispatch, touch buttons, visual menus or real text editing; disconnected gamepad capabilities and inertial scroll velocity are empty/zero; focus visibility rules and device defaults differ from a real client. Core GUI flags do not render anything. Action callbacks are not reconstructed in traces. |
| `TweenInfo` / `TweenService` | INCORRECT MOCK BEHAVIOR | Virtual-time interpolation, easing, pause, cancel, repeat, reverse, completion events, conflicts and numeric/vector `SmoothDamp` have focused Lune tests. | Frame timing is simulated; exact Roblox easing, `SmoothDamp` for CFrame, tween ownership and edge cases require further validation. Tween-driven changes may also appear as property writes in traces. |
| `BasePart:GetJoints`, `GetConnectedParts`, `GetMass` | INCORRECT MOCK BEHAVIOR | Tests cover weld connectivity, transitive traversal, reference changes, destruction, material density and basic part shapes. | The graph models active joint references, not a physics solver; mass is limited to `Part` block/ball/cylinder and `WedgePart`, not mesh or union geometry. |
| Terrain and gravity simulation | INCORRECT MOCK BEHAVIOR | Virtual-time analytic free flight is tested for isolated, unanchored, non-collidable parts. | No terrain voxels, contact, rotational dynamics, joints, forces or rigid-body solver; collidable and connected parts are excluded. Physical changes do not emit property notifications. |
| `RotationCurve` | INCORRECT MOCK BEHAVIOR | Mutable key values, sorted storage, snapshots, replacement, removal and constant/linear rotation sampling have focused tests on real Lune; storage also has a dependency-injected portable Luau test. | Cubic interpolation explicitly errors; key-array trace serialization and exact edge cases need more work. Standalone Luau does not provide the required Roblox datatypes without injected dependencies. |
| `Path2D`, pathfinding and text measurements | UNSUPPORTED | PathfindingService creates a Path with initial NoPath status and empty waypoints; ComputeAsync explicitly errors. | No geometric paths, navigation mesh, real path computation or font layout. |
| Sound | INCORRECT MOCK BEHAVIOR | Logical play, pause, resume, stop and positions/signals and listener selection are tested without audio. | No asset loading, duration discovery, rendering, spatialization or time-driven audio playback. |
| MaterialService | INCORRECT MOCK BEHAVIOR | Override names are stored in reflected properties, and variant lookups search service descendants by name and base material. | No material rendering; duplicate variant precedence and full material coverage need validation. |
| Humanoid tool equipment | INCORRECT MOCK BEHAVIOR | Equip/unequip reparents tools between a character and its player Backpack; local tool icon lookup is tested. | No grip joints, Tool activation, equip signals or physical tool simulation; NPC unequip has no Backpack. |
| Network, marketplace and platform services | UNSUPPORTED | Network access is blocked; environment supplies only selected simulated services. | Real client/server, platform, input, asset and commerce behavior cannot be inferred from this standalone runtime. |
| `require`, `script`, unrestricted `debug`, executor globals | UNSUPPORTED | Host `require`, host filesystem and unrestricted debug/environment access are deliberately excluded. | Providing host access would undermine the isolation boundary; no sandbox claim is made. |

## Baseline and verification

The unmodified provided `eunc_v5.txt` (SHA-256
`6395e309d2d2708827013d10022fc73c0f7a773a9c90318902752727b7f39f8d`) reported
**992 passed / 84 failed out of 1,076** on real Lune 0.11.1 after the changes
in this phase; this is the script's own report, not a complete conformance test.
Before this phase it reported 983/1,076. The completed run recorded 1,897 events, seven unsupported values, no callback errors and no pending tasks. The file and its expected results were
not modified. The local Python suite contains 19 tests; the exact number skipped
when Luau is unavailable is reported with the run rather than treated as a pass.
See `CORPUS.md` for the independent obfuscator corpus results.

The mock executes untrusted code only in a separate experimental process and is
**not a secure sandbox**. OS-level isolation, networking restrictions and
resource limits are required; even those are defense in depth, not a guarantee.
