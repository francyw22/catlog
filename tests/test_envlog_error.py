from __future__ import annotations

import sys
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "catlog"))

import engine  # noqa: E402


def test_missing_envlog_block_writes_short_error_comment(tmp_path):
    output = tmp_path / "result.lua"
    args = SimpleNamespace(obfuscator=None, allow_external=False, studio=False, raw=None)

    class FailedLoggerRunner:
        def __init__(self, job):
            self.finished = False

        def run(self, source, cfg):
            return None, "raw harness diagnostics must not be copied into the dump"

        def finish(self):
            self.finished = True

    with (
        patch.object(engine, "static_source", return_value=(None, "no static backend")),
        patch.object(engine.harness, "load_p2d_cache", return_value=None),
        patch.object(engine.harness, "base_cfg", return_value={}),
        patch.object(engine.harness, "user_cfg", return_value={}),
        patch.object(engine.harness, "save_raw"),
        patch.object(engine.harness, "Runner", FailedLoggerRunner),
    ):
        result = engine._deobfuscate("input.lua", "print('hello')", str(output), args)

    assert result == str(output)
    assert output.read_text(encoding="utf-8") == (
        "-- [ERROR] Stopped due to: Environment logger did not return a complete trace.\n"
    )
    assert "raw harness diagnostics" not in output.read_text(encoding="utf-8")
