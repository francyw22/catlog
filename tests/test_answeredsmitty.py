"""Stable regression fixture for a VM wrapper CatLog currently cannot lift.

The assertion protects the important boundary: running to completion with zero
observed statements is not a successful source dump.
"""
from __future__ import annotations

import asyncio
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[1]
FIXTURE = ROOT / "tests" / "fixtures" / "AnsweredSmitty.lua"


def test_answeredsmitty_zero_observations_is_not_a_dump() -> None:
    from bot.runner import engine_available, run_job

    if not engine_available():
        pytest.skip("Luau engine is not installed for this host")
    result = asyncio.run(run_job(FIXTURE.read_bytes(), timeout=180, recover=True,
                                 name=FIXTURE.name))
    assert not result.ok
    assert result.output is None
    assert result.output_name == ""
    assert result.status == "no executable script code was observed; no dump produced"
