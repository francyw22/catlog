# Aspect logger: quarantined upstream snapshot

This is the user's requested logger, copied unchanged from
[`neosnappp/aspect-dumper-full-fixed`](https://github.com/neosnappp/aspect-dumper-full-fixed)
commit `eca53358ac268a77500dbf10f6743f760e5e0bf3`. The user stated that the
logger is theirs and authorized its integration; the repository itself does not
state a license. The input sample and generated output from upstream were not
copied. The API JSON is upstream metadata, not Roblox Studio source code.

**Not connected to CatLog or the Discord bot. Do not run it on untrusted input.**
This snapshot is retained for inspection, not represented as a secure sandbox.
The existing Lune logger remains active until a replacement is tested and the
public-bot security boundary can be enforced. In particular, this snapshot is
not a solution for UserLAnd or Termux, where the existing isolation preflight
fails.

SHA-256 of the upstream files:

- `aspect.luau`: `830501f273f2586c4759d129a7d6456160b84f4be45581ed78935f7ed1f4757e`
- `core/io/apidump.json`: `88de6ce88153b2c7d226d7c2d22752e6e04d266c28b36809d9d61bf8256cf6bd`

## Static findings and blockers

Inspection found the script exposes host `require` and `_G` in the environment
used for uploaded scripts, and its `readfile`/`loadfile` wrappers fall back to
`@lune/fs` on the host. It also imports `@lune/net` and `@lune/process`. These
facts do not by themselves prove malicious intent, but they make it unsafe to
run arbitrary Discord uploads directly on the bot host. A clear example is
`require('@lune/fs')` or `readfile` against paths available to the process.

The current code also catches coroutine errors before saving a result. An
integration must propagate compile errors, script errors, timeouts and partial
output without treating them as success; isolate per-job files and impose
resource/output bounds. Tests must cover filesystem/network/process access,
credential exposure, malicious input, concurrency, timeout and cleanup.

On Android, a genuinely isolated backend (or a separately secured executor) is
still needed and must be tested on the actual device. Removing access to a few
names from the Luau environment is not enough to claim OS-level isolation.
No proprietary or leaked Roblox Studio implementation was incorporated.
Roblox services backed by actual cloud systems or the native game engine cannot
be supplied merely by an API metadata dump; see the existing compatibility
matrix for mock limitations.
