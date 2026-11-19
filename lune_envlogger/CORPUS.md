# Portable corpus smoke test

One sample from each family below was fetched from
[terrorlua/obfuscator-samples](https://github.com/terrorlua/obfuscator-samples)
at repository commit `6fe426e556401fe204e704f3d424f0cdc90232dc`. Samples are
not copied into this repository. This was a **Luau CLI portable-core test**, not
a Lune test, using an 8-second process timeout and no Lune datatype library.
The logger executed one path; the corpus does not provide corresponding original
source for these samples. No original-source recovery was verified.

| Sample path | Status | Events | Captured chunks |
|---|---:|---:|---:|
| `77fuscator/0.4.7/6ccb51ff80b8ca2c.lua` | script error | 0 | 0 |
| `Boronide/Default/9ba83fa4ab6b65dc.lua` | script error | 0 | 0 |
| `IronBrew2/26d9d1a19aa5aca2.lua` | script error | 0 | 0 |
| `LuaObfuscator/ChaoticEvil/6e2085a5e17f667e.lua` | finished | 0 | 0 |
| `MoonSec/V2/f59111719bb6d92c.lua` | script error | 0 | 0 |
| `PSU/v4.0A/fd2c0b1848eb0bd8.lua` | script error | 0 | 0 |
| `Prometheus/Medium/beddbac3c8653f79.lua` | finished | 1 | 0 |
| `SynapseXen/unknown/c7da946c13cc0099.lua` | script error | 0 | 0 |

A finished run only means the loaded chunk returned. It does not mean a dump
was produced, nor that any source was recovered. Most failures were missing
or incompatible environment functions. This prototype **does not meet** the
six-obfuscator recovery goal, and is not a replacement for the existing bot
engine. The actual Lune backend remains untested.
