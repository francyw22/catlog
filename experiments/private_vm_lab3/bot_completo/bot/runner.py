"""CatLog job runner: the Aspect engine, validated argv, throwaway workdirs.

No shell, no user-built command, and no user-controlled filesystem path.

The engine is Aspect (`catlog/4sp3ct.luau`, the environment logger leaked by
@feariosz0 and fixed by neosnappp): it runs the input once inside a mocked
Roblox/executor environment and writes observed behaviour as readable Luau.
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

from catlog.output import payload_has_code
from catlog.engines import detect
from catlog.process_policy import child_environment, validate_engine_args

LOG = logging.getLogger("catlog.runner")

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
# The engine is the repo-root main.luau (the studio-2026 EnvLogger); the old
# catlog/4sp3ct.luau layout shipped the same engine under a nested path, but
# main.luau resolves core/io/ relative to the process cwd either way — the
# job dir still gets the core/ symlink below.
ENGINE = ROOT / "main.luau"
APIDUMP = ROOT / "core" / "io" / "apidump.json"
LUNE = ROOT / "lune"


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
            resource.setrlimit(resource.RLIMIT_AS, (4 * 1024 ** 3, 4 * 1024 ** 3))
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


def _engine_cmd(input_name: str, output_path: Path, timeout: int, runtime_bin=None, extra_args=()) -> list[str]:
    """argv for one Aspect job. The input name is one we chose, never the upload's."""
    runtime = Path(runtime_bin) if runtime_bin else _lune_bin()
    if not runtime.is_file():
        raise EngineMissing(f"Lune is not installed at {_lune_bin()}")
    if not ENGINE.is_file() or not APIDUMP.is_file():
        raise EngineMissing("the Aspect engine is missing from this checkout")
    return [str(runtime), "run", str(ENGINE),
            input_name, str(output_path), *validate_engine_args(extra_args)]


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


async def _run_job(source: bytes, *, timeout: int = 180,
                  max_output: int = 8 * 1024 * 1024, name: str = "input.lua",
                  engine: str | None = None, runtime_bin=None, lute_bin=None,
                  stellar_post=None, extra_args=()) -> JobResult:
    """Run the Aspect engine on ``source`` inside a throwaway directory.

    The directory is removed **before** this function returns. That matters:
    a ``finally`` that deletes while the result is still an open file would
    close the bytes under ``discord.File`` and the upload would fail. So the
    bytes are read into memory first, then the directory dies.

    The engine resolves ``core/io/apidump.json`` relative to the process cwd,
    so the job directory gets a ``core/`` tree (a read-only symlink to
    the checkout's API dump) and the command runs with ``cwd=workdir``: the
    throwaway directory is only its working directory, not OS isolation.
    The process can still access files and network available to the bot user.
    """
    import time

    detected = detect(source.decode('utf-8', 'replace'))
    engine = detected if engine != 'generic' and detected in {'orvyn', 'volt', 'generic'} else (engine or detected)
    if engine not in {'envlog', 'prom', 'orvyn', 'volt', 'generic'}:
        return JobResult(False, 'unknown engine', None, '', [], 0.0)
    if engine != 'envlog':
        return await _run_backend(source, engine=engine, timeout=timeout, max_output=max_output)
    started = time.monotonic()
    workdir = Path(tempfile.mkdtemp(prefix="catlog_job_"))
    try:
        safe_name = _safe_name(name)
        input_path = workdir / safe_name
        input_path.write_bytes(source)
        output_path = workdir / JOB_OUTPUT
        cmd = (_engine_cmd(safe_name, output_path, timeout) if runtime_bin is None and not extra_args
               else _engine_cmd(safe_name, output_path, timeout, runtime_bin, extra_args))
        # The engine resolves "core/io/apidump.json" relative to the process
        # cwd, so the job directory gets the Aspect tree: a read-only symlink
        # to the checkout's API dump, and a scratch dir for its diagnostics.
        apidump_link = workdir / "core" / "io" / "apidump.json"
        apidump_link.parent.mkdir(parents=True, exist_ok=True)
        apidump_link.symlink_to(APIDUMP)
        # The engine also requires the pure-Luau hash module (its core/io/hash
        # require path) — same cwd-relative resolution, same read-only symlink.
        hash_link = workdir / "core" / "io" / "hash"
        if not hash_link.exists():
            hash_link.symlink_to(ROOT / "core" / "io" / "hash")
        # DateTime compatibility uses a local module; stage it alongside hash.
        datetime_link = workdir / "core" / "io" / "datetime"
        if not datetime_link.exists():
            datetime_link.symlink_to(ROOT / "core" / "io" / "datetime")
        graphemes_link = workdir / "core" / "io" / "graphemes"
        if not graphemes_link.exists():
            graphemes_link.symlink_to(ROOT / "core" / "io" / "graphemes")
        random_link = workdir / "core" / "io" / "random"
        if not random_link.exists():
            random_link.symlink_to(ROOT / "core" / "io" / "random")
        stellar_link = workdir / "core" / "io" / "stellar"
        if not stellar_link.exists():
            stellar_link.symlink_to(ROOT / "core" / "io" / "stellar")
        (workdir / "core" / "misc").mkdir(parents=True, exist_ok=True)
        # PATH is inherited (not secret, and Termux lives at /data/data/...),
        # everything else is dropped: no tokens, proxies or home paths leak in.
        # LUNE_LUAU_JIT=0 disables Luau's native codegen: `lune run` turns it
        # on by default, and on some aarch64 hosts (Termux among them) the
        # generated code traps with SIGTRAP mid-run — silently, since a
        # native brk produces no stderr. The interpreter is plenty for the
        # engine's static analysis, so we always decide, never inherit.
        env = child_environment(timeout, stellar_post=stellar_post, lute_bin=lute_bin)
        proc = await asyncio.create_subprocess_exec(
            *cmd, cwd=str(workdir), env=env,
            stdout=asyncio.subprocess.PIPE, stderr=asyncio.subprocess.PIPE,
            limit=1 << 20, start_new_session=True,
            preexec_fn=_apply_limits(timeout + 2))
        try:
            out, err = await asyncio.wait_for(_communicate_bounded(proc), timeout=timeout + 3)
        except (asyncio.TimeoutError, asyncio.CancelledError) as exc:
            try:
                os.killpg(proc.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
            await proc.wait()
            if isinstance(exc, asyncio.CancelledError):
                raise
            data = _bounded_output(output_path, max_output, prefix=True)
            return JobResult(False, "the engine ran out of time", data, "result.lua", [],
                             time.monotonic() - started)
        stdout_text = out.decode("utf-8", "replace")
        stderr_text = err.decode("utf-8", "replace")
        status = redact(_status_line(stdout_text + "\n" + stderr_text))
        reason = _failure_reason(stdout_text, stderr_text)
        data = _bounded_output(output_path, max_output)
        if data is None:
            # Envlogger checkpoints are useful evidence even when the final
            # trace is oversized. Read only a bounded prefix, never follow a
            # symlink, and never upgrade truncated observations to success.
            prefix = _bounded_output(output_path, max_output, prefix=True)
            if prefix and payload_has_code(prefix):
                return JobResult(False, "output limit reached; the trace is incomplete",
                                 prefix, "result.lua", [], time.monotonic() - started)
            return JobResult(False, "output exceeds the configured limit or is not a regular file",
                             None, "", [], time.monotonic() - started)
        if proc.returncode:
            return JobResult(False,
                             reason or status or "the engine could not complete the run",
                             data if len(data) <= max_output and payload_has_code(data) else None, "result.lua", [], time.monotonic() - started)
        # A script that never compiled is not a dump. Aspect writes the load
        # failure itself into the dump as a `CRASH IN LOADSTR` line (followed
        # by a `terminated` note), so the engine's exit code alone cannot tell
        # a failed load from a real trace.
        if b"CRASH IN LOADSTR" in data:
            return JobResult(False, "script compilation failed", None, "", [],
                             time.monotonic() - started)
        if re.search(rb"(?m)^\s*-- (?:timed out after|terminated |file size limit)", data):
            return JobResult(False, "execution stopped; the trace is incomplete", data if len(data) <= max_output and payload_has_code(data) else None, "result.lua", [],
                             time.monotonic() - started)
        # A script whose coroutine died on a runtime error is likewise not a
        # success: the engine exits 0 and can still save a partial trace, so
        # the exit code can't tell it from a clean run. The reason from the
        # COROUTINE ERROR line is the user-facing status.
        diagnostics = (stdout_text + "\n" + stderr_text).splitlines()
        if any(line.startswith("STATIC LOADER ONLY: an HTTP request was not executed;") for line in diagnostics):
            return JobResult(False, "static loader recovered; an HTTP request was not executed and the result is incomplete",
                             data if len(data) <= max_output and payload_has_code(data) else None,
                             "result.lua", [], time.monotonic() - started)
        if any(line.strip().startswith(("COROUTINE ERROR:", "TASK COROUTINE ERROR:",
                                       "TASK LIMIT REACHED:", "FUNCTION BODY NOT OBSERVED:",
                                       "REPEAT LIMIT REACHED:", "UNSUPPORTED DEBUG API:",
                                       "UNSUPPORTED MOCK API:", "SIGNAL CALLBACK ERROR:",
                                       "SIMULATED BACKEND API:", "SIMULATED ENGINE API:",
                                       "ENGINE STEP LIMIT REACHED:")) for line in diagnostics):
            return JobResult(False, reason or "execution stopped; the trace is incomplete",
                             data if len(data) <= max_output and payload_has_code(data) else None, "result.lua", [], time.monotonic() - started)
        if any(line.strip().startswith("UNVERIFIED PACKED TRACE:") for line in diagnostics):
            return JobResult(False, "packed source: trace completeness could not be verified",
                             data if len(data) <= max_output and payload_has_code(data) else None,
                             "result.lua", [], time.monotonic() - started)
        if reason and reason.startswith("script error:"):
            return JobResult(False, reason, data if len(data) <= max_output and payload_has_code(data) else None, "result.lua", [],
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
        return JobResult(True, "finished", payload, "catlog_result.lua",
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
    # A later main-coroutine failure takes precedence over earlier partial
    # notices (including unobserved subscribed functions).
    for line in text.splitlines():
        line = line.strip()
        if line.startswith("COROUTINE ERROR:"):
            detail = line[len("COROUTINE ERROR:"):].strip()
            detail = re.sub(r'^runtime error:\s*\[string[^\]]*\]:\d+:\s*', '', detail)
            return _classify_script_error(detail)
    if any(line.strip().startswith("ENGINE STEP LIMIT REACHED:") for line in text.splitlines()):
        return "the virtual engine step limit was reached; the trace is incomplete"
    simulation_reason = ""
    for line in text.splitlines():
        line = line.strip()
        # Aspect's own runtime diagnostics: a coroutine that raised inside the
        # sandbox. The line carries the script's error; only known runtime
        # shapes are published.
        if line.startswith("COROUTINE ERROR:"):
            detail = line[len("COROUTINE ERROR:"):].strip()
            detail = re.sub(r'^runtime error:\s*\[string[^\]]*\]:\d+:\s*', '', detail)
            return _classify_script_error(detail)
        if line.startswith("TASK COROUTINE ERROR:"):
            return "a spawned task failed; the trace is incomplete"
        if line.startswith("SIMULATED ENGINE API:"):
            if not simulation_reason:
                simulation_reason = "an engine service used local simulation; live behavior is not verified"
            continue
        if line.startswith("SIMULATED BACKEND API:"):
            simulation_reason = "a backend service used job-local simulation; live behavior is not verified"
            continue
        if line.startswith("UNSUPPORTED MOCK API:"):
            return "an unimplemented Roblox API was approximated; the trace is incomplete"
        if line.startswith("SIGNAL CALLBACK ERROR:"):
            return "an event callback failed; the trace is incomplete"
        if line.startswith("TASK LIMIT REACHED:"):
            return "the task limit was reached; the trace is incomplete"
        if line.startswith("FUNCTION BODY NOT OBSERVED:"):
            return "a function body was not observed; the trace is incomplete"
        if line.startswith("UNVERIFIED PACKED TRACE:"):
            return "packed source: trace completeness could not be verified"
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
    return simulation_reason


def _status_line(text: str) -> str:
    """The engine prints `[*] <status>`: take the status, not the marker."""
    for line in text.splitlines():
        if line.startswith("[*] "):
            return line[4:].strip()
    # Aspect reports a successful dump with this line on stdout.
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


def _bounded_output(path: Path, maximum: int, *, prefix: bool = False):
    """Bounded regular-file read; optional trace prefixes are always partial.

    Prefix mode is only for envlogger observations, not specialized decoder
    output. Drop the last incomplete physical line, without inventing code
    or adding a diagnostic comment to the Lua output.
    """
    import stat
    try:
        flags = os.O_RDONLY | getattr(os, 'O_NOFOLLOW', 0) | getattr(os, 'O_NONBLOCK', 0)
        fd = os.open(path, flags)
    except FileNotFoundError:
        return b''
    except OSError:
        return None
    try:
        info = os.fstat(fd)
        if not stat.S_ISREG(info.st_mode) or (info.st_size > maximum and not prefix):
            return None
        with os.fdopen(fd, 'rb', closefd=False) as stream:
            data = stream.read(maximum + 1)
        if len(data) <= maximum:
            return data
        if not prefix:
            return None
        boundary = data.rfind(b"\n", 0, maximum)
        return data[:boundary + 1] if boundary >= 0 else b""
    except OSError:
        return None
    finally:
        os.close(fd)


async def _communicate_bounded(proc, maximum=512 * 1024):
    """Drain both pipes concurrently, but retain only a bounded diagnostic tail."""
    if getattr(proc, 'stdout', None) is None or getattr(proc, 'stderr', None) is None:
        return await proc.communicate()
    async def drain(stream):
        data = bytearray()
        while chunk := await stream.read(65536):
            data.extend(chunk)
            if len(data) > maximum:
                del data[:-maximum]
        return bytes(data)
    out_task = asyncio.create_task(drain(proc.stdout))
    err_task = asyncio.create_task(drain(proc.stderr))
    try:
        await proc.wait()
        return await out_task, await err_task
    finally:
        for task in (out_task, err_task):
            if not task.done():
                task.cancel()
        await asyncio.gather(out_task, err_task, return_exceptions=True)


async def _run_backend(source, *, engine, timeout, max_output):
    """Static backends share the same temporary-dir/env/limit/cancellation policy."""
    import json
    import time
    started = time.monotonic()
    workdir = Path(tempfile.mkdtemp(prefix='catlog_job_'))
    try:
        inp, output = workdir/'input.lua', workdir/JOB_OUTPUT
        inp.write_bytes(source)
        if engine == 'generic':
            cmd = [sys.executable, str(ROOT/'catlog/generic/worker.py'), str(inp), str(output)]
        elif engine == 'volt':
            cmd = [sys.executable, str(ROOT/'catlog/volt/worker.py'), str(inp), str(output)]
        elif engine == 'orvyn':
            cmd = [sys.executable, str(ROOT/'catlog/orvyn/worker.py'), str(inp), str(output)]
        else:
            node = shutil.which('node')
            if not node:
                return JobResult(False, 'Node.js is unavailable', None, '', [], 0.0)
            cmd = [node, '--disable-wasm-trap-handler', '--max-old-space-size=512',
                   str(ROOT/'v1sexy/main.js'), str(inp), str(output)]
        kwargs = {'start_new_session': True, 'preexec_fn': _apply_limits(timeout + 2)} if os.name != 'nt' else {}
        proc = await asyncio.create_subprocess_exec(*cmd, cwd=str(workdir), env=child_environment(timeout),
                    stdout=asyncio.subprocess.PIPE, stderr=asyncio.subprocess.PIPE, **kwargs)
        try:
            out, err = await asyncio.wait_for(_communicate_bounded(proc), timeout=timeout + 3)
        except (asyncio.TimeoutError, asyncio.CancelledError) as exc:
            try:
                if os.name == 'nt': proc.kill()
                else: os.killpg(proc.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
            await proc.wait()
            if isinstance(exc, asyncio.CancelledError): raise
            return JobResult(False, 'the engine ran out of time', None, '', [], time.monotonic()-started)
        log = (out + b'\n' + err).decode('utf-8', 'replace')
        payload = _bounded_output(output, max_output) or None
        if engine == 'generic':
            if proc.returncode:
                return JobResult(False, 'Generic static extraction failed or exceeded a limit; input not executed',
                                 None, '', [], time.monotonic()-started)
            directory = workdir/'static_artifacts'
            report_path = directory/'static_report.json'
            try:
                report_blob = _bounded_output(report_path, min(max_output, 512*1024))
                metadata = json.loads(report_blob)
                if (metadata.get('schema') != 1 or metadata.get('payload_executed') is not False
                        or metadata.get('complete_devirtualization') is not False):
                    raise ValueError('invalid static report')
                import hashlib
                if metadata.get('input_sha256') != hashlib.sha256(source).hexdigest():
                    raise ValueError('input hash mismatch')
                expected = metadata.get('output_sha256')
                if payload and hashlib.sha256(payload).hexdigest() != expected:
                    raise ValueError('output hash mismatch')
                recovered = [('static_report.json', report_blob)]
                remaining = max_output - len(report_blob) - len(payload or b'')
                # Prioritize decoded candidates over the (possibly large) inventory.
                paths = sorted(directory.glob('candidate_*')) + [directory/'static_strings.json']
                for path in paths[:49]:
                    if path.is_symlink() or not path.is_file() or not re.fullmatch(
                            r'(candidate_[0-9]{3}\.(lua|bin|json)|static_strings\.json)', path.name):
                        continue
                    if path.stat().st_size > remaining: continue
                    blob = _bounded_output(path, remaining)
                    if blob:
                        recovered.append((path.name, blob)); remaining -= len(blob)
            except (TypeError, ValueError, KeyError, OSError):
                return JobResult(False, 'Generic static report invalid; no recovery claimed',
                                 None, '', [], time.monotonic()-started)
            return JobResult(False,
                'Generic static partial: literal and encoded candidates extracted; VM recovery not verified',
                payload, 'catlog_static_partial.lua' if payload else '', recovered, time.monotonic()-started)
        if engine == 'volt':
            if proc.returncode or not payload or not payload_has_code(payload):
                if 'CATLOG_VOLT_UNSUPPORTED:' in log:
                    status = 'Voltfuscator build unsupported: no audited profile matches; input was not executed'
                elif 'CATLOG_VOLT_INVALID:' in log:
                    status = 'Voltfuscator string-container authentication or unpacking failed'
                elif 'CATLOG_VOLT_DEPENDENCY:' in log:
                    status = 'Voltfuscator dependencies unavailable: install requirements with the bot interpreter'
                else:
                    status = 'Voltfuscator unpacker failed; no recovery is claimed'
                return JobResult(False, status, None, '', [], time.monotonic()-started)
            marker = next((line[len('CATLOG_VOLT_RESULT '):] for line in log.splitlines()
                           if line.startswith('CATLOG_VOLT_RESULT ')), None)
            try:
                metadata = json.loads(marker)
                if metadata['payload_executed'] is not False:
                    raise ValueError('invalid unpacker report')
                if (metadata['vm_remaining'] is False
                        and metadata['complete_devirtualization'] is True):
                    # Only the one hash-locked, audited specimen can be complete.
                    # This does not upgrade the partial scaffold into a generic VM backend.
                    import hashlib
                    from catlog.volt.recovered import INPUT_SHA256, OUTPUT_SHA256, RECOVERY_ID
                    if (metadata.get('profile') != RECOVERY_ID
                            or metadata.get('input_sha256') != INPUT_SHA256
                            or metadata.get('output_sha256') != OUTPUT_SHA256
                            or hashlib.sha256(source).hexdigest() != INPUT_SHA256
                            or hashlib.sha256(payload).hexdigest() != OUTPUT_SHA256):
                        raise ValueError('unverified exact recovery')
                    return JobResult(True, 'finished: volt audited exact specimen; VM removed',
                                     payload, 'catlog_result.lua', [], time.monotonic()-started)
                if (metadata['vm_remaining'] is not True
                        or metadata['complete_devirtualization'] is not False):
                    raise ValueError('invalid unpacker report')
            except (TypeError, ValueError, KeyError):
                return JobResult(False, 'Voltfuscator unpacker report is invalid', None, '', [], time.monotonic()-started)
            status = ('Voltfuscator partial: string layers unpacked; VM remains; '
                      'not complete source recovery')
            return JobResult(False, status, payload, 'catlog_result.lua', [], time.monotonic()-started)
        if proc.returncode or not payload or not payload_has_code(payload):
            status = 'the selected engine could not recover source'
            if engine == 'prom' and 'ERR_MODULE_NOT_FOUND' in log and 'luau-web' in log:
                status = 'Prom dependency luau-web is missing; run npm ci --omit=dev --prefix v1sexy on the bot host'
            if engine == 'orvyn':
                if 'CATLOG_ORVYN_UNSUPPORTED:' in log:
                    status = 'Orvyn build unsupported: no audited profile matches; no input code was executed'
                elif 'CATLOG_ORVYN_INVALID:' in log:
                    status = 'Orvyn authentication or decoding failed; recovery is not verified'
                else:
                    status = 'Orvyn decoder unavailable or failed; recovery is not verified'
            return JobResult(False, status, None, '', [], time.monotonic()-started)
        status = 'finished'
        if engine == 'orvyn':
            marker = next((line[len('CATLOG_ORVYN_RESULT '):] for line in log.splitlines()
                           if line.startswith('CATLOG_ORVYN_RESULT ')), None)
            try:
                metadata = json.loads(marker)
                if metadata['payload_executed'] is not False:
                    raise ValueError('invalid decoder report')
                status = f"finished: orvyn profile {metadata['profile']}; {metadata['functions']} functions / {metadata['instructions']} instructions; reconstructed source"
            except (TypeError, ValueError, KeyError):
                return JobResult(False, 'Orvyn recovery report is invalid', None, '', [], time.monotonic()-started)
        return JobResult(True, status, payload, 'catlog_result.lua', [], time.monotonic()-started)
    finally:
        shutil.rmtree(workdir, ignore_errors=True)


async def run_job(source: bytes, *, timeout: int = 180,
                  max_output: int = 8 * 1024 * 1024, name: str = "input.lua",
                  engine: str | None = None, runtime_bin=None, lute_bin=None,
                  stellar_post=None, extra_args=()) -> JobResult:
    """Preserve specialized engines, with a static-only rescue for failed traces.

    The rescue cannot turn failure into success, never runs the upload, and
    retains diagnostics. Explicit generic mode skips every execution backend.
    """
    import time
    started = time.monotonic()
    selected = detect(source.decode('utf-8', 'replace'))
    if engine == 'generic': selected = 'generic'
    elif selected not in {'orvyn', 'volt', 'generic'}: selected = engine or selected
    result = await _run_job(source, timeout=timeout, max_output=max_output, name=name,
                            engine=engine, runtime_bin=runtime_bin, lute_bin=lute_bin,
                            stellar_post=stellar_post, extra_args=extra_args)
    # Unsupported audited scaffolds must not be silently rerouted to execution.
    # Static rescue is restricted to an envlog failure with no surviving trace.
    budget = timeout - (time.monotonic() - started)
    # Cheap prefilter avoids a second subprocess for plain runtime/syntax errors.
    candidates_likely = bool(re.search(
        rb"\\(?:[0-9]{1,3}|x[0-9a-fA-F]{2}|u\{)|(?:loadstring|load)\s*\(\s*['\"\[]|['\"][A-Za-z0-9+/=_-]{64,}['\"]",
        source))
    if (selected == 'envlog' and not result.ok and not result.output and budget >= 2
            and candidates_likely and result.status != 'script compilation failed'):
        rescue = await _run_backend(source, engine='generic', timeout=min(10, int(budget)),
                                    max_output=max_output)
        try:
            report_blob = next(blob for name, blob in rescue.recovered if name == 'static_report.json')
            import json
            report = json.loads(report_blob)
            useful = bool(report.get('artifacts') or report.get('normalized_literals'))
        except (StopIteration, TypeError, ValueError):
            useful = False
        if useful and (rescue.output or rescue.recovered):
            remaining = max_output - len(rescue.output or b'')
            recovered = []
            for item in rescue.recovered + result.recovered:
                if len(item[1]) <= remaining:
                    recovered.append(item); remaining -= len(item[1])
            return JobResult(False, rescue.status, rescue.output, rescue.output_name,
                             recovered, time.monotonic()-started)
    return result


async def run_obfuscation(source: bytes, *, timeout: int = 30,
                          max_output: int = 8 * 1024 * 1024) -> JobResult:
    """Separate .obf path: compile-only validation, never execute user code."""
    import hashlib
    import json
    import time
    from catlog.obfuscator import MAX_OUTPUT, ObfuscationError, validate_source
    started=time.monotonic()
    def failure(status):
        return JobResult(False,status,None,'',[],time.monotonic()-started)
    try:
        validate_source(source)
    except ObfuscationError as exc:
        return failure(str(exc))
    api_url=os.environ.get('CATMIO_OBF_API_URL','').strip()
    api_key=os.environ.get('CATMIO_OBF_API_KEY','').strip()
    if api_url or api_key:
        from catlog.remote_obf import request_obfuscation
        payload,status=await request_obfuscation(source,api_url,api_key,timeout=timeout,max_output=max_output)
        return JobResult(payload is not None,status,payload,'obfuscated.lua' if payload is not None else '',[],time.monotonic()-started)
    runtime=_lune_bin()
    if not runtime.is_file() or not os.access(runtime,os.X_OK):
        return failure('obfuscation needs an executable Lune runtime for syntax validation')
    timeout=max(1,min(60,int(timeout)))
    maximum=max(0,min(MAX_OUTPUT,int(max_output)))
    workdir=Path(tempfile.mkdtemp(prefix='catmio_obf_'))
    try:
        inp,output=workdir/'input.lua',workdir/'obfuscated.lua'
        inp.write_bytes(source)
        proc=await asyncio.create_subprocess_exec(
            sys.executable,str(ROOT/'catlog/obf_worker.py'),str(inp),str(output),
            '--lune',str(runtime),'--max-output',str(maximum),
            cwd=str(workdir),env=child_environment(timeout),
            stdout=asyncio.subprocess.PIPE,stderr=asyncio.subprocess.PIPE,
            start_new_session=True,preexec_fn=_apply_limits(timeout+2))
        try:
            out,err=await asyncio.wait_for(_communicate_bounded(proc,maximum=16384),timeout=timeout+3)
        except (asyncio.TimeoutError,asyncio.CancelledError) as exc:
            try: os.killpg(proc.pid,signal.SIGKILL)
            except ProcessLookupError: pass
            await proc.wait()
            if isinstance(exc,asyncio.CancelledError): raise
            return failure('obfuscation exceeded its time limit; no output was sent')
        marker=next((line[len('CATMIO_OBF_RESULT '):] for line in out.decode('utf-8','replace').splitlines()
                     if line.startswith('CATMIO_OBF_RESULT ')),None)
        try: report=json.loads(marker)
        except (ValueError,TypeError): return failure('obfuscation failed; no output was sent')
        if not isinstance(report,dict): return failure('obfuscation failed; no output was sent')
        if report.get('ok') is not True:
            allowed={'empty input','input exceeds 4 MiB','binary input is not supported','input must be UTF-8 Luau text',
                     'output exceeds the configured limit','Luau syntax validation failed',
                     'Luau syntax validation timed out','obfuscation runtime is unavailable',
                     'VM input exceeds 512 KiB','VM compiler limit reached','VM output validation failed'}
            error=report.get('error')
            return failure(error if isinstance(error,str) and (error in allowed or re.fullmatch(r'VM subset unsupported at line [1-9][0-9]{0,6}',error)) else 'obfuscation failed; no output was sent')
        payload=_bounded_output(output,maximum)
        if (proc.returncode or not payload or report.get('executed') is not False
                or report.get('syntax_validated') is not True or report.get('version')!=7
                or report.get('target')!='roblox-executor'
                or report.get('input_sha256')!=hashlib.sha256(source).hexdigest()
                or report.get('output_sha256')!=hashlib.sha256(payload).hexdigest()):
            return failure('obfuscation verification failed; no output was sent')
        return JobResult(True,'finished: Catmio VM v7; limited Luau subset, one-line bytecode interpreter',
                         payload,'obfuscated.lua',[],time.monotonic()-started)
    except (OSError,ValueError):
        return failure('obfuscation worker could not be started or completed')
    finally:
        shutil.rmtree(workdir,ignore_errors=True)
