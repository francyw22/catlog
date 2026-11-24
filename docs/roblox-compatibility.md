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

## Binary Studio plugins: extraction, not decompilation

In Studio version `0.748.0.7481526`, `RobloxStudioBeta.exe` is an x86-64
Windows PE executable of 223,949,776 bytes. `objdump` shows no COFF symbol
table and references a separate PDB file that was not included in the bundle.
It cannot be transformed automatically into the original Luau source: the
native application contains compiled machine code, not a Luau script.

The 9SliceEditor built-in `.rbxm` was inspected separately. Its binary chunks
use Zstandard compression. The `Source` properties contained 2,934
`ModuleScript` and 2 `Script` values of type 0x1d. In that sample all 2,936
started with byte 14 and contain compiled Luau bytecode, **not text source**.
They may include bundled dependencies and should not be counted as 2,936
unique plugins. The old bundled Lune deserializer failed on this model, so
this inspection used a small reader for the relevant binary chunks instead.

To inspect a plugin's encoded scripts:

```sh
python3 -m pip install zstandard lz4  # optional dependencies for compressed chunks
python3 scripts/extract_plugin_bytecode.py /path/to/plugin.rbxm /path/to/new-empty-directory
```

The output contains indexed `.luau-bytecode` blobs and their SHA-256 hashes;
it is not decompiled source. The parser does not reconstruct instance paths,
verify the plugin signature or load/execute its code. Do not run untrusted
bytecode. The result is research input, **not** installed CatLog functionality;
Studio APIs, UI, services and permissions would still need implementations and
validation.

A subsequent scan of all 114 built-in plugin models found 327,757 nonempty
Source property occurrences. Of these, 321,945 were encoded as type 0x1d
and began with byte 14; 5,812 were type 0x01 and decoded as UTF-8 text.
SHA-256 deduplication found 16,848 unique type-0x1d values and 3,407 unique
text values. Counts include repeated bundled dependencies and are not counts
of independent features. Scanning binary chunks is not decompilation and does
not establish that the text runs independently of the Roblox engine.
