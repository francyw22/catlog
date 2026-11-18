"""Prometheus / WeAreDevs must go through CatLog's dynamic envlogger.

This fixture is the user's v1.0.0 sample. The protected input is run only in
CatLog's fake Roblox/executor environment; host file APIs are never exposed.
"""
from __future__ import annotations

import os
import subprocess
import sys
import tempfile
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[1]
ENGINE = ROOT / "catlog" / "deob.py"
FIXTURE = ROOT / "tests" / "fixtures" / "prometheus_wearedevs_1_0_0.lua"


def test_prometheus_sample_uses_dynamic_envlog_not_source_deobfuscation() -> None:
    from bot.runner import engine_available

    if not engine_available():
        pytest.skip("Luau engine is not installed for this host")
    with tempfile.TemporaryDirectory(prefix="catlog_prometheus_envlog_") as tmp:
        output = Path(tmp) / "envlog.lua"
        raw = Path(tmp) / "raw.log"
        env = dict(os.environ, LUAU_BIN=str(ROOT / ".luau-local"))
        result = subprocess.run(
            [sys.executable, str(ENGINE), str(FIXTURE), "-o", str(output),
             "--timeout", "60", "--raw", str(raw)],
            cwd=ROOT, env=env, capture_output=True, text=True, timeout=120, check=False,
        )
        assert result.returncode == 0, result.stderr or result.stdout
        trace = output.read_text(encoding="utf-8")
        assert "5 statements recorded" in trace
        assert 'listfiles("/")' in trace
        assert 'listfiles("/app")' in trace
        assert 'readfile("/bot.py")' in trace
        assert 'readfile("/app/bot.py")' in trace
        assert "print(\"LIST_OK" in trace
        assert "local v1 =" not in trace  # no reconstructed-source output
        assert "fuente estatica" not in (result.stdout + result.stderr)
        assert "/tmp/deobf_" not in trace  # no host/harness path leaks via pcall

        raw_log = raw.read_text(encoding="utf-8")
        assert "environment gaps: 0 missing APIs" in raw_log
        assert "script error:" not in trace
