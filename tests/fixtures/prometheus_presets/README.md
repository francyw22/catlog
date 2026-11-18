# Prometheus envlog fixtures

`source.lua` is intentionally benign: it prints `ENVLOG_OK`, a constant and a
label. The six generated files in `obfuscated/` were produced by the official
Prometheus CLI at the upstream commit and with the LuaJIT version recorded in
`manifest.json`. The seed is fixed for reproducibility.

The upstream preset table contains four advertised presets (`Minify`, `Weak`,
`Medium`, `Strong`) and two internal/test presets (`Cff`, `Vmify`). All six are
included so CatLog exercises the full upstream table, not just the presets
shown in the web playground. The artifacts are run dynamically by CatLog in
its fake environment; tests check for the observed `print(...)` operation and
zero missing APIs. They are fixtures, not recovered source or a static
Prometheus deobfuscator.

Upstream source: https://github.com/prometheus-lua/Prometheus

Based on Prometheus by Elias Oelschner, https://github.com/prometheus-lua/Prometheus
