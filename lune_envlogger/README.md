# Experimental Lune environment logger

This is a **new, independent prototype**, not the existing CatLog logger. It is
not wired to the bot or its `.l` command. It is incomplete, has not been
validated as an operating-system sandbox, and **must not be used to execute
untrusted scripts on a bot host**. Use only in a disposable isolated environment
with no credentials, network access, host mounts or sensitive files. A Luau global
allowlist alone is not a security boundary. `@lune/roblox` datatypes and this
small model do not implement Roblox 1:1.

The model currently implements basic instance hierarchy, property writes,
selected signals and attributes, `game:GetService`, some datatypes exported by
Lune, a virtual clock, `print`/`warn`, and bounded `loadstring` capture. It
serializes **observed operations**, not original source. Unknown values are
marked as unsupported; callbacks, scheduling, inheritance, errors and many
Roblox services are incomplete. Captured chunks are data seen at runtime, not
necessarily the original program. No claim is made that any obfuscator's
original source can be recovered.

With Lune 0.11.1 installed, in an isolated environment:

```sh
lune run lune_envlogger/run.luau /path/to/input.lua
python tools/bench_lune_envlogger.py /path/to/samples --runtime /path/to/lune
```

The driver prints one JSON object: protocol `version`, status, hex-encoded
`error_hex`, `events_hex`, and `chunks_hex`. Encoding preserves binary strings.
Diagnostics and chunks may include untrusted input or sensitive data; do not
publish the raw JSON to other users. The host must impose process, memory and
output limits; the event/chunk limits are not a substitute. The benchmark adds
an execution timeout, not an OS sandbox or memory limit.

The core's portable tests use stock Luau with a small loader adapter:

```sh
luau lune_envlogger/spec.luau
python tools/bench_lune_envlogger.py /path/to/samples --runtime /path/to/luau --portable
```

`--portable` does **not** exercise Lune or the Roblox datatype library. Lune
itself could not be installed in the development sandbox because its release
asset host was unreachable. Thus the Lune driver, its API integration, and the
security of this design have not been verified. See `CORPUS.md` for the actual
portable results and limitations.
