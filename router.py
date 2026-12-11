"""Unified entry point: detects which engine a script needs and runs it.

Two engines live in this repo:
  - envlog    lune + main.luau, the Luau environment logger / dumper
  - prom      node + v1sexy/main.js, the Prometheus deobfuscator
"""
import os
import logging
import json
import pathlib
import re
import shutil
import signal
import subprocess
import sys
import time

from catlog import binpath, lune_setup
from catlog.output import payload_has_code
from catlog.engines import detect as detect_engine
from catlog.process_policy import child_environment, validate_engine_args

LOG = logging.getLogger("catlog.router")
INCOMPLETE_TRACE = "Execution stopped in the simulated environment; the trace is incomplete."
STATIC_LOADER_ONLY = "Static loader recovered; an HTTP request was not executed and the result is incomplete."
ROOT = pathlib.Path(__file__).resolve().parent
V1SEXY = ROOT / "v1sexy"

_local = ("lune.exe" if sys.platform == "win32" else "lune")
_LUNE_EMBEDDED = ROOT / _local
# LUNE_BIN lets a deployment override where the runtime lives: the bundled
# binary is x86_64 Linux only, so a phone (aarch64, Termux/proot) points this
# at its own aarch64 build of the same Lune 0.8.9 release instead.
LUNE = (pathlib.Path(os.environ.get("LUNE_BIN"))
        if os.environ.get("LUNE_BIN")
        else _LUNE_EMBEDDED if _LUNE_EMBEDDED.is_file()
        else shutil.which("lune") or "lune")

TIME_RE = re.compile(r"Finished processing in ([\d.]+) seconds", re.I)

# Node prints a version banner and stack frames after the real message, so the
# last log line is almost never the useful one.
ERR_RE = re.compile(r"^(?:\w*Error|error|panic|Uncaught)\b.*", re.M)
NOISE_RE = re.compile(r"^\s*(?:at\s|\^+\s*$|Node\.js v|$)")


def _reason(log: str) -> str:
    # Lune writes a stack footer after the real failure. Reporting the last
    # line used to expose only "[Stack End]" and no useful explanation.
    low = log.lower()
    if "error requiring module" in low or "no file exists at the path" in low:
        return "Catmio could not load its runtime files. Update the complete project and restart the bot."
    if "[stack begin]" in low or "[stack end]" in low:
        return "The engine stopped before producing a file. Check the runtime and installation."
    m = ERR_RE.search(log)
    if m:
        return m.group(0).strip()[:300]
    lines = [l.strip() for l in log.splitlines()
             if l.strip() and not NOISE_RE.match(l)]
    return lines[-1][:300] if lines else "unknown error"

# Prometheus wraps the whole payload in `return(function(...)` and builds a
# string table that it then un-reverses with an ipairs loop over index pairs.
PROM_WRAPPER = re.compile(r"return\s*\(\s*function\s*\(\s*\.\.\.\s*\)", re.I)
PROM_STRTABLE = re.compile(r"local\s+\w+\s*=\s*\{\s*[\"'`\\]", re.I)
PROM_REVERSE = re.compile(r"for\s+\w+\s*,\s*\w+\s+in\s+ipairs\s*\(\s*\{\s*\{", re.I)
PROM_WATERMARK = re.compile(r"_WATERMARK\s*=", re.I)


def detect(src: str) -> str:
    return detect_engine(src)


def _kill_tree(pid: int):
    if sys.platform == "win32":
        subprocess.run(["taskkill", "/F", "/T", "/PID", str(pid)], capture_output=True)
    else:
        # The shared async runner creates its own session for the engine.
        # On Linux include descendants in other sessions before killing the bridge.
        descendants = []
        pending = [pid]
        while pending:
            parent = pending.pop()
            try:
                children = [int(value) for value in pathlib.Path(
                    f'/proc/{parent}/task/{parent}/children').read_text().split()]
            except (OSError, ValueError):
                children = []
            descendants.extend(children)
            pending.extend(children)
        for child in reversed(descendants + [pid]):
            try:
                group = os.getpgid(child)
                if group != os.getpgrp():
                    os.killpg(group, signal.SIGKILL)
                else:
                    os.kill(child, signal.SIGKILL)
            except ProcessLookupError:
                pass


def _spawn(cmd, cwd, timeout, env=None):
    kwargs = {}
    if sys.platform == "win32":
        kwargs["creationflags"] = subprocess.CREATE_NEW_PROCESS_GROUP
    else:
        kwargs["start_new_session"] = True

    try:
        proc = subprocess.Popen(
            cmd, cwd=str(cwd), env=env,
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, **kwargs,
        )
    except OSError:
        # Do not send host paths or raw exceptions to Discord. ENOENT may also
        # mean an ELF interpreter is missing even when the file is present.
        return 127, ("Unable to start the selected runtime. Check its CPU architecture "
                     "and system loader; on Android use the Debian/proot installer.")
    try:
        log, _ = proc.communicate(timeout=timeout)
    except subprocess.TimeoutExpired:
        _kill_tree(proc.pid)
        try:
            proc.communicate(timeout=5)
        except Exception:
            pass
        return None, "timeout"
    return proc.returncode, log or ""


def run(in_path: pathlib.Path, out_path: pathlib.Path, engine=None,
        timeout=100, extra_args=(), lute_bin=None, stellar_post=None):
    """Run the appropriate engine. Returns (ok, reason, took, engine)."""
    from catlog.safe_io import read_regular
    raw_source = read_regular(in_path, 4 * 1024 * 1024)
    if not raw_source:
        return False, 'input exceeds the configured size limit or is not a regular source file', 0.0, engine or 'envlog'
    static_only = False
    if engine in (None, 'envlog', 'generic'):
        from catlog.recovery import recover_source, can_recover_without_runtime
        try:
            audited = recover_source(raw_source)
        except (ValueError, OSError):
            return False, 'audited recovery unavailable', 0.0, engine or 'envlog'
        static_only = can_recover_without_runtime(raw_source)
        from catlog.public_chain import request_url
        refresh = bool(engine != 'generic' and child_environment(timeout).get('CATLOG_HTTP') == 'on'
                       and (request_url(raw_source) or (audited and audited.metadata.get('public_loader_url'))))
        if audited is not None and not refresh:
            out_path.write_bytes(audited.output)
            return audited.ok, None if audited.ok else audited.status, 0.0, engine or 'envlog'
    src = raw_source.decode('utf-8', errors='ignore')
    detected = detect(src)
    engine = detected if engine != 'generic' and detected in {'orvyn', 'volt', 'generic'} else (engine or detected)

    started = time.perf_counter()
    try:
        old_stat = out_path.stat()
        old_output = (old_stat.st_ino, old_stat.st_size, old_stat.st_mtime_ns)
    except FileNotFoundError:
        old_output = None

    if engine not in {'envlog', 'prom', 'orvyn', 'volt', 'generic'}:
        return False, 'unknown engine', 0.0, engine
    lune_path = pathlib.Path(LUNE)
    if engine == 'envlog' and not static_only:
        lune_path = pathlib.Path(LUNE)
        # A mobile-only path is often accidentally exported in a PC shell or
        # Docker container. If it is absent, use the bundled runtime only when
        # it is executable and its CPU and loader match; warn the operator.
        # Other explicit LUNE_BIN values are never silently overridden.
        if (str(lune_path) == "/opt/crock-bin/lune" and not lune_path.is_file()
                and _LUNE_EMBEDDED.is_file() and os.access(_LUNE_EMBEDDED, os.X_OK)
                and not binpath.arch_problem(str(_LUNE_EMBEDDED))
                and not lune_setup._loader_problem(_LUNE_EMBEDDED)):
            LOG.warning("LUNE_BIN points to an absent mobile container runtime; using compatible bundled Lune")
            lune_path = _LUNE_EMBEDDED
        if not lune_path.is_file() or not os.access(lune_path, os.X_OK):
            return (False, "Lune is missing or not executable. Check LUNE_BIN; "
                    "/opt/crock-bin/lune exists only inside the Debian container "
                    "after installation.", time.perf_counter() - started, engine)
        arch = binpath.arch_problem(str(lune_path))
        if arch:
            return False, "Lune is " + arch, time.perf_counter() - started, engine
        loader_problem = lune_setup._loader_problem(lune_path)
        if loader_problem:
            return False, loader_problem, time.perf_counter() - started, engine
    try:
        settings = validate_engine_args(extra_args)
    except ValueError:
        return False, 'unsupported engine setting', 0.0, engine
    cmd = [sys.executable, str(ROOT/'catlog/job_worker.py'), str(in_path.resolve()),
           str(out_path.resolve()), '--engine', engine, '--timeout', str(timeout),
           '--lune', str(lune_path.resolve())]
    if lute_bin:
        cmd += ['--lute', str(pathlib.Path(lute_bin).resolve())]
    for setting in settings:
        cmd += ['--extra', setting]
    code, log = _spawn(cmd, cwd=ROOT, timeout=timeout + 8,
                      env=child_environment(timeout, stellar_post=stellar_post, lute_bin=lute_bin))
    if code is not None:
        marker = next((line[len('CATLOG_JOB_RESULT '):] for line in log.splitlines()
                       if line.startswith('CATLOG_JOB_RESULT ')), None)
        if marker:
            try:
                report = json.loads(marker)
                status = report['status']
                # Keep the runner's stop reason, even when a partial trace
                # exists. Delivery sanitizes it before writing the Lua footer.
                return bool(report['ok']), None if report['ok'] else status, float(report['seconds']), engine
            except (ValueError, TypeError, KeyError):
                return False, 'invalid engine result', time.perf_counter() - started, engine

    if code is None:
        # The tracer can save a useful partial file before the external
        # deadline (for example while finalizing lingering tasks). Do not
        # mistake an old file for output from this run.
        if engine == "envlog":
            try:
                current = out_path.stat()
                identity = (current.st_ino, current.st_size, current.st_mtime_ns)
                if current.st_size > 0 and identity != old_output:
                    return False, "timeout", timeout, engine
            except FileNotFoundError:
                pass
        return False, "timeout", timeout, engine

    took = time.perf_counter() - started
    m = TIME_RE.search(log)
    if m:
        took = float(m.group(1))

    if code != 0 or not out_path.exists():
        return False, _reason(log), took, engine

    # The engine may exit 0 and save a partial trace even when the sandbox
    # coroutine failed. Do not label it as a completed deobfuscation.
    if engine == "envlog" and "STATIC LOADER ONLY: an HTTP request was not executed;" in log:
        return False, STATIC_LOADER_ONLY, took, engine
    if engine == "envlog" and ("COROUTINE ERROR:" in log or "TASK COROUTINE ERROR:" in log or "TASK LIMIT REACHED:" in log
                               or "FUNCTION BODY NOT OBSERVED:" in log or "REPEAT LIMIT REACHED:" in log
                               or "UNSUPPORTED DEBUG API:" in log or "UNSUPPORTED MOCK API:" in log
                               or "SIGNAL CALLBACK ERROR:" in log or "SIMULATED BACKEND API:" in log
                               or "SIMULATED ENGINE API:" in log or "ENGINE STEP LIMIT REACHED:" in log):
        return False, INCOMPLETE_TRACE, took, engine
    if engine == "envlog" and "UNVERIFIED PACKED TRACE:" in log:
        return False, "Packed source: trace completeness could not be verified.", took, engine
    if engine == "envlog" and "run status: script compilation failed" in log:
        return False, "Script compilation failed.", took, engine

    # The Luau engine signals failure in-band by prefixing the output file.
    if engine == "envlog":
        head = out_path.read_text(errors="ignore")[:6]
        if head.startswith("--err"):
            reason = out_path.read_text(errors="ignore")[5:].strip()
            return False, reason[:300] or "engine error", took, engine
        if not payload_has_code(out_path.read_bytes()):
            return False, "No executable script code was observed; no dump produced.", took, engine
        trace = out_path.read_text(errors="ignore")
        if re.search(r"(?m)^\s*-- (?:timed out after|terminated |file size limit)", trace):
            return False, INCOMPLETE_TRACE, took, engine

    return True, None, took, engine


def main():
    args = sys.argv[1:]
    if not args:
        print("usage: python router.py <input.lua> [out.lua] [--prom|--envlog|--orvyn|--volt|--generic] [engine args...]")
        return 1

    engine = None
    rest = []
    for a in args:
        if a == "--prom":
            engine = "prom"
        elif a == "--envlog":
            engine = "envlog"
        elif a == "--orvyn":
            engine = "orvyn"
        elif a == "--generic":
            engine = "generic"
        elif a == "--volt":
            engine = "volt"
        else:
            rest.append(a)

    in_path = pathlib.Path(rest[0]).resolve()
    out_path = pathlib.Path(rest[1] if len(rest) > 1 else "out.lua").resolve()
    extra = rest[2:]

    if not in_path.is_file():
        print(f"no such file: {in_path}")
        return 1

    ok, reason, took, used = run(in_path, out_path, engine=engine, extra_args=extra)
    if ok:
        print(f"[{used}] done in {took:.2f}s -> {out_path}")
        return 0
    if (reason or '').startswith('Generic static partial:'):
        print(f'[{used}] partial after {took:.2f}s: {reason}')
        archive = out_path.with_suffix('.artifacts.zip')
        if archive.is_file(): print(f'Static artifacts -> {archive}')
        return 2
    if used == 'volt' and (reason or '').startswith('Voltfuscator partial:') and out_path.is_file():
        print(f"[volt] partial after {took:.2f}s -> {out_path}: {reason}")
        return 2
    print(f"[{used}] failed after {took:.2f}s: {reason}")
    return 1


if __name__ == "__main__":
    sys.exit(main())
