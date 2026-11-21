"""Bridge CatLog to the independent Lune logger.

The result is an observed trace, not recovered original source. Fail closed
when the runtime is unavailable; never execute a sample outside Lune.

The logger process is spawned directly from Python (exec, never a shell) with
a reduced environment, the job's private working directory, hard resource
limits and a wall-clock timeout. It stays in the caller's process group so a
timeout kill reaches it. The environment logger itself mocks the Roblox API
and exposes no host filesystem or network API to the script.
"""
import json
import os
from pathlib import Path
import resource
import signal
import subprocess
import sys
import tempfile
from functools import partial

import traceout

ROOT = Path(__file__).resolve().parent.parent
DRIVER = ROOT / 'lune_envlogger' / 'run.luau'
MAX_PROTOCOL = 20 * 1024 * 1024
# Android/Bionic host (Termux). /system/bin/sh exists only on Android; the
# flag drives the platform-specific part of _apply_limits and is patchable
# in tests.
_IS_ANDROID = Path('/system/bin/sh').is_file()


def _lune_bin() -> Path:
    return Path(os.environ.get('LUNE_BIN', str(ROOT / '.lune/bin/lune')))


def _apply_limits(cpu_cap: int):
    """preexec_fn: hard resource limits for the logger and everything it spawns.

    Runs between fork and exec in the child, so only async-signal-safe usage
    belongs here. The address-space cap bounds memory for runaway expansions,
    RLIMIT_AS
    the CPU cap kills busy loops the wall-clock timeout would only catch
    later, and the file-size cap bounds anything the process writes.

    RLIMIT_AS is set only on non-Android Linux. Bionic's allocator reserves
    address space the cap cannot foresee, so a 1 GiB RLIMIT_AS aborts the
    engine at startup on Termux before the first Luau opcode runs; there the
    memory budget is carried by the CPU cap, the file-size cap, the wall-clock
    timeout and the protocol size limit instead. NPROC is likewise a no-op on
    Android (each app uid sees only its own processes; getrlimit returns a
    value already at/above the kernel's per-uid max).
    """
    android = _IS_ANDROID
    def apply():
        if not android:
            resource.setrlimit(resource.RLIMIT_AS, (1024 ** 3, 1024 ** 3))
        resource.setrlimit(resource.RLIMIT_CPU, (cpu_cap, cpu_cap))
        resource.setrlimit(resource.RLIMIT_FSIZE, (20 * 1024 ** 2, 20 * 1024 ** 2))
        if not android:
            resource.setrlimit(resource.RLIMIT_NPROC, (64, 64))
    apply.__wrapped_android__ = android
    return apply


def _run_logger(lune: Path, input_path: str, timeout: int, extra_env=None,
                events_file: str | None = None):
    """Run the logger once: direct exec, no shell anywhere in the command line."""
    # PATH is inherited (not secret, and Termux lives at /data/data/...),
    # everything else is dropped: no tokens, proxies or home paths leak in.
    env = {'PATH': os.environ.get('PATH', '/usr/bin:/bin')}
    if extra_env:
        env.update(extra_env)
    # Resolve before spawning: the child changes directory, so a relative
    # engine path (or sample path) would stop resolving after the exec.
    lune, input_path = Path(lune).resolve(), os.path.abspath(input_path)
    cmd = [str(lune), 'run', str(DRIVER), input_path]
    if events_file:
        # Incremental mirror of the trace: one hex event per line, written
        # as the run goes, so a crash cannot erase what was already seen.
        cmd.append('--events-file=' + os.path.abspath(events_file))
    return subprocess.run(
        cmd,
        cwd=os.path.dirname(input_path) or '.',
        env=env, timeout=timeout + 10,
        stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
        preexec_fn=_apply_limits(timeout + 2))


def _mirror_events(events_file: Path, max_bytes: int = MAX_PROTOCOL) -> list[str] | None:
    """Events mirrored to disk by the driver, or None when there is nothing.

    Each line is one hex-encoded event, written as it was emitted. A partial
    last line (crash mid-write) is dropped. This is only the crash-recovery
    path; the JSON protocol on stdout remains the source of truth.
    """
    try:
        data = events_file.read_text(encoding='utf-8', errors='replace')
    except OSError:
        return None
    # An append interrupted by a crash leaves a torn final line: the file
    # does not end with the newline every complete write adds. Drop it.
    if data and not data.endswith('\n'):
        data = data.rsplit('\n', 1)[0]
    events = []
    total = 0
    for line in data.splitlines():
        line = line.strip()
        if not line:
            continue
        try:
            text = bytes.fromhex(line).decode('utf-8', 'replace')
        except ValueError:
            continue                     # not hex at all: garbage write
        total += len(text)
        if total > max_bytes:
            break
        events.append(text)
    return events or None


def deobfuscate(input_path, source, out_path, args):
    del source  # Preserve the input bytes exactly as provided to the Lune driver.
    unsupported = [name for name in ('studio', 'http', 'input_text', 'executor',
                                    'cfg', 'keep_harness', 'allow_external')
                   if getattr(args, name, None)]
    if unsupported or (getattr(args, 'budget', None) not in (None, args.timeout)):
        raise SystemExit('Lune logger does not support the requested legacy options: ' +
                         ', '.join('--' + n.replace('_', '-') for n in (unsupported or ['budget'])))
    timeout = int(args.timeout)
    if not 1 <= timeout <= 3600:
        raise SystemExit('timeout must be between 1 and 3600 seconds')
    # The sidecar lives next to the output, shares its lifetime, and is
    # removed below whether the run succeeded or not.
    events_file = Path(out_path).with_name(Path(out_path).name + '.events')
    try:
        events_file.unlink()
    except OSError:
        pass
    try:
        proc = _run_logger(_lune_bin(), input_path, timeout, events_file=str(events_file))
    except subprocess.TimeoutExpired:
        proc = None
    except OSError:
        # The engine binary itself is missing or not executable here.
        print('[*] environment logger did not return a complete trace', file=sys.stderr)
        Path(out_path).write_text('', encoding='utf-8')
        return out_path
    if getattr(args, 'raw', None):
        Path(args.raw).write_bytes(proc.stdout[:MAX_PROTOCOL] if proc else b'')
    # Wall-clock timeout (proc None), GNU timeout's 124, SIGKILL, and SIGXCPU
    # from the CPU rlimit all mean the same thing: the budget ran out.
    timed_out = proc is None or proc.returncode in (124, 137, 152,
                                                    -signal.SIGXCPU, -signal.SIGKILL)
    crashed = proc is not None and proc.returncode not in (0,)
    raw = proc.stdout[:MAX_PROTOCOL + 1] if proc else b''
    result = None
    try:
        if proc is None or proc.returncode or len(raw) > MAX_PROTOCOL:
            raise ValueError('logger process failed')
        result = json.loads(raw)
        if result.get('version') != 1:
            raise ValueError('invalid protocol')
    except (ValueError, TypeError, KeyError, UnicodeError):
        result = None
    # A dead logger used to mean "no trace at all". The mirrored events on
    # disk are still everything the run observed before dying, so deliver
    # them as a partial trace instead of an empty file.
    events = None
    status = error = None
    chunks: list[bytes] = []
    if result is not None:
        try:
            def array(name):
                value = result[name]
                if value == {}:  # Lune serde encodes empty Luau tables as objects.
                    return []
                if not isinstance(value, list):
                    raise ValueError('invalid protocol array')
                return value
            events = [bytes.fromhex(item).decode('utf-8', 'replace') for item in array('events_hex')]
            chunks = [bytes.fromhex(item) for item in array('chunks_hex')]
            status = result['status']
            error = bytes.fromhex(result['error_hex']).decode('utf-8', 'replace')
        except (ValueError, TypeError, KeyError, UnicodeError):
            result = None
    if result is None:
        if timed_out:
            print('[*] environment logger timed out before completing the trace', file=sys.stderr)
            status = 'timeout'
        elif crashed:
            print('[*] run status: aborted: the runtime died during the run '
                  '(trace recovered from the events mirror)', file=sys.stderr)
            status = 'runtime_crash'
        else:
            print('[*] environment logger did not return a complete trace', file=sys.stderr)
            status = 'incomplete'
        events = _mirror_events(events_file)
        if events:
            print('[*] recovered %d events from the events mirror' % len(events), file=sys.stderr)
    # Captured loadstring arguments are raw bytes, not necessarily valid source.
    if getattr(args, 'chunks', None):
        folder = Path(args.chunks)
        folder = folder if folder.is_absolute() else Path.cwd() / folder
        folder.mkdir(parents=True, exist_ok=True)
        for i, chunk in enumerate(chunks, 1):
            (folder / f'{i:02d}_chunk.bin').write_bytes(chunk)
    if getattr(args, 'recover', False) and chunks:
        folder = Path(out_path).with_suffix('').with_name(Path(out_path).stem + '.recovered')
        folder.mkdir(parents=True, exist_ok=True)
        for i, chunk in enumerate(chunks, 1):
            (folder / f'{i:02d}_loadstring.bin').write_bytes(chunk)
    if result is not None:
        if status == 'script_error':
            print('[*] run status: script error: ' + (error or '').replace('\n', ' ')[:500], file=sys.stderr)
        elif status == 'compile_error':
            print('[*] run status: script compilation failed', file=sys.stderr)
        elif status != 'finished':
            print('[*] run status: aborted: Lune logger stopped before completion', file=sys.stderr)
        elif result.get('callback_errors') or result.get('pending_tasks'):
            print('[*] run status: aborted: callbacks failed or tasks remain pending', file=sys.stderr)
        else:
            print('[*] run status: finished', file=sys.stderr)
    text = ''
    if events:
        text = traceout.header(input_path) + '\n'.join(events) + '\n'
        text = traceout.render(text, args, preamble=False)
    Path(out_path).write_text(text, encoding='utf-8')
    try:
        events_file.unlink()
    except OSError:
        pass
    return out_path
