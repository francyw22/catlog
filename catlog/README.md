# CatLog engine (Aspect)

The `.l` engine is Aspect (`4sp3ct.luau`), a Roblox-environment logger that runs
an obfuscated script once inside a mocked Roblox/executor environment and writes
the observed behaviour as readable Luau. It lives in the `catlog/` package
together with `redact.py` (the delivered-file watermark), `binpath.py` and
`lune_setup.py` (the startup preflight).

Dumper credits: leaked by @feariosz0 (Discord); this copy is the
`aspect-dumper-full-fixed` build. `core/io/apidump.json` is the Roblox API dump
the mock is built from; `core/misc/` receives its diagnostic files at run time.

Usage from the bot (never by hand): `bot/runner.py` stages a throwaway job
directory with the input under a fixed name and a symlink to
`catlog/core/io/apidump.json`, then runs
`lune run 4sp3ct.luau <input.lua> <result.lua>` there under hard resource
limits. The job directory is deleted before the run returns.

The delivered dump keeps exactly one comment — the CatLog banner — because
`catlog/redact.py` strips every comment and re-adds it.
