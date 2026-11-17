"""CatLog job runner: one subprocess, one validated argument vector.

The only process this bot ever starts is ``catlog/deob.py`` with an argument
list built here. No shell, no string interpolation into a command line, no
user-controlled path.
"""
from __future__ import annotations

import asyncio
import os
import shutil
import sys
import tempfile
from dataclasses import dataclass
from pathlib import Path

HERE = Path(__file__).resolve().parent
ENGINE = HERE.parent / "catlog" / "deob.py"


class EngineMissing(RuntimeError):
    """The engine is not where it should be (a deployment mistake, not a user error)."""


@dataclass
class JobResult:
    ok: bool
    status: str
    output: bytes | None
    output_name: str
    recovered: list[tuple[str, bytes]]
    seconds: float


def _engine_cmd(input_path: Path, output_path: Path, timeout: int, recover: bool) -> list[str]:
    if not ENGINE.is_file():
        raise EngineMissing(f"engine not found at {ENGINE}")
    cmd = [sys.executable, str(ENGINE), str(input_path), "-o", str(output_path),
           "--timeout", str(timeout)]
    if recover:
        cmd.append("--recover")
    return cmd


def _read_recovered(workdir: Path) -> list[tuple[str, bytes]]:
    folder = workdir / "recovered"
    if not folder.is_dir():
        return []
    out = []
    for path in sorted(folder.iterdir()):
        if path.is_file() and path.suffix in (".bin", ".lua", ".txt"):
            out.append((path.name, path.read_bytes()))
    return out


async def run_job(source: bytes, *, timeout: int = 180, recover: bool = True,
                  max_output: int = 8 * 1024 * 1024, name: str = "input.lua") -> JobResult:
    """Run CatLog on ``source`` inside a throwaway directory.

    The directory is removed **before** this function returns. That matters:
    a ``finally`` that deletes while the result is still an open file would
    close the bytes under ``discord.File`` and the upload would fail. So the
    bytes are read into memory first, then the directory dies.
    """
    import time

    started = time.monotonic()
    workdir = Path(tempfile.mkdtemp(prefix="catlog_job_"))
    try:
        safe_name = _safe_name(name)
        input_path = workdir / safe_name
        input_path.write_bytes(source)
        output_path = workdir / "result.lua"
        cmd = _engine_cmd(input_path, output_path, timeout, recover)
        env = dict(os.environ)
        env.pop("DISCORD_TOKEN", None)          # never hand the token to a child
        proc = await asyncio.create_subprocess_exec(
            *cmd, cwd=str(workdir), env=env,
            stdout=asyncio.subprocess.PIPE, stderr=asyncio.subprocess.PIPE,
            limit=1 << 20)
        try:
            out, err = await asyncio.wait_for(proc.communicate(), timeout=timeout + 30)
        except asyncio.TimeoutError:
            proc.kill()
            await proc.wait()
            return JobResult(False, "the engine ran out of time", None, "", [],
                             time.monotonic() - started)
        status = _status_line(out.decode("utf-8", "replace")) or \
            err.decode("utf-8", "replace")[-300:].strip()
        if not output_path.is_file():
            return JobResult(False, status or "the engine produced no output", None, "", [],
                             time.monotonic() - started)
        data = output_path.read_bytes()
        if len(data) > max_output:
            return JobResult(False,
                             f"output is larger than the {max_output // (1024 * 1024)} MB limit",
                             None, "", [], time.monotonic() - started)
        payload = data                        # in memory from here on
        recovered = _read_recovered(workdir)  # also in memory
        return JobResult(True, status or "finished", payload, "catlog_result.lua",
                         recovered, time.monotonic() - started)
    finally:
        shutil.rmtree(workdir, ignore_errors=True)


def _safe_name(name: str) -> str:
    """A fixed, harmless filename for the input.

    The attachment name is never used as a path: only its extension survives,
    and only if the extension is one we already allow. ``"; rm -rf ~"`` becomes
    ``input.lua``, so the worst a hostile name can do is nothing.
    """
    suffix = Path(name).suffix.lower() if name else ""
    return "input" + (suffix if suffix in {".lua", ".luau", ".txt", ".zip"} else ".lua")


def _status_line(text: str) -> str:
    for line in text.splitlines():
        if line.startswith("-- run status:"):
            return line.split(":", 1)[1].strip()
    return ""


def engine_available() -> bool:
    """Engine present **and** runnable: the Luau binaries are part of the engine."""
    if not ENGINE.is_file():
        return False
    sys.path.insert(0, str(HERE.parent / "catlog"))
    try:
        from binpath import tool                     # noqa: PLC0415
    except Exception:                                # noqa: BLE001
        return True                                  # let the engine report the real error
    return all(os.path.isfile(tool(n)) for n in ("luau", "luau-compile"))
