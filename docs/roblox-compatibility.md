# Roblox compatibility research

CatLog is a mock running on Lune, **not** a Roblox client or Studio. Matching
metadata or a few probes does not demonstrate 1:1 behaviour or prevent every
environment fingerprint. Many Roblox engine APIs depend on native code,
services, permissions, networking, or state that the mock does not have.

## Studio files examined

The scan used the official Windows Studio release `0.748.0.7481526`
(`version-8d7a1009c17e4ff8`), downloaded from `setup.rbxcdn.com`. The
`extracontent-scripts.zip` package contains 2,619 `.lua` files; the
`extracontent-luapackages.zip` package contains 4,782. A textual search found:

| Literal | scripts files | Lua package files |
| --- | ---: | ---: |
| `getfenv` | 1 | 1 |
| `setfenv` | 1 | 1 |
| `debug.info` | 0 | 17 |
| `debug.getinfo` | 0 | 0 |

These counts are **file counts, not detections**: some occurrences may be
comments, strings, tests or other ordinary code. This search did not inspect
binary plugins, the compiled executable, dynamically loaded assets or server
code. It cannot establish how many detectors exist.

## Implemented compatibility

* `getfenv` validates stack levels, keeps the script environment stable,
  handles function arguments and does not return the host environment.
* `setfenv` function environments are remembered for `getfenv` lookup.
* CatLog's `debug.getinfo` extension categorizes its `getfenv` compatibility
  wrapper as `C`. The wrapper is still implemented in Luau; this is metadata
  emulation, not a native C closure. Standard Roblox Luau exposes
  `debug.info`, not the Lua 5.1 `debug.getinfo` extension. Consequently the
  original example's first `pcall` may fail in standard Roblox, and its result
  alone does not prove an environment genuine.

Run `python3 -m unittest discover -s tests -p 'test_environment_compatibility.py'`.
Tests run scripts through the sandbox and check for coroutine errors, not just
the process exit code. They use Lune as a reference for the invalid-level
behaviour; no execution against a live Roblox Studio instance is claimed.
