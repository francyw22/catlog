"""Deployment checks for the Lune-backed Aspect runtime.

The preflight mirrors what a real job does: the Aspect engine
(``aspect/4sp3ct.luau``) is run through Lune on a fixed benign sample inside a
throwaway directory with the same argv shape, cwd and environment the bot's
runner uses. A probe that only checks ``lune --version`` would pass while every
dump fails, so the probe is the real path.
"""
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

import binpath

ROOT = Path(__file__).resolve().parent.parent
ENGINE = ROOT / 'aspect' / '4sp3ct.luau'
APIDUMP = ROOT / 'aspect' / 'core' / 'io' / 'apidump.json'

# A fixed benign sample: the preflight asserts its observed line lands in the
# dump, so a Lune build that crashes on this CPU or a mismatched engine is
# caught here, at startup, instead of on the first `.l`.
SAMPLE = 'local p=Instance.new("Part"); p.Name="catlog_preflight"; print(p.Name)\n'


def _lune_path():
    return Path(os.environ.get('LUNE_BIN', str(ROOT / '.lune/bin/lune')))


def problems():
    """Why `.l` cannot run right now — empty list means it works.

    The engine runs the Aspect dumper directly under Lune with hard resource
    limits and a wall-clock timeout (no namespaces, chroot or unshare
    involved), so the only real prerequisite is the Lune binary itself plus
    the engine files. luau-compile is optional: the bot uses it to
    double-check its comment-cleaned output, and skips that check when the
    tool is absent — it never blocks `.l`.
    """
    issues = []
    lune = _lune_path()
    if not lune.is_file() or not os.access(lune, os.X_OK):
        issues.append('Lune is not installed or executable; install it at .lune/bin/lune or set LUNE_BIN')
    else:
        arch = binpath.arch_problem(str(lune))
        if arch:
            issues.append('Lune is ' + arch)
    if not ENGINE.is_file():
        issues.append('the Aspect engine (aspect/4sp3ct.luau) is missing from this checkout')
    if not APIDUMP.is_file():
        issues.append('the Roblox API dump (aspect/core/io/apidump.json) is missing from this checkout')
    compiler = binpath.tool('luau-compile')
    compiler_ok = (os.path.isfile(compiler) and os.access(compiler, os.X_OK)
                   and not binpath.arch_problem(compiler))
    if issues:
        return issues
    # Probe the actual runtime with the real engine on a fixed benign script,
    # the same way the bot's runner does. This catches a broken dynamic
    # loader, a Lune build that crashes on this CPU, or a mismatched engine —
    # not just a missing binary.
    try:
        with tempfile.TemporaryDirectory(prefix='catlog-check-') as tmp:
            work = Path(tmp)
            (work / 'core' / 'io').mkdir(parents=True)
            (work / 'core' / 'misc').mkdir(parents=True)
            os.symlink(APIDUMP, work / 'core' / 'io' / 'apidump.json')
            sample = work / 'check.lua'
            sample.write_text(SAMPLE, encoding='utf-8')
            cmd = [str(lune), 'run', str(ENGINE), 'check.lua', 'result.lua']
            proc = subprocess.run(
                cmd, cwd=str(work),
                env={'PATH': os.environ.get('PATH', '/usr/bin:/bin')},
                timeout=60, stdin=subprocess.DEVNULL,
                stdout=subprocess.PIPE, stderr=subprocess.PIPE)
            if proc.returncode:
                return [_engine_failure(proc)]
            # Read inside the with: the throwaway directory (and the dump in
            # it) is deleted the moment it exits.
            try:
                result = (work / 'result.lua').read_text(encoding='utf-8', errors='replace')
            except OSError:
                return ['the Aspect engine did not write its output in the preflight run']
            if 'catlog_preflight' not in result:
                return ['the Aspect engine did not produce a usable dump in the preflight run']
    except (OSError, ValueError, subprocess.TimeoutExpired):
        return ['the Lune runtime preflight failed; check the Lune binary and its runtime libraries']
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
