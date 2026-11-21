"""Deployment checks for the Lune-backed CatLog runtime."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

import binpath

ROOT = Path(__file__).resolve().parent.parent


def _lune_path():
    return Path(os.environ.get('LUNE_BIN', str(ROOT / '.lune/bin/lune')))


def problems():
    """Why `.l` cannot run right now — empty list means it works.

    The engine runs samples directly under Lune with hard resource limits and
    a wall-clock timeout (no namespaces, chroot or unshare involved), so the
    only real prerequisite is the Lune binary itself. luau-compile is optional:
    the bot uses it to double-check its comment-cleaned output, and skips that
    check when the tool is absent — it never blocks `.l`.
    """
    issues = []
    lune = _lune_path()
    if not lune.is_file() or not os.access(lune, os.X_OK):
        issues.append('Lune is not installed or executable; install it at .lune/bin/lune or set LUNE_BIN')
    elif binpath.arch_problem(str(lune)):
        issues.append('Lune is ' + binpath.arch_problem(str(lune)))
    compiler = binpath.tool('luau-compile')
    compiler_ok = (os.path.isfile(compiler) and os.access(compiler, os.X_OK)
                   and not binpath.arch_problem(compiler))
    driver = ROOT / 'lune_envlogger' / 'run.luau'
    if not driver.is_file():
        issues.append('the environment logger driver is missing from this checkout')
    if issues:
        return issues
    # Probe the actual runtime with a fixed benign script. This catches a
    # broken dynamic loader, a Lune build that crashes on this CPU, or a
    # mismatched driver — not just a missing binary.
    try:
        with tempfile.TemporaryDirectory(prefix='catlog-check-') as tmp:
            sample = Path(tmp) / 'check.luau'
            sample.write_text('print("catlog preflight")\n', encoding='utf-8')
            import lune_engine
            proc = lune_engine._run_logger(lune, str(sample), 10)
    except (OSError, ValueError, subprocess.TimeoutExpired):
        return ['the Lune runtime preflight failed; check the Lune binary and its runtime libraries']
    if proc.returncode:
        return [_engine_failure(proc)]
    try:
        result = json.loads(proc.stdout)
        expected = 'print("catlog preflight")'.encode().hex()
        if (not isinstance(result, dict) or result.get('status') != 'finished'
                or expected not in result.get('events_hex', [])):
            return ['the Lune runtime did not produce a usable trace in the preflight run']
    except (ValueError, TypeError):
        return ['the Lune runtime did not produce a usable trace in the preflight run']
    if not compiler_ok:
        print('note: luau-compile not found; .l works, but the output '
              'syntax check is skipped', file=sys.stderr)
    return []


def _engine_failure(proc) -> str:
    """One actionable sentence for a failed engine probe, without host details."""
    if proc.returncode in (126, 127) or b'Exec format error' in proc.stderr:
        return ('the Lune binary could not be executed on this host; '
                'check its architecture and runtime libraries')
    return 'the Lune runtime preflight failed; check the Lune binary and its runtime libraries'
