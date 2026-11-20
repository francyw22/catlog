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
        # Lune — not a successful unshare /bin/true. The runner tries full
        # isolation first and automatically falls back to resource limits when
        # the kernel refuses namespaces (UserLAnd/PRoot), so the preflight only
        # fails when neither mode can run the sample.
        try:
            with tempfile.TemporaryDirectory(prefix='catlog-check-') as tmp:
                sample = Path(tmp) / 'check.luau'
                sample.write_text('print("catlog preflight")\n', encoding='utf-8')
                env = dict(os.environ, CATLOG_LUNE_TIMEOUT='10')
                env.pop('DISCORD_TOKEN', None)
                check = subprocess.run([str(ROOT / 'tools/run_lune_isolated.sh'), str(sample)],
                                       stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                                       env=env, timeout=30)
            result = json.loads(check.stdout) if check.returncode == 0 else {}
            expected = 'print("catlog preflight")'.encode().hex()
            if (not isinstance(result, dict) or result.get('status') != 'finished'
                    or expected not in result.get('events_hex', [])):
                issues.append(_runner_failure(check.stderr))
        except (OSError, subprocess.TimeoutExpired, ValueError, TypeError):
            issues.append('isolated Lune preflight failed; check namespaces, mounts and runtime libraries')
    return issues


def isolation_warning():
    """Safety warning to show at startup when the reduced-safety mode is live.

    The runner always uses the most protective mode this kernel allows and
    falls back automatically when the kernel refuses namespaces (UserLAnd,
    PRoot). That fallback is one accident away from the host, so an operator
    should know at startup when it is the only mode available.
    """
    try:
        with tempfile.TemporaryDirectory(prefix='catlog-check-') as tmp:
            sample = Path(tmp) / 'check.luau'
            sample.write_text('print("catlog preflight")\n', encoding='utf-8')
            env = dict(os.environ, CATLOG_LUNE_TIMEOUT='10')
            env.pop('DISCORD_TOKEN', None)
            check = subprocess.run([str(ROOT / 'tools/run_lune_isolated.sh'), str(sample)],
                                   stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                                   env=env, timeout=30)
        return b'CATLOG_UNISOLATED_FALLBACK' in check.stderr
    except (OSError, subprocess.TimeoutExpired):
        return False


def _runner_failure(stderr: bytes) -> str:
    """One actionable sentence for a failed preflight, without host details."""
    text = stderr.decode('utf-8', 'replace')
    if 'startup probe' in text:
        return ('the isolated runtime started but its engine failed a startup check; '
                'verify the Lune binary and its runtime libraries for this CPU')
    if 'namespace was not isolated' in text or 'cannot inspect' in text:
        return ('this kernel does not provide usable namespaces and the reduced-safety '
                'fallback was disabled with CATLOG_STRICT_ISOLATION=1; remove it to run '
                'with resource limits only, or use a host with real namespaces')
    return 'isolated Lune preflight failed; check namespaces, mounts and runtime libraries'
