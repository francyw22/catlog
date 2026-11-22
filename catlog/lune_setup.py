"""Deployment checks for the Lune-backed Aspect runtime.

The preflight mirrors what a real job does: the Kestrel engine
(``catlog/kestrel.luau``) is run through Lune on a fixed benign sample inside a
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
ENGINE = ROOT / 'catlog' / 'kestrel.luau'
APIDUMP = ROOT / 'catlog' / 'core' / 'io' / 'apidump.json'

# A fixed benign sample: the preflight asserts its observed line lands in the
# dump, so a Lune build that crashes on this CPU or a mismatched engine is
# caught here, at startup, instead of on the first `.l`.
SAMPLE = 'local p=Instance.new("Part"); p.Name="catlog_preflight"; print(p.Name)\n'


def _lune_path():
    return Path(os.environ.get('LUNE_BIN', str(ROOT / '.lune/bin/lune')))


def _elf_interpreter(path: str) -> str | None:
    """The PT_INTERP string of an ELF binary, or None if there is none/not ELF.

    A dynamic binary names its dynamic loader here. When that path does not
    exist on this host, exec() fails with ENOENT or ENOEXEC *before* any code
    runs, and the generic message would hide the actual fix.
    """
    try:
        with open(path, 'rb') as f:
            head = f.read(64)
            if len(head) < 64 or head[:4] != b'\x7fELF' or head[16:17] == b'\x03':
                return None                      # not ELF, or ELF shared object
            phoff = int.from_bytes(head[32:40], 'little')
            phentsize = int.from_bytes(head[54:56], 'little')
            phnum = int.from_bytes(head[56:58], 'little')
            if not phoff or not phentsize or not phnum or phnum > 64:
                return None
            f.seek(phoff)
            for _ in range(phnum):
                ph = f.read(phentsize)
                if len(ph) < 8:
                    return None
                if int.from_bytes(ph[:4], 'little') == 3:        # PT_INTERP
                    off = int.from_bytes(ph[8:16], 'little')
                    f.seek(off)
                    return f.read(64).split(b'\x00')[0].decode('ascii', 'replace')
    except (OSError, ValueError):
        return None
    return None


def _loader_problem(lune: Path) -> str | None:
    """'the Lune binary needs X, which this host does not have' — or None."""
    interp = _elf_interpreter(str(lune))
    if interp is None:
        return None
    if not Path(interp).exists():
        if 'ld-linux' in interp or 'ld.so' in interp:
            return ('the Lune binary is a glibc build whose loader ({}) this '
                    'host does not have; on Termux compile it with '
                    'scripts/install_termux.sh, or use a binary built for '
                    'this libc'.format(interp))
        return ('the Lune binary needs {} as its loader, which this host '
                'does not have'.format(interp))
    return None


def problems():
    """Why `.l` cannot run right now — empty list means it works.

    The engine runs the Kestrel dumper directly under Lune with hard resource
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
    loader = _loader_problem(lune) if lune.is_file() else None
    if loader:
        issues.append(loader)
    if not ENGINE.is_file():
        issues.append('the Kestrel engine (catlog/kestrel.luau) is missing from this checkout')
    if not APIDUMP.is_file():
        issues.append('the Roblox API dump (catlog/core/io/apidump.json) is missing from this checkout')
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
            # The exact environment the bot's runner builds for a real `.l`
            # job — including the LUNE_LUAU_JIT=0 decision — so a "ready"
            # preflight is a statement about the real code path, not about a
            # probe that runs under different conditions.
            proc = subprocess.run(
                cmd, cwd=str(work),
                env={'PATH': os.environ.get('PATH', '/usr/bin:/bin'),
                     'LUNE_LUAU_JIT': '0'},
                timeout=60, stdin=subprocess.DEVNULL,
                stdout=subprocess.PIPE, stderr=subprocess.PIPE)
            if proc.returncode:
                return [_engine_failure(proc)]
            # Read inside the with: the throwaway directory (and the dump in
            # it) is deleted the moment it exits.
            try:
                result = (work / 'result.lua').read_text(encoding='utf-8', errors='replace')
            except OSError:
                return ['the Kestrel engine did not write its output in the preflight run']
            if 'catlog_preflight' not in result:
                return ['the Kestrel engine did not produce a usable dump in the preflight run']
    except subprocess.TimeoutExpired:
        return ['the Lune runtime hung during the preflight run; check the binary '
                'for this host and CPU']
    except (OSError, ValueError) as exc:
        # exec() itself failing (ENOENT/ENOEXEC) means the binary's loader or
        # its runtime libraries are missing on this host.
        if getattr(exc, 'errno', None) in (2, 8) and not loader:
            return [_loader_or_exec_failure()]
        return ['the Lune runtime preflight failed; check the Lune binary and its '
                'runtime libraries']
    if not compiler_ok:
        print('note: luau-compile not found; .l works, but the output '
              'syntax check is skipped', file=sys.stderr)
    return []


def _loader_or_exec_failure() -> str:
    """Exec could not even start the binary: loader/libc mismatch, in words."""
    return ('the Lune binary could not be started on this host — its loader or '
            'runtime libraries are missing; on Termux the official glibc '
            'release cannot run (Bionic), so compile it with '
            'scripts/install_termux.sh, on other hosts use a build matching '
            'your libc')


def _engine_failure(proc) -> str:
    """One actionable sentence for a failed engine probe, without host details."""
    if proc.returncode in (126, 127) or b'Exec format error' in proc.stderr:
        return ('the Lune binary could not be executed on this host; '
                'check its architecture and runtime libraries')
    if proc.stderr.strip():
        # The binary started and spoke: its own crash reason (first line,
        # length-capped) beats our generic sentence.
        first = proc.stderr.decode('utf-8', 'replace').strip().splitlines()[0]
        return 'the preflight engine run failed: {}'.format(first[:160])
    if proc.returncode < 0:
        # A negative status is a signal death. No stderr means this is not
        # a Rust panic (those always print) but a native trap — SIGTRAP
        # and friends come from brk/ud2 instructions in native code. The
        # binary itself already ran --version fine to get here, so "not
        # built for this host" would be a wrong diagnosis; name the
        # signal and hand the user the bisector.
        return ('the Lune binary died with signal {} running the engine '
                '(a native crash — not a script error and not a loader '
                'problem; run scripts/diagnose_lune.sh to find which '
                'library traps on this host)'.format(-proc.returncode))
    return ('the Lune binary exited with status {} during the preflight '
            'run; it is likely not built for this host or libc'.format(
                proc.returncode))
