# Aspect engine

The `.l` engine is Aspect (`4sp3ct.luau`), a Roblox-environment logger that runs
an obfuscated script once inside a mocked Roblox/executor environment and writes
the observed behaviour as readable Luau.

Dumper credits: leaked by @feariosz0 (Discord); this copy is the
`aspect-dumper-full-fixed` build. `core/io/apidump.json` is the Roblox API dump
the mock is built from; `core/misc/` receives its diagnostic files at run time.

Usage from the bot (never by hand): `bot/runner.py` copies `4sp3ct.luau` into a
throwaway job directory together with a symlink to `core/io/apidump.json`, then
runs `lune run 4sp3ct.luau <input.lua> <result.lua>` under hard resource limits.
The job directory is deleted before the run returns.

The delivered dump keeps exactly one comment — the CatLog banner — because
`catlog/redact.py` strips every comment and re-adds it.
