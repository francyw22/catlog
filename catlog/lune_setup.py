"""Deployment checks for the Lune-backed CatLog runtime."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

import binpath

ROOT = Path(__file__).resolve().parent.parent


def problems():
    issues = []
    if sys.platform != 'linux':
        issues.append('the isolated Lune runner requires Linux namespaces and chroot')
    lune = Path(os.environ.get('LUNE_BIN', str(ROOT / '.lune/bin/lune')))
    if not lune.is_file() or not os.access(lune, os.X_OK):
        issues.append('Lune is not installed or executable; install it at .lune/bin/lune or set LUNE_BIN')
    elif binpath.arch_problem(str(lune)):
        issues.append('Lune is ' + binpath.arch_problem(str(lune)))
    compiler = binpath.tool('luau-compile')
    if not os.path.isfile(compiler) or not os.access(compiler, os.X_OK):
        issues.append('luau-compile is not installed or executable')
    elif binpath.arch_problem(compiler):
        issues.append('luau-compile is ' + binpath.arch_problem(compiler))
    for name in ('unshare', 'mount', 'prlimit', 'timeout'):
        if not shutil.which(name):
            issues.append(name + ' is required by the isolated Lune runner')
    if not os.access('/usr/sbin/chroot', os.X_OK):
        issues.append('chroot is required by the isolated Lune runner')
    if not issues:
        # Probe the actual runner, including mounts, chroot, dynamic loader and
        # Lune, rather than accepting a successful unshare /bin/true as proof.
        try:
            with tempfile.TemporaryDirectory(prefix='catlog-check-') as tmp:
                sample = Path(tmp) / 'check.luau'
                sample.write_text('print("catlog preflight")\n', encoding='utf-8')
                env = dict(os.environ, CATLOG_LUNE_TIMEOUT='10')
                env.pop('DISCORD_TOKEN', None)
                check = subprocess.run([str(ROOT / 'tools/run_lune_isolated.sh'), str(sample)],
                                       stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                                       env=env, timeout=15)
            result = json.loads(check.stdout) if check.returncode == 0 else {}
            expected = 'print("catlog preflight")'.encode().hex()
            if (not isinstance(result, dict) or result.get('status') != 'finished'
                    or expected not in result.get('events_hex', [])):
                issues.append('isolated Lune preflight failed; check namespaces, mounts and runtime libraries')
        except (OSError, subprocess.TimeoutExpired, ValueError, TypeError):
            issues.append('isolated Lune preflight failed; check namespaces, mounts and runtime libraries')
    return issues
