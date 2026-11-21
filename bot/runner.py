"""CatLog job runner: known engines, validated argv, and throwaway workdirs.

No shell, no user-built command, and no user-controlled filesystem path.
"""
from __future__ import annotations

import asyncio
import os
import re
import shutil
import sys
import tempfile
from dataclasses import dataclass
from pathlib import Path

import logging

LOG = logging.getLogger("catlog.runner")

HERE = Path(__file__).resolve().parent
ENGINE = HERE.parent / "catlog" / "deob.py"


# Anything that looks like a host detail. A status line is shown to Discord
# users, so a path, a traceback or an errno must never survive into it.
_LEAK = re.compile(r"(Traceback|File \"|/home/|/usr/|/tmp/|/root/|\\|Errno|"
                   r"[A-Za-z]:\\\\|<module>|line \d+, in )")


def redact(text: str, *, limit: int = 160) -> str:
    """A status line safe to publish: no paths, no tracebacks, no errno soup."""
    first = next((ln.strip() for ln in (text or "").splitlines() if ln.strip()), "")
    first = re.sub(r"^\[\*\]\s*", "", first)        # the engine's own marker
    if not first or _LEAK.search(first):
        return ""
    return first[:limit]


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


def _read_recovered(workdir: Path, max_bytes: int) -> list[tuple[str, bytes]]:
    # The engine writes artifacts next to result.lua, in result.recovered/.
    folder = workdir / "result.recovered"
    if not folder.is_dir():
        return []
    out = []
    remaining = max_bytes
    # Prefer candidate source files over raw binary fragments and the index.
    paths = sorted(folder.iterdir(), key=lambda p: (p.suffix != ".lua", p.name))
    for path in paths:
        if (len(out) >= 9 or path.is_symlink() or not path.is_file()
                or path.suffix not in (".bin", ".lua", ".txt")):
            continue
        size = path.stat().st_size
        if size > remaining:
            continue
        data = path.read_bytes()
        remaining -= len(data)
        out.append((path.name, data))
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
            limit=1 << 20, start_new_session=True)
        try:
            out, err = await asyncio.wait_for(proc.communicate(), timeout=timeout + 30)
        except (asyncio.TimeoutError, asyncio.CancelledError) as exc:
            try:
                import signal
                os.killpg(proc.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
            await proc.wait()
            if isinstance(exc, asyncio.CancelledError):
                raise
            return JobResult(False, "the engine ran out of time", None, "", [],
                             time.monotonic() - started)
        stdout_text = out.decode("utf-8", "replace")
        stderr_text = err.decode("utf-8", "replace")
        status = redact(_status_line(stdout_text))
        reason = _failure_reason(stderr_text)
        if not status:
            # stderr belongs in the log, never in a Discord embed
            LOG.log(logging.WARNING if proc.returncode else logging.DEBUG,
                    "engine stderr: %s", _redact_for_log(err.decode("utf-8", "replace")))
        if not output_path.is_file():
            if proc.returncode:
                return JobResult(False, reason or "the engine could not complete the run",
                                 None, "", [], time.monotonic() - started)
        data = output_path.read_bytes() if output_path.is_file() else b""
        # A crashed runtime is no longer an empty result: the engine mirrors
        # events to disk as they happen and writes whatever survived, so a
        # partial trace is delivered here instead of a bare failure.
        if proc.returncode and not data.strip():
            return JobResult(False, reason or "the engine could not complete the run",
                             None, "", [], time.monotonic() - started)
        if len(data) > max_output:
            return JobResult(False,
                             f"output is larger than the {max_output // (1024 * 1024)} MB limit",
                             None, "", [], time.monotonic() - started)
        payload = data                        # in memory from here on
        recovered = _read_recovered(workdir, max_output)  # also in memory
        if not payload.strip() or re.fullmatch(rb'(?:\s*--[^\n]*(?:\n|$))+\s*', payload):
            # Comment-only diagnostic output is not executable code or a
            # successful dump. Retain any recovered payload metadata.
            return JobResult(False,
                             reason or "no executable script code was observed; no dump produced",
                             None, "", recovered, time.monotonic() - started)
        if reason:
            return JobResult(False, reason, payload, "catlog_partial.lua",
                             recovered, time.monotonic() - started)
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


def _redact_for_log(text: str) -> str:
    """Keep the shape of an error for debugging, drop every absolute path."""
    text = re.sub(r"(/[\w.\-]+){2,}", "<path>", text or "")
    return text.strip()[-400:]


def _failure_reason(stderr: str) -> str:
    """Publish only known runtime diagnostics, never arbitrary script or host text."""
    lines = [line[4:].strip() for line in stderr.splitlines() if line.startswith("[*] ")]
    for line in lines:
        if line.startswith("run status: script error:"):
            detail = line.split("script error:", 1)[1]
            types = r"(?:nil|number|string|boolean|table|function|thread|userdata|vector)"
            patterns = (
                rf"attempt to compare {types} (?:<|<=|with) {types}",
                rf"attempt to (?:index|call|perform arithmetic on|concatenate|get length of) (?:a )?{types} value",
                rf"attempt to (?:add|subtract|multiply|divide|compare|concatenate) {types} and {types}",
                rf"invalid argument #\d+ to '[A-Za-z_][A-Za-z0-9_]*' \({types} expected, got {types}\)",
            )
            for pattern in patterns:
                match = re.search(pattern, detail, re.IGNORECASE)
                if match:
                    return "script error: " + match.group(0).lower()
            return "script raised an error; its details are unavailable or unsafe to display"
        if line == "run status: script compilation failed":
            return "script compilation failed"
        if line.startswith("run status: stopped in an endless loop"):
            return "script stopped in an endless loop; trace is incomplete"
        if line.startswith("run status: aborted:"):
            detail = line.split("aborted:", 1)[1].strip()
            known = {
                "a stopped loop kept running (its error was caught by the script)":
                    "a stopped loop continued after its error was caught",
                "statement limit reached": "the trace statement limit was reached",
                "time budget exhausted": "the execution time budget was exhausted",
                "endless loop in the script's own code (no environment access)":
                    "the script appears to be stuck in a loop",
                "constant decode took too long": "constant decoding exceeded its time limit",
            }
            return known.get(detail, "execution exceeded a tracing limit; trace is incomplete")
        if line.startswith("run status: aborted: the runtime died during the run"):
            return "the runtime crashed mid-run; the trace recovered so far is attached"
        if line.startswith("run status: the obfuscator anti-tamper triggered"):
            return "the script's anti-tamper check stopped execution"
        if line == "isolated Lune runner setup failed; check namespaces and mounts":
            return line
        if line == "environment logger timed out before completing the trace":
            return line
        if line == "environment logger did not return a complete trace":
            return line
    return ""


def _status_line(text: str) -> str:
    """The engine prints `[*] <status>` on stderr: take the status, not the marker."""
    for line in text.splitlines():
        if line.startswith("[*] "):
            return line[4:].strip()
    return ""


def engine_problem() -> str | None:
    """Why `.l` would fail right now, in words a user can act on — or None.

    The architecture is part of the check: an x86-64 binary committed by mistake
    on an aarch64 host looks present, is executable, and dies with
    "Exec format error" the moment it runs.
    """
    if not ENGINE.is_file():
        return "the engine is not installed on this host"
    sys.path.insert(0, str(HERE.parent / "catlog"))
    try:
        import lune_setup
        issues = lune_setup.problems()
        return issues[0] if issues else None
    except Exception:  # The engine reports a sanitized deployment error at execution.
        return "the Lune runtime preflight failed"


def engine_available() -> bool:
    """Engine and Lune isolation prerequisites are available."""
    return engine_problem() is None
