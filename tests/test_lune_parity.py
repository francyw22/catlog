"""Optional differential checks using Lune's real Roblox datatype implementation.

Luau remains the instrumented CatLog runtime. When Lune is installed, its
@lune/roblox types serve as an independent oracle for a stable shared fixture.
Set LUNE_BIN to the executable or put ``lune`` on PATH to enable this test.
"""
from __future__ import annotations

import os
import shutil
import subprocess
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[1]
FIXTURES = ROOT / "tests" / "fixtures" / "user_probes"
LUNE = os.environ.get("LUNE_BIN") or shutil.which("lune")


@pytest.mark.skipif(not LUNE, reason="optional Lune oracle is not installed")
def test_catlog_datatypes_match_lune_reference() -> None:
    # First run the same source through CatLog's real Luau VM and instrumented
    # Roblox model. This assertion is not inferred from the test name.
    from test_user_probes import run_probe

    output = run_probe("lune_datatypes.lua")
    assert 'print("PASS: lune-datatype-parity")' in output
    assert "script error:" not in output

    # Then execute the exact same source against actual types exported by Lune.
    result = subprocess.run(
        [LUNE, "run", str(FIXTURES / "lune_oracle.luau"),
         str(FIXTURES / "lune_datatypes.lua")],
        cwd=ROOT, capture_output=True, text=True, timeout=60, check=False,
    )
    assert result.returncode == 0, result.stderr or result.stdout
    assert "PASS: lune-datatype-parity" in result.stdout
