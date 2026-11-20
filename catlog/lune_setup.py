"""Deployment checks for the Lune-backed CatLog runtime."""
import os
from pathlib import Path
import shutil
import subprocess
import sys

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
        # A cheap preflight; the actual runner still fails closed if mounts or
        # namespace creation are forbidden by the deployment's container policy.
        try:
            check = subprocess.run(['unshare', '--user', '--map-root-user', '--mount', '--net',
                                    '--pid', '--fork', '/bin/true'], stdout=subprocess.DEVNULL,
                                   stderr=subprocess.DEVNULL, timeout=5)
            if check.returncode:
                issues.append('Linux user/network/PID namespaces are unavailable')
        except (OSError, subprocess.TimeoutExpired):
            issues.append('Linux namespace preflight failed')
    return issues
