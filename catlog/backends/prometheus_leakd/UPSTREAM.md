# Upstream provenance

This directory vendors the MIT-licensed Prometheus deobfuscator by LeakD:

- Repository: https://github.com/prostone4/Prometheus-Deobfuscator
- Pinned upstream commit: `c07ee55e8c7a5c3b2498ff6ead6e8d85c40b6ff4`
- License and copyright notice: `LICENSE` (Copyright (c) 2026 LeakD)
- Runtime requirement: Node.js 18 or newer; no npm packages are required.

CatLog invokes the parser/deobfuscation pipeline as a static backend. The
protected input is not executed. The backend may emit a readable reconstruction
with renamed locals and normalized formatting; that is not claimed to be the
byte-for-byte original authoring source.
