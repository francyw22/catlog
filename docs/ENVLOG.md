# Envlog output and failures

The bot uses the CatLog engine (`catlog/catlog.luau`) through
`bot/runner.py`, which spawns Lune directly with hard resource limits and a
wall-clock timeout. It records supported operations from one execution, not
original source or untaken branches. The limits are defense in depth, not a
security guarantee; use a separate disposable, locked-down container or VM —
the engine's sandboxed `request`/`HttpGet` can reach the real network.

Script errors, load crashes, resource limits, and comment-only or empty
dumps are not reported as successful runs. A dump is delivered only when it
holds executable code; the engine's banner is stripped and the single
CatLog comment (`-- Logged with Catmio | …`) is re-added, so the delivered
file carries exactly one comment. The engine's own diagnostics
(`core/misc/CRASH.txt`, `core/misc/debug_load_err.txt`) are attached only
when nothing else survived the run; they are raw engine output and not
necessarily valid code.

The traced script cannot require modules (`@lune/*` requires are forbidden
inside the sandbox), but the mock is incomplete and host isolation remains
essential.
