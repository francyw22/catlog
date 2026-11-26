"""Unified entry point: detects which engine a script needs and runs it.

Two engines live in this repo:
  - envlog    lune + main.luau, the Luau environment logger / dumper
  - prom      node + v1sexy/main.js, the Prometheus deobfuscator
"""
import os
import logging
import pathlib
import re
import shutil
import signal
import subprocess
import sys
import time
import tempfile

from catlog import binpath, lune_setup, sandbox, stellar_broker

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
    """Return 'prom' or 'envlog' for the given script source."""
    head = src[:20000]

    # The wrapper is the one structure every Prometheus payload has. Without it
    # we can't distinguish output from ordinary Lua that merely mentions
    # Prometheus (its own source, for one), so fall back to the general engine.
    m = PROM_WRAPPER.search(head)
    if not m:
        return "envlog"

    # Real output opens with the wrapper; a match buried deep in a big file is
    # far more likely to be an unrelated function than the payload.
    if m.start() > 2000:
        return "envlog"

    score = 1
    if PROM_STRTABLE.search(head):
        score += 1
    if PROM_REVERSE.search(head):
        score += 2
    if PROM_WATERMARK.search(head):
        score += 2

    return "prom" if score >= 2 else "envlog"


def _kill_tree(pid: int):
    if sys.platform == "win32":
        subprocess.run(["taskkill", "/F", "/T", "/PID", str(pid)], capture_output=True)
    else:
        try:
            os.killpg(os.getpgid(pid), signal.SIGKILL)
        except ProcessLookupError:
            pass


def _spawn(cmd, cwd, timeout, env=None):
    kwargs = {}
    if sys.platform == "win32":
        kwargs["creationflags"] = subprocess.CREATE_NEW_PROCESS_GROUP
    else:
        kwargs["start_new_session"] = True

    # Child stdout can be attacker-controlled: spool to a capped regular file
    # (the sandbox applies RLIMIT_FSIZE) rather than an unbounded memory pipe.
    with tempfile.TemporaryFile() as log_file:
        try:
            proc = subprocess.Popen(cmd, cwd=str(cwd), env=env, stdin=subprocess.DEVNULL,
                                    stdout=log_file, stderr=subprocess.STDOUT, **kwargs)
        except OSError:
            return 127, ("Unable to start the selected runtime. Check its CPU architecture "
                         "and system loader; on Android use the Debian/proot installer.")
        try:
            proc.wait(timeout=timeout)
        except subprocess.TimeoutExpired:
            _kill_tree(proc.pid)
            proc.wait()
            return None, "timeout"
        finally:
            if sys.platform != "win32":
                try: os.killpg(proc.pid, signal.SIGKILL)
                except ProcessLookupError: pass
        log_file.seek(0)
        log = log_file.read(1024 * 1024).decode('utf-8', 'replace')
        return proc.returncode, log



def run(in_path: pathlib.Path, out_path: pathlib.Path, engine=None,
        timeout=100, extra_args=(), lute_bin=None, stellar_post=None):
    """Run the appropriate engine. Returns (ok, reason, took, engine)."""
    src = in_path.read_text(encoding="utf-8", errors="ignore")
    engine = engine or detect(src)

    started = time.perf_counter()
    try:
        old_stat = out_path.stat()
        old_output = (old_stat.st_ino, old_stat.st_size, old_stat.st_mtime_ns)
    except FileNotFoundError:
        old_output = None

    if engine == "prom":
        # The Node engine does not yet have a tested isolated worker. Never
        # silently execute public submissions in the bot process environment.
        return False, "Prometheus is disabled until its isolated worker is available.", time.perf_counter() - started, engine
    else:
        lune_path = pathlib.Path(LUNE)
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
            with tempfile.TemporaryDirectory(prefix="catlog_secure_") as td:
                work = pathlib.Path(td)
                sandbox.stage(work)
                (work / 'input.lua').write_bytes(in_path.read_bytes())
                cmd = sandbox.command(work, lune_path, 'input.lua', 'output.lua')
                enabled = stellar_post if stellar_post is not None else os.environ.get("CATMIO_STELLAR_POST") == "1"
                code, log = _spawn(cmd, cwd=work, timeout=timeout, env=sandbox.environment(timeout, bool(enabled)))
                result = sandbox.read_regular(work / 'output.lua')
                if enabled and "STELLAR BROKER QUEUED" in log and result is not None:
                    body = sandbox.read_regular_at(work, 'core/misc/stellar_post.json', stellar_broker.MAX_BODY)
                    link = stellar_broker.submit(body or b'')
                    if link:
                        result += ('\nprint("Stellar result: ' + link + '")\n').encode('ascii')
                    else:
                        log += "\nStellar broker could not submit the result.\n"
                if result is not None:
                    out_path.write_bytes(result)
        except OSError:
            return False, "Secure worker could not be prepared; execution refused.", time.perf_counter() - started, engine
        if code == 189 or "SECURE SANDBOX UNAVAILABLE:" in log:
            return False, "Secure sandbox unavailable; execution refused.", time.perf_counter() - started, engine

    if code is None:
        # The tracer can save a useful partial file before the external
        # deadline (for example while finalizing lingering tasks). Do not
        # mistake an old file for output from this run.
        if engine == "envlog":
            try:
                current = out_path.stat()
                identity = (current.st_ino, current.st_size, current.st_mtime_ns)
                if current.st_size > 0 and identity != old_output:
                    return False, INCOMPLETE_TRACE, timeout, engine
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
    if engine == "envlog" and ("COROUTINE ERROR:" in log or "TASK LIMIT REACHED:" in log
                               or "FUNCTION BODY NOT OBSERVED:" in log):
        return False, INCOMPLETE_TRACE, took, engine
    if engine == "envlog" and "run status: script compilation failed" in log:
        return False, "Script compilation failed.", took, engine

    # The Luau engine signals failure in-band by prefixing the output file.
    if engine == "envlog":
        head = out_path.read_text(errors="ignore")[:6]
        if head.startswith("--err"):
            reason = out_path.read_text(errors="ignore")[5:].strip()
            return False, reason[:300] or "engine error", took, engine
        trace = out_path.read_text(errors="ignore")
        if re.search(r"(?m)^\s*-- (?:timed out after|terminated |file size limit)", trace):
            return False, INCOMPLETE_TRACE, took, engine

    return True, None, took, engine


def main():
    args = sys.argv[1:]
    if not args:
        print("usage: python router.py <input.lua> [out.lua] [--prom|--envlog] [engine args...]")
        return 1

    engine = None
    rest = []
    for a in args:
        if a == "--prom":
            engine = "prom"
        elif a == "--envlog":
            engine = "envlog"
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
    print(f"[{used}] failed after {took:.2f}s: {reason}")
    return 1


if __name__ == "__main__":
    sys.exit(main())
