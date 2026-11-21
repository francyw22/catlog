# Roblox Studio sources and API metadata research

Research cutoff: 2026-11-18 UTC. This does not certify that any public source
represents the latest Studio code or that it is licensed for redistribution.

## What was verified

- The official [Luau repository](https://github.com/luau-lang/luau) is MIT
  licensed. It supplies a Luau implementation, not the complete Studio engine
  or cloud services.
- [Roblox Creator Docs](https://github.com/Roblox/creator-docs) are published
  under CC BY 4.0. They describe APIs and behaviour, not the complete engine.
- The unofficial [Roblox Client Tracker](https://github.com/MaximumADHD/Roblox-Client-Tracker)
  describes its API metadata as extracted from public Studio builds using
  Studio's `-API` and `-FullAPI` options. We downloaded and compared its
  published files; **we did not run Studio or extract these files ourselves**.
  The tracker is not Roblox's official source and its repository does not
  declare a license. No newer dataset was added to this repository.
- The user-suggested [SSMG64/ROBLOX](https://github.com/SSMG64/ROBLOX)
  identifies its source as a modified 2016 leak. As inspected at commit
  `43dedad0f821b9a1516bc253db10c4dc98285d51`, its README says its Android
  client does not currently compile successfully. Its CMake configuration
  requires a separate `CONTRIB_PATH`, STL include configuration, and older
  dependencies. GitHub reports a repository size of about 1.8 GB. We inspected
  the README, root CMake file and declared `Unlicense`; we did not download,
  build or run the engine. The repository's license file does not by itself
  verify the uploader's authority to grant rights to the original code.
- A [2025 social media claim](https://x.com/SonicLeaks/status/1969480320824328675)
  alleges additional leaked material. These claims do not independently verify
  authenticity, completeness, rights, or the newest available Studio source.
  No leaked Studio engine code was downloaded or integrated. A 2016 client
  cannot by itself supply the current Roblox cloud backend; official
  [DataStore documentation](https://github.com/Roblox/creator-docs/blob/main/content/en-us/cloud-services/data-stores/index.md)
  describes Open Cloud as the supported external access path for authorized data.

## Reproducible API comparison

The newest tracker commit before the cutoff was
[`4f0309a13265353b6f60979162b44160c7cff303`](https://github.com/MaximumADHD/Roblox-Client-Tracker/tree/4f0309a13265353b6f60979162b44160c7cff303),
dated 2026-11-17, and identifies Studio build `0.748.0.7481526`, version GUID
`version-8d7a1009c17e4ff8`. This is the tracker's observation, not a guarantee
that it covers every Studio channel or a newer release.

The pre-existing Aspect API metadata is SHA-256
`88de6ce88153b2c7d226d7c2d22752e6e04d266c28b36809d9d61bf8256cf6bd`.
Compared with the tracker's pinned **normal API dump** (Git blob
`11d6cf7a458c5b8b79389e5bd4799e3ea26b8b9e`, SHA-256
`b688b9894bfa81429cd48005ae300218e4d44cbe7f78eae1980ac0643c500d7c`):

| Metadata | Aspect snapshot | Pinned normal dump |
|---|---:|---:|
| Classes | 887 | 955 |
| Directly declared members | 7,402 | 8,183 |
| Enums | 596 | 664 |

On the comparison's key of class, member type and member name, 74 classes and
866 members were added, six classes and 85 members removed, and 338 common
members had changes in selected signature, tag, security or thread-safety
metadata. Those figures do **not** account for inherited member counts or
implement runtime behavior.

The pinned **full API dump** (Git blob
`4489b9586ad89d8456692d77579101d320bcfd52`, SHA-256
`3b0dfa77f5a7a018bce923d47bf03e89950b7175ef1180bad96397aa31ff0e4d`)
contains 960 classes, 8,927 directly declared members and 664 enums. The full
and normal files expose different metadata, so their differences are not all
version changes. Hidden or privileged members are **not** automatically usable.

The tool `tools/compare_studio_api.py` compares two supplied JSON files without
network access or script execution. For example, with a locally supplied dump:

```bash
python3 tools/compare_studio_api.py aspect_envlogger/core/io/apidump.json /path/to/API-Dump.json > comparison.json
```

The JSON is limited to 32 MiB per file and the tool reports metadata changes
only. It does not update Aspect, bypass security, recover proprietary code,
execute Roblox services, or provide native physics. The quarantined Aspect
snapshot remains disconnected from the bot pending the security work described
in `README.md`.
