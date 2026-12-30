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

from catlog.output import is_engine_dump, payload_has_code
from catlog.safe_io import read_regular
from catlog.engines import detect
from catlog.process_policy import child_environment, validate_engine_args

LOG = logging.getLogger("catlog.runner")

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent




ENGINE = ROOT / "engine" / "main.luau"
LEGACY_ENGINE = ROOT / "main.luau"  # single-path tracer, only used when ENGINE recovers nothing
APIDUMP = ROOT / "core" / "io" / "apidump.json"
LUNE = ROOT / "lune"




_LEAK = re.compile(r"(Traceback|File \"|/home/|/usr/|/tmp/|/root/|\\|Errno|"
                   r"[A-Za-z]:\\\\|<module>|line \d+, in )")


def redact(text: str, *, limit: int = 160) -> str:
    """A status line safe to publish: no paths, no tracebacks, no errno soup."""
    first = next((ln.strip() for ln in (text or "").splitlines() if ln.strip()), "")
    first = re.sub(r"^\[\*\]\s*", "", first)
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
    # present only on results built from an audited specimen/literal-stage
    # recovery; callers must treat None as an empty dict
    metadata: dict | None = None


def _lune_bin() -> Path:
    return Path(os.environ.get("LUNE_BIN", str(LUNE)))


def _cgroup_pids_limit():
    """Read a provider-enforced container task limit; never modify cgroups."""
    for path in ('/sys/fs/cgroup/pids.max', '/sys/fs/cgroup/pids/pids.max'):
        try:
            value = Path(path).read_text().strip()
            if value.isascii() and value.isdigit() and 1 <= int(value) <= 512:
                return int(value)
        except OSError:
            pass
    return None


_LIMIT_POLICY_REPORTED = False


def _apply_limits(cpu_cap: int):
    """Retain resource caps without an incompatible UID-scoped NPROC cap.

    Linux RLIMIT_NPROC counts tasks for the real UID, not just this job or
    container. A verified provider cgroup budget <=512 is used instead when
    available. This does NOT raise inherited limits or change the host cgroup.
    If no such budget can be verified, keep the original local NPROC=64 cap.
    All filesystem/network isolation caveats still apply.
    """
    global _LIMIT_POLICY_REPORTED
    android = Path('/system/bin/sh').is_file()
    container_pids = None if android else _cgroup_pids_limit()
    if not _LIMIT_POLICY_REPORTED:
        LOG.warning('[CATLOG-LIMITS] process_policy=%s container_pids_max=%s address_space_bytes=%s',
                    'android_original' if android else ('host_cgroup_and_inherited' if container_pids is not None else 'uid_nproc64_fallback'),
                    container_pids, None if android else 4 * 1024 ** 3)
        _LIMIT_POLICY_REPORTED = True
    def apply():
        import resource
        def cap(kind, target):



            soft, hard = resource.getrlimit(kind)
            finite = [v for v in (soft, hard, target) if v != resource.RLIM_INFINITY]
            selected = min(finite)
            resource.setrlimit(kind, (selected, selected))
        if not android:
            cap(resource.RLIMIT_AS, 4 * 1024 ** 3)
        cap(resource.RLIMIT_CPU, cpu_cap)
        cap(resource.RLIMIT_FSIZE, 20 * 1024 ** 2)
        if not android and container_pids is None:
            cap(resource.RLIMIT_NPROC, 64)
    apply.__wrapped_android__ = android
    apply.__wrapped_container_pids__ = container_pids
    return apply


def _failure_diagnostic(engine, returncode, out=b'', err=b'', *, timed_out=False):
    """Always report failed native jobs without logging submitted code/secrets."""
    if not returncode and not timed_out:
        return ''
    error_text = err.decode('utf-8', 'replace').lower()
    if timed_out:
        kind = 'timeout'
    elif 'spawn worker thread' in error_text or "can't start new thread" in error_text:
        kind = 'thread_creation_failed'
    elif 'memory allocation' in error_text or 'out of memory' in error_text:
        kind = 'allocation_failure_not_proof_of_oom_kill'
    else:
        kind = 'nonzero_exit'
    try:
        signame = signal.Signals(-returncode).name if returncode is not None and returncode < 0 else 'none'
    except ValueError:
        signame = 'unknown'
    LOG.warning('[CATLOG-ENGINE] engine=%s exit_code=%s signal=%s failure=%s stdout_bytes=%d stderr_bytes=%d',
                engine, returncode, signame, kind, len(out), len(err))
    return f'engine exited with code {returncode} ({kind})'



JOB_OUTPUT = "result.lua"


_DIAGNOSTICS = ("core/misc/CRASH.txt", "core/misc/debug_load_err.txt")


def _engine_cmd(input_name: str, output_path: Path, timeout: int, runtime_bin=None, extra_args=(),
                workdir: Path | None = None, legacy: bool = False) -> list[str]:
    """argv for one job. The input name is one we chose, never the upload's."""
    runtime = Path(runtime_bin) if runtime_bin else _lune_bin()
    if not runtime.is_file():
        raise EngineMissing(f"Lune is not installed at {_lune_bin()}")
    engine = LEGACY_ENGINE if legacy else ENGINE
    if not engine.is_file() or not APIDUMP.is_file():
        raise EngineMissing("the engine is missing from this checkout")
    if legacy and workdir is not None:
        # apply the audited engine hotfix inside the throwaway workdir; when
        # the committed engine already matches, engine_path is a no-op
        try:
            from catlog.engine_patch import engine_path
            engine = engine_path(ROOT, workdir)
            if engine == LEGACY_ENGINE:
                LOG.info("[CATLOG-ENGINE] stock engine in use (patch module skipped)")
        except Exception:
            LOG.warning("[CATLOG-ENGINE] engine patch failed; running stock engine",
                        exc_info=True)
            engine = LEGACY_ENGINE
    return [str(runtime), "run", str(engine),
            input_name, str(output_path), *validate_engine_args(extra_args)]


def _read_recovered(workdir: Path, max_bytes: int) -> list[tuple[str, bytes]]:
    """Diagnostic artifacts the engine wrote next to its result, bounded."""
    out: list[tuple[str, bytes]] = []
    remaining = max_bytes
    stage_paths = tuple(f'core/misc/stage_{number:03d}.lua' for number in range(1, 9))
    for rel in stage_paths + _DIAGNOSTICS:
        data = _bounded_output(workdir / rel, remaining)
        if not data:
            continue
        remaining -= len(data)
        out.append((Path(rel).name, data))
    return out


async def _run_job(source: bytes, *, timeout: int = 180,
                  max_output: int = 8 * 1024 * 1024, name: str = "input.lua",
                  engine: str | None = None, runtime_bin=None, lute_bin=None,
                  stellar_post=None, extra_args=(), legacy=False) -> JobResult:
    """Run the engine on ``source`` inside a throwaway directory.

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
    http_broker = None

    def finish(ok, status, output, output_name):
        remaining = max(0, max_output - len(output or b""))
        recovered = _read_recovered(workdir, remaining)
        return JobResult(ok, status, output, output_name, recovered,
                         time.monotonic() - started)

    try:
        safe_name = _safe_name(name)
        input_path = workdir / safe_name
        input_path.write_bytes(source)
        output_path = workdir / JOB_OUTPUT
        cmd = (_engine_cmd(safe_name, output_path, timeout, workdir=workdir, legacy=legacy)
               if runtime_bin is None and not extra_args
               else _engine_cmd(safe_name, output_path, timeout, runtime_bin, extra_args,
                                workdir=workdir, legacy=legacy))



        apidump_link = workdir / "core" / "io" / "apidump.json"
        apidump_link.parent.mkdir(parents=True, exist_ok=True)
        apidump_link.symlink_to(APIDUMP)


        hash_link = workdir / "core" / "io" / "hash"
        if not hash_link.exists():
            hash_link.symlink_to(ROOT / "core" / "io" / "hash")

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







        env = child_environment(timeout, stellar_post=stellar_post, lute_bin=lute_bin)
        if env.get('CATLOG_HTTP') == 'on':
            from catlog.script_http import ScriptHTTPBroker
            http_broker = await ScriptHTTPBroker(timeout).start()
            env['CATLOG_HTTP_BROKER'] = http_broker.url
            env['CATLOG_HTTP_JOB_TOKEN'] = http_broker.token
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
            _failure_diagnostic(engine, proc.returncode, timed_out=True)
            if isinstance(exc, asyncio.CancelledError):
                raise
            data = _bounded_output(output_path, max_output)
            return finish(False, "the engine ran out of time", data, "result.lua")
        exit_diagnostic = _failure_diagnostic(engine, proc.returncode, out, err)
        stdout_text = out.decode("utf-8", "replace")
        stderr_text = err.decode("utf-8", "replace")
        status = redact(_status_line(stdout_text + "\n" + stderr_text))
        reason = _failure_reason(stdout_text, stderr_text)
        data = _bounded_output(output_path, max_output)
        if data is None:
            return finish(False, "output exceeds the configured limit or is not a regular file", None, "")
        if proc.returncode:
            return finish(False, reason or status or exit_diagnostic, data if len(data) <= max_output and payload_has_code(data) else None, "result.lua")




        if is_engine_dump(data):
            # the dump itself says what was and was not explored
            if len(data) > max_output:
                return finish(False, f"output is larger than the {max_output // (1024 * 1024)} MB limit", None, "")
            if "[*] run status: script compilation failed" in stdout_text:
                return finish(False, "script compilation failed", None, "")
            if not payload_has_code(data):
                return finish(False, reason or "no executable script code was observed; no dump produced", None, "")
            return finish(True, "finished", data, "catlog_result.lua")

        if b"CRASH IN LOADSTR" in data:
            return finish(False, "script compilation failed", None, "")
        if re.search(rb"(?m)^\s*-- (?:timed out after|terminated |file size limit)", data):
            return finish(False, "execution stopped; the trace is incomplete", data if len(data) <= max_output and payload_has_code(data) else None, "result.lua")




        diagnostics = (stdout_text + "\n" + stderr_text).splitlines()
        if any(line.startswith("STATIC LOADER ONLY: an HTTP request was not executed;") for line in diagnostics):
            return finish(False, "static loader recovered; an HTTP request was not executed and the result is incomplete", data if len(data) <= max_output and payload_has_code(data) else None, "result.lua")
        if any(line.strip().startswith(("COROUTINE ERROR:", "TASK COROUTINE ERROR:",
                                       "TASK LIMIT REACHED:", "FUNCTION BODY NOT OBSERVED:",
                                       "REPEAT LIMIT REACHED:", "UNSUPPORTED DEBUG API:",
                                       "UNSUPPORTED MOCK API:", "SIGNAL CALLBACK ERROR:",
                                       "SIMULATED BACKEND API:", "SIMULATED ENGINE API:",
                                       "ENGINE STEP LIMIT REACHED:")) for line in diagnostics):
            return finish(False, reason or "execution stopped; the trace is incomplete", data if len(data) <= max_output and payload_has_code(data) else None, "result.lua")
        if any(line.strip().startswith("UNVERIFIED PACKED TRACE:") for line in diagnostics):
            return finish(False, "packed source: trace completeness could not be verified", data if len(data) <= max_output and payload_has_code(data) else None, "result.lua")
        if reason and reason.startswith("script error:"):
            return finish(False, reason, data if len(data) <= max_output and payload_has_code(data) else None, "result.lua")
        if len(data) > max_output:
            return finish(False, f"output is larger than the {max_output // (1024 * 1024)} MB limit", None, "")
        payload = data
        if not payload_has_code(payload):
            return finish(False, reason or "no executable script code was observed; no dump produced", None, "")
        return finish(True, "finished", payload, "catlog_result.lua")
    finally:
        try:
            if http_broker is not None:
                await http_broker.close()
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
        if line.startswith("COROUTINE ERROR:"):
            detail = line[len("COROUTINE ERROR:"):].strip()
            detail = re.sub(r'^runtime error:\s*\[string[^\]]*\]:\d+:\s*', '', detail)
            return _classify_script_error(detail)
    if any(line.strip().startswith("ENGINE STEP LIMIT REACHED:") for line in text.splitlines()):
        return "the virtual engine step limit was reached; the trace is incomplete"
    simulation_reason = ""
    for line in text.splitlines():
        line = line.strip()



        if line.startswith("COROUTINE ERROR:"):
            detail = line[len("COROUTINE ERROR:"):].strip()
            detail = re.sub(r'^runtime error:\s*\[string[^\]]*\]:\d+:\s*', '', detail)
            return _classify_script_error(detail)
        if line.startswith("TASK COROUTINE ERROR:"):
            classified = _classify_script_error(line.split(":", 1)[1])
            return classified if classified.startswith("script error:") else "a spawned task failed; the trace is incomplete"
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
            classified = _classify_script_error(line.split(":", 1)[1])
            return classified if classified.startswith("script error:") else "an event callback failed; the trace is incomplete"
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
            return "the runtime crashed mid-run; the trace recovered so far is not the original source"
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
    except Exception:
        return "the Lune runtime preflight failed"


def engine_available() -> bool:
    """Engine and Lune isolation prerequisites are available."""
    return engine_problem() is None


def _bounded_output(path: Path, maximum: int):
    """Never follow an output symlink or allocate an unbounded result."""
    return read_regular(path, maximum)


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
            _failure_diagnostic(engine, proc.returncode, timed_out=True)
            if isinstance(exc, asyncio.CancelledError): raise
            return JobResult(False, 'the engine ran out of time', None, '', [], time.monotonic()-started)
        _failure_diagnostic(engine, proc.returncode, out, err)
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


def _audited_result(source: bytes, *, max_output: int, started: float,
                    captured_stage: str | None = None) -> JobResult | None:
    """Static specimen/literal-stage recovery; never executes unknown input."""
    import json
    import time
    from catlog.recovery import recover_source
    try:
        recovery = recover_source(source, max_output=max_output)
    except (ValueError, OSError):
        return JobResult(False, 'audited recovery unavailable or exceeds output budget',
                         None, '', [], time.monotonic() - started)
    if recovery is None:
        return None
    metadata = dict(recovery.metadata)
    if captured_stage is not None:
        metadata['captured_stage'] = captured_stage
        metadata['outer_wrapper_equivalence'] = False
    report = json.dumps(metadata, sort_keys=True).encode('utf-8')
    recovered = [('recovery_audit.json', report)] if len(report) + len(recovery.output) <= max_output else []
    return JobResult(recovery.ok, recovery.status, recovery.output, 'catlog_result.lua',
                     recovered, time.monotonic() - started, metadata=metadata)


_LITERAL = re.compile(rb'"((?:[^"\\\n]|\\.)*)"')


def _literals(data: bytes | None) -> int:
    """How much of a script a result shows, measured in distinct string literals."""
    code = b"\n".join(line for line in (data or b"").splitlines() if not line.lstrip().startswith(b"--"))
    return len({text for text in _LITERAL.findall(code) if len(text) > 1})


async def run_job(source: bytes, *, timeout: int = 180,
                  max_output: int = 8 * 1024 * 1024, name: str = "input.lua",
                  engine: str | None = None, runtime_bin=None, lute_bin=None,
                  stellar_post=None, extra_args=()) -> JobResult:
    """Use audited exact specimens first, then retain the existing backends.

    Audited payload reconstruction is not wrapper-error equivalence. Unknown
    inputs keep their real partial status. Explicit generic mode never executes
    Lua. Captured audited stages can replace a weaker observed trace.
    """
    import time
    started = time.monotonic()
    unfinished_chain = None
    if not isinstance(source, bytes) or not 0 < len(source) <= 4 * 1024 * 1024:
        return JobResult(False, 'input exceeds the configured size limit or is empty', None, '', [], 0.0)
    if (isinstance(timeout, bool) or not isinstance(timeout, int) or not 1 <= timeout <= 1800
            or isinstance(max_output, bool) or not isinstance(max_output, int)
            or not 1 <= max_output <= 64 * 1024 * 1024):
        return JobResult(False, 'invalid job resource budget', None, '', [], 0.0)
    # our own .obf layers: exact static unpack, nothing executed. This is the
    # byte-exact recovery of record for catmio-obf loaders; the tracer still
    # sees them through detect() when this hook does not authenticate
    if engine in (None, 'envlog'):
        from catlog.obfuscator import looks_like_catmio_obf, unpack
        if 0 < len(source) <= 2 * 1024 * 1024 and looks_like_catmio_obf(source):
            try:
                payload = unpack(source, max_depth=8)
            except (ValueError, RecursionError):
                payload = None
            if payload is not None and 0 < len(payload) <= max_output:
                import hashlib
                import json
                meta = json.dumps({
                    'schema': 1,
                    'recovery': 'catmio-obf exact static unpack',
                    'input_sha256': hashlib.sha256(source).hexdigest(),
                    'output_sha256': hashlib.sha256(payload).hexdigest(),
                    'payload_executed': False,
                }, sort_keys=True).encode()
                return JobResult(True, 'finished: catmio-obf layers unpacked exactly; original source delivered',
                                 payload, 'catlog_result.lua',
                                 [('recovery_audit.json', meta)] if len(meta) <= max_output - len(payload) else [],
                                 time.monotonic() - started)
    if engine in (None, 'envlog', 'generic'):
        audited = await asyncio.to_thread(_audited_result, source, max_output=max_output, started=started)
        if audited is not None and audited.ok:
            return audited
        if engine != 'generic':
            import json
            from catlog.public_chain import resolve
            public_url = ''
            if audited is not None:
                try:
                    audit = json.loads(dict(audited.recovered).get('recovery_audit.json', b'{}'))
                    public_url = audit.get('public_loader_url', '')
                except (ValueError, TypeError):
                    pass

            chain = await resolve(source, timeout=max(0, timeout-(time.monotonic()-started)),
                                  max_output=max_output,
                                  http_enabled=child_environment(timeout)['CATLOG_HTTP']=='on',
                                  public_url=public_url, fallback=audited.output if audited else None)
            if chain is not None:
                report = json.dumps(chain.metadata, sort_keys=True).encode()
                extras = [('recovery_audit.json', report)] if len(report)+len(chain.output or b'') <= max_output else []


                room = max_output - len(chain.output or b'') - sum(len(b) for _, b in extras)
                for name, blob in getattr(chain, 'extras', []):
                    if room >= len(blob):
                        extras.append((name, blob))
                        room -= len(blob)
                unfinished_chain = JobResult(chain.ok, chain.status, chain.output,
                                 'catlog_result.lua' if chain.output else '', extras, time.monotonic()-started)
                if chain.ok:
                    return unfinished_chain
        if audited is not None:
            return audited
    selected = detect(source.decode('utf-8', 'replace'))
    if engine == 'generic': selected = 'generic'
    elif selected not in {'orvyn', 'volt', 'generic'}: selected = engine or selected
    remaining = timeout - (time.monotonic() - started)
    if remaining <= 0:
        return JobResult(False, 'execution time limit reached during static recovery', None, '', [], time.monotonic()-started)
    result = await _run_job(source, timeout=max(1, int(remaining)), max_output=max_output, name=name,
                            engine=engine, runtime_bin=runtime_bin, lute_bin=lute_bin,
                            stellar_post=stellar_post, extra_args=extra_args)


    if selected == 'prom' and timeout - (time.monotonic() - started) >= 3:
        # the static unpacker gives cleaner source when it succeeds, but it
        # silently loses code on stronger presets: keep whichever shows more
        traced = await _run_job(source, timeout=max(1, int(timeout - (time.monotonic() - started))),
                                max_output=max_output, name=name, engine='envlog', runtime_bin=runtime_bin,
                                lute_bin=lute_bin, stellar_post=stellar_post)
        if traced.output and (not result.output or _literals(traced.output) > 1.25 * _literals(result.output)):
            result = traced
    if (selected == 'envlog' and not result.output and result.status != 'script compilation failed'
            and timeout - (time.monotonic() - started) >= 3):
        legacy = await _run_job(source, timeout=max(1, int(timeout - (time.monotonic() - started))),
                                max_output=max_output, name=name, engine=engine, runtime_bin=runtime_bin,
                                lute_bin=lute_bin, stellar_post=stellar_post, extra_args=extra_args, legacy=True)
        if legacy.output:
            result = legacy
    if selected == 'envlog' and not result.output and unfinished_chain is not None:
        return unfinished_chain

    if selected == 'envlog':
        for stage_name, blob in result.recovered:
            if not re.fullmatch(r'stage_[0-9]{3}\.lua', stage_name):
                continue
            audited = await asyncio.to_thread(_audited_result, blob, max_output=max_output,
                                               started=started, captured_stage=stage_name)
            if audited is not None and audited.output and (
                    audited.ok
                    or not result.output


                    or ((audited.metadata or {}).get('exact_specimen_match')
                        and len(audited.output) > len(result.output or b''))):
                return audited


    budget = timeout - (time.monotonic() - started)

    # packed/escaped-source heuristic for the static rescue path: the
    # backslash byte is built with bytes((92,)) and the classes avoid
    # backslash escapes entirely, so the pattern survives hand-serialisation
    _bs = bytes((92,))
    candidates_likely = bool(
        re.search(re.escape(_bs) + rb"[0-9xu]", source)
        or re.search(rb"(?:loadstring|load)[ ]*[(]", source)
        or re.search(rb"[A-Za-z0-9+/=_-]{64,}", source))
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
