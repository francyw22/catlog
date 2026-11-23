"""CatLog job runner: the CatLog engine, validated argv, throwaway workdirs.

No shell, no user-built command, and no user-controlled filesystem path.

The engine is CatLog (`catlog/catlog.luau`, the environment logger): it
runs the input once inside a mocked Roblox/executor environment and writes
observed behaviour as readable Luau.
It is executed with Lune, directly (never through a shell), inside a private
directory that is deleted before this function returns.
"""
from __future__ import annotations

import asyncio
import os
import re
import shutil
import signal
import sys
import tempfile
from dataclasses import dataclass
from pathlib import Path

import logging

LOG = logging.getLogger("catlog.runner")

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
ENGINE = ROOT / "catlog" / "catlog.luau"
APIDUMP = ROOT / "catlog" / "core" / "io" / "apidump.json"
LUNE = ROOT / ".lune" / "bin" / "lune"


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


def _lune_bin() -> Path:
    return Path(os.environ.get("LUNE_BIN", str(LUNE)))


def _apply_limits(cpu_cap: int):
    """preexec_fn: hard resource limits for the engine and everything it spawns.

    Runs between fork and exec in the child, so only async-signal-safe usage
    belongs here. The address-space cap bounds memory for runaway expansions,
    the CPU cap kills busy loops the wall-clock timeout would only catch later,
    and the file-size cap bounds anything the process writes.

    RLIMIT_AS and RLIMIT_NPROC are skipped on Android (Termux): Bionic's
    allocator reserves address space the cap cannot foresee, and each app uid
    sees only its own processes. The memory budget is carried by the CPU cap,
    the file-size cap and the wall-clock timeout there.
    """
    android = Path('/system/bin/sh').is_file()
    def apply():
        import resource
        if not android:
            resource.setrlimit(resource.RLIMIT_AS, (1024 ** 3, 1024 ** 3))
        resource.setrlimit(resource.RLIMIT_CPU, (cpu_cap, cpu_cap))
        resource.setrlimit(resource.RLIMIT_FSIZE, (20 * 1024 ** 2, 20 * 1024 ** 2))
        if not android:
            resource.setrlimit(resource.RLIMIT_NPROC, (64, 64))
    apply.__wrapped_android__ = android
    return apply


# The engine writes its result inside the job directory, under a name we chose.
JOB_OUTPUT = "result.lua"
# The engine's own diagnostic files, inside the job directory. They are read
# (bounded) and attached only when nothing else survived the run.
_DIAGNOSTICS = ("core/misc/CRASH.txt", "core/misc/debug_load_err.txt")


def _engine_cmd(input_name: str, output_path: Path, timeout: int) -> list[str]:
    """argv for one CatLog job. The input name is one we chose, never the upload's."""
    if not _lune_bin().is_file():
        raise EngineMissing(f"Lune is not installed at {_lune_bin()}")
    if not ENGINE.is_file() or not APIDUMP.is_file():
        raise EngineMissing("the CatLog engine is missing from this checkout")
    return [str(_lune_bin()), "run", str(ENGINE),
            input_name, str(output_path)]


# Comment-only diagnostic output is not executable code either. Long bracket
# comments (`--[[ ... ]]`) are banner text; the real trace carries statements.
# The line-comment pattern must not swallow a `--[[` long bracket: a
# single-line file that starts with one would otherwise be classified as one
# giant comment even though real code follows the closing `]]`.
_COMMENT_ONLY = (re.compile(rb'(?:\s*--(?!\[(?:=*)\[)[^\n]*(?:\n|$))+\s*'),
                 re.compile(rb'\s*--\[(?:=*)\[.*\](?:=*)\]\s*', re.DOTALL))


def payload_has_code(payload: bytes) -> bool:
    """True when the dump holds executable code, not only comments or banners.

    A failed load leaves the banner (a long-bracket comment) and the odd
    `terminated` note — all comments, none of it code.
    """
    if not payload.strip():
        return False
    return not any(p.fullmatch(payload) for p in _COMMENT_ONLY)


def _read_recovered(workdir: Path, max_bytes: int) -> list[tuple[str, bytes]]:
    """Diagnostic artifacts the engine wrote next to its result, bounded."""
    out: list[tuple[str, bytes]] = []
    remaining = max_bytes
    for rel in _DIAGNOSTICS:
        path = workdir / rel
        if path.is_symlink() or not path.is_file():
            continue
        try:
            size = path.stat().st_size
            if size > remaining or size == 0:
                continue
            data = path.read_bytes()
        except OSError:
            continue
        remaining -= len(data)
        out.append((path.name, data))
    return out


async def run_job(source: bytes, *, timeout: int = 180,
                  max_output: int = 8 * 1024 * 1024, name: str = "input.lua") -> JobResult:
    """Run the CatLog engine on ``source`` inside a throwaway directory.

    The directory is removed **before** this function returns. That matters:
    a ``finally`` that deletes while the result is still an open file would
    close the bytes under ``discord.File`` and the upload would fail. So the
    bytes are read into memory first, then the directory dies.

    The engine resolves ``core/io/apidump.json`` relative to the process cwd,
    so the job directory gets a ``core/`` tree (a read-only symlink to
    the checkout's API dump) and the command runs with ``cwd=workdir``: the
    throwaway directory is the engine's whole filesystem view.
    """
    import time

    started = time.monotonic()
    workdir = Path(tempfile.mkdtemp(prefix="catlog_job_"))
    try:
        safe_name = _safe_name(name)
        input_path = workdir / safe_name
        input_path.write_bytes(source)
        output_path = workdir / JOB_OUTPUT
        cmd = _engine_cmd(safe_name, output_path, timeout)
        # The engine resolves "core/io/apidump.json" relative to the process
        # cwd, so the job directory gets the CatLog tree: a read-only symlink
        # to the checkout's API dump, and a scratch dir for its diagnostics.
        apidump_link = workdir / "core" / "io" / "apidump.json"
        apidump_link.parent.mkdir(parents=True, exist_ok=True)
        apidump_link.symlink_to(APIDUMP)
        (workdir / "core" / "misc").mkdir(parents=True, exist_ok=True)
        # PATH is inherited (not secret, and Termux lives at /data/data/...),
        # everything else is dropped: no tokens, proxies or home paths leak in.
        # LUNE_LUAU_JIT=0 disables Luau's native codegen: `lune run` turns it
        # on by default, and on some aarch64 hosts (Termux among them) the
        # generated code traps with SIGTRAP mid-run — silently, since a
        # native brk produces no stderr. The interpreter is plenty for the
        # engine's static analysis, so we always decide, never inherit.
        env = {"PATH": os.environ.get("PATH", "/usr/bin:/bin"),
               "LUNE_LUAU_JIT": "0"}
        proc = await asyncio.create_subprocess_exec(
            *cmd, cwd=str(workdir), env=env,
            stdout=asyncio.subprocess.PIPE, stderr=asyncio.subprocess.PIPE,
            limit=1 << 20, start_new_session=True,
            preexec_fn=_apply_limits(timeout + 2))
        try:
            out, err = await asyncio.wait_for(proc.communicate(), timeout=timeout + 30)
        except (asyncio.TimeoutError, asyncio.CancelledError) as exc:
            try:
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
        status = redact(_status_line(stdout_text + "\n" + stderr_text))
        reason = _failure_reason(stdout_text, stderr_text)
        data = output_path.read_bytes() if output_path.is_file() else b""
        if proc.returncode:
            return JobResult(False,
                             reason or status or "the engine could not complete the run",
                             None, "", [], time.monotonic() - started)
        # A script that never compiled is not a dump. The dump is the
        # script's own source now, so the load failure is detected from
        # the engine's stdout (`CRASH IN LOADSTR: ...`), not from the file.
        if "CRASH IN LOADSTR" in stdout_text:
            return JobResult(False, "script compilation failed", None, "", [],
                             time.monotonic() - started)
        # A coroutine that raised inside the sandbox is a script error the
        # script did not catch; the source alone would hide that failure.
        if "COROUTINE ERROR:" in stdout_text and reason:
            return JobResult(False, reason, None, "", _read_recovered(workdir, max_output),
                             time.monotonic() - started)
        if len(data) > max_output:
            return JobResult(False,
                             f"output is larger than the {max_output // (1024 * 1024)} MB limit",
                             None, "", [], time.monotonic() - started)
        payload = data                        # in memory from here on
        recovered = _read_recovered(workdir, max_output)
        if not payload_has_code(payload):
            return JobResult(False,
                             reason or "no executable script code was observed; no dump produced",
                             None, "", recovered, time.monotonic() - started)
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


def _classify_script_error(detail: str) -> str:
    """Known runtime-error shapes only; anything else stays generic."""
    detail = re.sub(r'^Script:\d+:\s*|\[string[^\]]*\]:\d+:\s*', '', detail)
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


def _failure_reason(stdout: str, stderr: str = "") -> str:
    """Publish only known runtime diagnostics, never arbitrary script or host text."""
    text = stdout + "\n" + stderr
    for line in text.splitlines():
        line = line.strip()
        # CatLog's own runtime diagnostics: a coroutine that raised inside the
        # sandbox. The line carries the script's error; only known runtime
        # shapes are published.
        if line.startswith("COROUTINE ERROR:"):
            detail = line[len("COROUTINE ERROR:"):].strip()
            detail = re.sub(r'^runtime error:\s*\[string[^\]]*\]:\d+:\s*', '', detail)
            return _classify_script_error(detail)
        if line.startswith("[*] run status: script error:"):
            return _classify_script_error(line.split("script error:", 1)[1])
        if line == "[*] run status: script compilation failed":
            return "script compilation failed"
        if line.startswith("[*] run status: stopped in an endless loop"):
            return "script stopped in an endless loop; trace is incomplete"
        if line.startswith("[*] run status: aborted:"):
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
        if line.startswith("[*] run status: aborted: the runtime died during the run"):
            return "the runtime crashed mid-run; the trace recovered so far is attached"
        if line.startswith("[*] run status: the obfuscator anti-tamper triggered"):
            return "the script's anti-tamper check stopped execution"
        if line.startswith("[*] timed out after"):
            return "the engine stopped tracing after its time budget"
    return ""


def _status_line(text: str) -> str:
    """The engine prints `[*] <status>`: take the status, not the marker."""
    for line in text.splitlines():
        if line.startswith("[*] "):
            return line[4:].strip()
    # CatLog reports a successful dump with this line on stdout.
    for line in text.splitlines():
        if line.startswith("saved to "):
            return "finished: dump saved"
    return ""


def engine_problem() -> str | None:
    """Why `.l` would fail right now, in words a user can act on — or None.

    The architecture is part of the check: an x86-64 binary committed by mistake
    on an aarch64 host looks present, is executable, and dies with
    "Exec format error" the moment it runs.
    """
    if not _lune_bin().is_file() or not os.access(_lune_bin(), os.X_OK):
        return "Lune is not installed or executable; install it at .lune/bin/lune or set LUNE_BIN"
    sys.path.insert(0, str(HERE.parent / "catlog"))
    try:
        import binpath
        arch = binpath.arch_problem(str(_lune_bin()))
        if arch:
            return "Lune is " + arch
        import lune_setup
        issues = lune_setup.problems()
        return issues[0] if issues else None
    except Exception:  # The engine reports a sanitized deployment error at execution.
        return "the Lune runtime preflight failed"


def engine_available() -> bool:
    """Engine and Lune isolation prerequisites are available."""
    return engine_problem() is None
