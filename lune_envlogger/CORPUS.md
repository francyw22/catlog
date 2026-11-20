# Portable corpus smoke test

One sample from each family below was fetched from
[terrorlua/obfuscator-samples](https://github.com/terrorlua/obfuscator-samples)
at repository commit `6fe426e556401fe204e704f3d424f0cdc90232dc`. Samples are
not copied into this repository. This was a **Luau CLI portable-core test**, not
a Lune test, using an 8-second process timeout, a basic Luau vector adapter,
and no Lune datatype library. The logger executed one path; the corpus does not provide corresponding original
source for these samples. No original-source recovery was verified.

| Sample path | Status | Events | Captured chunks |
|---|---:|---:|---:|
| `77fuscator/0.4.7/6ccb51ff80b8ca2c.lua` | script error | 0 | 0 |
| `Boronide/Default/9ba83fa4ab6b65dc.lua` | network disabled | 1 | 0 |
| `IronBrew2/26d9d1a19aa5aca2.lua` | network disabled | 1 | 0 |
| `LuaObfuscator/ChaoticEvil/6e2085a5e17f667e.lua` | finished | 0 | 0 |
| `MoonSec/V2/f59111719bb6d92c.lua` | network disabled | 1 | 0 |
| `PSU/v4.0A/fd2c0b1848eb0bd8.lua` | network disabled | 1 | 0 |
| `Prometheus/Medium/beddbac3c8653f79.lua` | finished | 1 | 0 |
| `SynapseXen/unknown/c7da946c13cc0099.lua` | script error | 0 | 0 |

A finished run only means the loaded chunk returned. It does not mean a dump
was produced, nor that any source was recovered. Four samples requested network
content, which the mock deliberately blocks; two others failed on missing or
incompatible environment functions. This prototype **does not meet** the
six-obfuscator recovery goal, and is not a replacement for the existing bot
engine.

## Lune 0.11.1 CI run

The same eight pinned and SHA-256-verified samples were also run with the real
Lune driver in disposable, non-root, read-only Docker containers with networking
and Linux capabilities disabled, resource limits, and a 12-second timeout.
[CI run](https://github.com/francyw22/catlog/actions/runs/44602473976).
The result was again two finished and six script errors; the event and chunk
counts match the table above. None captured any chunks or verified original
source. The CI additionally checked for the exact observed event `print("ud")`
and did not find it in any sample; this is not proof about unobserved paths.
The separate Lune integration smoke test passed in CI. A container is defense
in depth, not a guarantee that untrusted code is safe to run on a host.

As a separate portable smoke test, the user-supplied `eunc_v5.txt` reported
177 passes and 899 failures out of 1,076 checks (16.4%). This is the script's
own report for this adapter, not a Roblox conformance certification. The
original file was not added to the repository.

The same unmodified eunc file (SHA-256
`6395e309d2d2708827013d10022fc73c0f7a773a9c90318902752727b7f39f8d`)
was subsequently run with the locally installed official Lune 0.11.1 driver.
After expanding the mock, the script reported **842 passed, 234 failed out of
1,076 (78.3%)**, up from 836 (77.7%) in the preceding run. The driver reported
`finished`, 2,100 events, seven unsupported values, zero callback errors and
zero pending tasks. This is the script's own report, not an
independent Roblox conformance certification. The process ran with a separate
user, mount, PID and network namespace, an isolated temporary root and
resource limits; these mitigations are not a guarantee that untrusted code is
safe. Portable and Lune scores are not directly comparable: the latter includes
the Lune Roblox datatype library and reflection data.
