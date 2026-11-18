"""Regression tests for the Roblox API probes pasted into the conversation.

The fixtures are kept as independent Lua files so a failure names the API area;
we never rewrite an observed detector's verdict to force a pass.
"""
from __future__ import annotations

import os
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
FIXTURES = ROOT / "tests" / "fixtures" / "user_probes"
ENGINE = ROOT / "catlog" / "deob.py"
BIN = ROOT / ".luau-local"


def run_probe(name: str) -> str:
    if not (BIN / "luau").is_file():
        raise RuntimeError("build Luau first: scripts/build_luau.sh")
    with tempfile.TemporaryDirectory(prefix="catlog_user_probe_") as tmp:
        output = Path(tmp) / "result.lua"
        env = dict(os.environ, LUAU_BIN=str(BIN))
        subprocess.run(
            [sys.executable, str(ENGINE), str(FIXTURES / name), "-o", str(output), "--timeout", "60"],
            cwd=ROOT, env=env, check=True, capture_output=True, text=True, timeout=90,
        )
        return output.read_text(encoding="utf-8", errors="replace")


def test_values_and_unknown_member_semantics():
    text = run_probe("values_and_members.lua")
    assert 'print("PASS: values-and-members")' in text
    assert "script error:" not in text


def test_visual_properties_and_ik_constraints():
    text = run_probe("visuals_and_constraints.lua")
    assert 'print("PASS: visuals-and-constraints")' in text
    assert "script error:" not in text


def test_spatial_filter_and_shape_queries():
    text = run_probe("spatial_queries.lua")
    assert 'print("PASS: spatial-queries")' in text
    assert "script error:" not in text


def test_terrain_voxel_and_region_apis():
    text = run_probe("terrain.lua")
    assert 'print("PASS: terrain")' in text
    assert "script error:" not in text


def test_typed_property_errors_are_not_silently_accepted():
    text = run_probe("typed_properties.lua")
    assert 'print("PASS: typed-properties")' in text
    assert "script error:" not in text


def test_datatype_constructor_fields_and_comparisons():
    text = run_probe("datatypes.lua")
    assert 'print("PASS: datatypes")' in text
    assert "script error:" not in text


def test_instance_lifecycle():
    text = run_probe("instance_lifecycle.lua")
    assert 'print("PASS: instance-lifecycle")' in text
    assert "script error:" not in text


def test_combined_uploaded_roblox_probes():
    """Every probe must match its measured expected result.

    DTC is a positive detection label in this input, so those seven expected
    hits are passing assertions, not suite failures or a reason to spoof the
    runtime's output.
    """
    import re

    text = run_probe("roblox_combined_tests.lua")
    assert '"Total tests: 15"' in text
    assert '"Failed (ERROR): 0"' in text
    assert '"PASS (including UD): 8"' in text
    assert '"DTC: 7"' in text
    assert '"Debug API checks"' not in text
    assert "warn(\"[ERROR]" not in text

    passed = set(re.findall(r'"PASS: ([^\"]+)"', text))
    detected = set(re.findall(r'"DTC: ([A-Za-z][^\"]+)"', text))
    failed = set(re.findall(r'"FAILED: ([^\"]+)"', text))
    assert passed == {
        "Folder lifecycle (PASS)",
        "Players:GetPlayers iteration (PASS)",
        "Global environment check (UD)",
        "Terrain voxel channel comparison (UD)",
        "Terrain SolidOccupancy comparison (UD)",
        "Roblox datatype constructors (PASS)",
        "GetPartsInPart and Shapecast (UD)",
        "GetPartBoundsInBox versus GetPartsInPart (UD)",
    }
    assert detected == {
        "NextGenerationReplicationAlias",
        "TouchControlsEnabled property",
        "PreferredTransparency property",
        "Terrain CopyRegion and WaterReflectance",
        "Terrain voxel read/write and WorldToCell",
        "IKControl and related instances",
        "Atmosphere, Clouds, Beam, buffer and GUID",
    }
    assert not failed
