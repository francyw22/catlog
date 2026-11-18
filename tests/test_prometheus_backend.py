"""Static regression for the attached WeAreDevs Prometheus v1.0.0 sample.

The protected input is parsed and deobfuscated; neither it nor the recovered
output is executed by this test (the sample probes executor file APIs).
"""
from __future__ import annotations

import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[1]
ENGINE = ROOT / "catlog" / "deob.py"
FIXTURE = ROOT / "tests" / "fixtures" / "prometheus_wearedevs_1_0_0.lua"


@pytest.mark.skipif(not shutil.which("node"), reason="Node.js is required for the bundled Prometheus backend")
def test_wearedevs_prometheus_is_dumped_by_default() -> None:
    luau_dir = ROOT / ".luau-local"
    env = dict(os.environ, LUAU_BIN=str(luau_dir))
    with tempfile.TemporaryDirectory(prefix="catlog_prometheus_test_") as tmp:
        output = Path(tmp) / "recovered.lua"
        result = subprocess.run(
            [sys.executable, str(ENGINE), str(FIXTURE), "-o", str(output), "--timeout", "60"],
            cwd=ROOT, env=env, capture_output=True, text=True, timeout=120, check=False,
        )
        assert result.returncode == 0, result.stderr or result.stdout
        assert "fuente estatica (prometheus)" in result.stdout + result.stderr
        source = output.read_text(encoding="utf-8")
        # Distinct recovered logic from the sample, not a CatLog banner or mock trace.
        assert 'local v1 = { "/", "/app" }' in source
        assert 'local v2 = { "/bot.py", "/app/bot.py" }' in source
        assert "listfiles" in source and "readfile" in source
        assert "Logged with Catmio" not in source
        assert "statements recorded" not in source

        compiler = luau_dir / "luau-compile"
        if compiler.is_file():
            check = subprocess.run([str(compiler), str(output)], capture_output=True, timeout=60)
            assert check.returncode == 0, check.stderr.decode("utf-8", "replace")
