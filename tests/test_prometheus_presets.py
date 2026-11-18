"""The upstream Prometheus presets must execute through CatLog's envlogger."""
from __future__ import annotations

import hashlib
import json
import os
import subprocess
import sys
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[1]
ENGINE = ROOT / "catlog" / "deob.py"
FIXTURES = ROOT / "tests" / "fixtures" / "prometheus_presets"
MANIFEST = json.loads((FIXTURES / "manifest.json").read_text(encoding="utf-8"))


@pytest.mark.parametrize("sample", MANIFEST["samples"], ids=lambda sample: sample["preset"])
def test_upstream_prometheus_preset_produces_dynamic_envlog(sample: dict, tmp_path: Path) -> None:
    source = FIXTURES / sample["path"]
    assert hashlib.sha256(source.read_bytes()).hexdigest() == sample["sha256"]

    output = tmp_path / "envlog.lua"
    raw = tmp_path / "raw.log"
    env = dict(os.environ, LUAU_BIN=str(ROOT / ".luau-local"))
    result = subprocess.run(
        [sys.executable, str(ENGINE), str(source), "-o", str(output),
         "--timeout", "60", "--raw", str(raw)],
        cwd=ROOT, env=env, capture_output=True, text=True, timeout=120, check=False,
    )
    assert result.returncode == 0, result.stderr or result.stdout
    trace = output.read_text(encoding="utf-8")
    assert "1 statements recorded" in trace
    assert MANIFEST["expected_trace"] in trace
    assert "script error:" not in trace

    raw_log = raw.read_text(encoding="utf-8")
    assert "run status: finished" in raw_log
    assert "environment gaps: 0 missing APIs" in raw_log
