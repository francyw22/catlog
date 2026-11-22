# CatLog dynamic envlog

CatLog and the bot execute input through the Aspect environment logger
(`aspect/4sp3ct.luau`). The trace contains supported operations observed
during one execution, not original source, untaken branches or code that
never ran.

## Runtime path

1. `bot/runner.py` stages a throwaway job directory: the input under a fixed
   name, a read-only symlink to `aspect/core/io/apidump.json`, and a scratch
   `core/misc/` for the engine's diagnostics.
2. `bot/runner.py` spawns Lune directly (exec, never a shell) with
   `lune run 4sp3ct.luau <input> <result>` in that directory, a rebuilt
   environment (only `PATH`), hard resource limits and a wall-clock timeout.
3. The Aspect engine runs the script once inside its mocked
   Roblox/executor environment (built from the API dump) and writes the
   observed behaviour as readable Luau.
4. The Python bridge classifies the run: a dump without executable code, a
   load that crashed (`CRASH IN LOADSTR`), or a coroutine error is a
   failure with a fixed sentence — never an empty or comment-only file
   delivered as success.

Credits: the dumper was leaked by @feariosz0 (Discord) and fixed by
neosnappp (`aspect-dumper-full-fixed`). This repo's wrapper, bot and
delivery pipeline are CatLog's; the trace format and the mock are Aspect's.

## What the engine reports

A successful dump is Luau code: the operations the script performed, in
order, against the mock. The engine's own banner (a `--[[ … ]]` comment
naming Aspect) is part of its output file; the bot strips every comment and
re-adds the single CatLog banner before delivery, so the delivered file
carries exactly one comment — the CatLog one. The engine also writes
diagnostics into `core/misc/` (`CRASH.txt`, `debug_load_err.txt`) inside the
job directory; they are read (bounded) and attached only when nothing else
survived the run.

The traced script cannot `require` anything (a plain `require` is recorded
as text and `@lune/*` requires are forbidden), and its sandboxed
`request`/`HttpGet` can reach the real network — see the runtime-model note
in the README about running the bot in a disposable container.
