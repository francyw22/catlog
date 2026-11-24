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

## Importing Studio's Lua source for research

For the nested 34-package bundle created from the official release:

```sh
python3 scripts/import_studio.py /path/to/bundle.zip /path/to/new-empty-directory
```

The importer verifies the two source archives against the bundle's package
manifest, rejects unsafe paths and extracts only `.lua` / `.luau` files into
`scripts/` and `luapackages/`. Hash checks detect corruption but do not prove
that the manifest or bundle is authentic: use official downloads. The files
are reference material, not installed Roblox modules: no imported code is
executed, exposed to the sandbox, or silently added to this repository. They
may depend on Roblox-only services and remain subject to their licenses. This
is not a conversion of the native engine, compiled `.rbxm` plugins or assets.

`DateTime` now has a partial Luau adapter built from the API documentation
shipped in Studio, backed by Lune's datetime library. It supports timestamps,
ISO dates, UTC/local components, constructors and comparisons. Locale-based
`FormatUniversalTime` and `FormatLocalTime` explicitly raise unsupported
errors; the object is a Luau table, not native Roblox userdata. Timezone and
error details may differ from Roblox and have not been verified in Studio.
