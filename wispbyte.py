#!/usr/bin/env python3
"""Managed-host startup helper (X Systems / Wispbyte).

Default: install dependencies on first start, validate, then run the Discord bot.
No Discord connection until the checked final exec.

--setup: install dependencies without sudo, no bot start.
--check: check files, Python imports and Node/native availability; no engine job.
--probe: opt-in fixed engine preflight already provided by this repository.
No downloaded scripts or fixtures are executed by this helper.
"""
from __future__ import annotations
import argparse
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import platform
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
import urllib.request

ROOT = Path(__file__).resolve().parent
PYDEPS = ROOT / '.python-deps'
NODE = ROOT / '.tools' / 'node'
NODE_VERSION = '22.21.1'
NODE_SHA256 = '680d3f30b24a7ff24b98db5e96f294c0070f8f9078df658da1bce1b9c9873c88'
REQUIRED_MODULES = ('discord', 'aiohttp', 'lupa', 'networkx')


def load_file_settings():
    """Read plain KEY=value data; never source/eval a shell file or print values.

    The upstream bot reads .env before process variables, so the helper uses
    that same precedence. Use unquoted values to match the original bot parser.
    """
    path = ROOT / '.env'
    if not path.exists():
        return
    if not path.is_file() or path.is_symlink() or path.stat().st_size > 65536:
        raise RuntimeError('Invalid .env file')
    permitted = {
        'DISCORD_TOKEN', 'CHANNEL_ID', 'CHANNEL_IDS', 'CATLOG_TRUSTED_INPUTS_ONLY',
        'PREFIX', 'TIMEOUT', 'JOB_TIMEOUT', 'MAX_DL', 'MAX_INPUT_BYTES',
        'MAX_OUTPUT_BYTES', 'CONCURRENCY', 'COOLDOWN_SECONDS',
        'SUPPORT_SERVER', 'WEBSITE', 'SOURCE_REPO', 'DOCS_URL', 'EXTRA_LINKS',
        'BOT_NO_RATELIMIT', 'GUILD_ID', 'LOG_LEVEL', 'CATLOG_DAYLIMIT_DB', 'CATLOG_DIAGNOSTICS',
        'CATMIO_REPEAT_LIMIT', 'CATLOG_HTTP', 'CATLOG_FETCH', 'CATLOG_FETCH_ALLOW', 'CATLOG_FETCH_BLOCK',
    }
    loaded = {}
    for number, line in enumerate(path.read_text(encoding='utf-8').splitlines(), 1):
        line = line.strip()
        if not line or line.startswith('#'):
            continue
        key, separator, value = line.partition('=')
        key, value = key.strip(), value.strip()
        if not separator or not re.fullmatch(r'[A-Z_][A-Z0-9_]*', key):
            raise RuntimeError('Invalid .env syntax at line ' + str(number))
        if value.startswith(('"', "'")):
            raise RuntimeError('Use unquoted values in .env; line ' + str(number))
        if key == 'CATMIO_STELLAR_POST' and value != '0':
            raise RuntimeError('Keep CATMIO_STELLAR_POST=0 in .env')
        if key == 'HOOKOP_BIN' and value not in ('lute', str(ROOT / 'lute')):
            raise RuntimeError('Remove HOOKOP_BIN from .env or use lute for this Linux package')
        if key in permitted:
            loaded[key] = value
    # Apply nothing until the entire file has passed syntax checks.
    os.environ.update(loaded)


DIAGNOSTIC_PROGRAM = '\nimport asyncio,json,signal,sys,subprocess,re,resource,hashlib\nfrom pathlib import Path\nroot=Path(sys.argv[1]);sys.path.insert(0,str(root))\nprefix=\'[CATLOG-DIAG] \'\ndef emit(**data):print(prefix+json.dumps(data,sort_keys=True),flush=True)\ndef safe_stderr(data):\n    # Only called on the fixed print-only preflight, never on user jobs.\n    text=data.decode(\'utf-8\',\'replace\')[:2000]\n    text=re.sub(r\'(?:gh[pousr]_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|cfut_[A-Za-z0-9]{20,})\',\'[REDACTED]\',text)\n    text=re.sub(r\'[A-Za-z0-9_-]{20,}\\.[A-Za-z0-9_-]{6,}\\.[A-Za-z0-9_-]{20,}\',\'[REDACTED]\',text)\n    return text\ndef oom_count():\n    for path in [\'/sys/fs/cgroup/memory.events\',\'/sys/fs/cgroup/memory/memory.oom_control\']:\n        try:\n            values=dict(line.split() for line in Path(path).read_text().splitlines())\n            return int(values.get(\'oom_kill\',0))\n        except (OSError,ValueError):pass\n    return None\nbefore=oom_count()\ntry:\n    p=subprocess.run([str(root/\'lune\'),\'--version\'],stdin=subprocess.DEVNULL,stdout=subprocess.PIPE,stderr=subprocess.PIPE,timeout=10)\n    emit(stage=\'lune_version\',exit_code=p.returncode,stdout_bytes=len(p.stdout),stderr_bytes=len(p.stderr))\n    if p.returncode and p.stderr:emit(stage=\'lune_version_stderr\',text=safe_stderr(p.stderr))\n    if p.returncode:raise RuntimeError(\'lune_version_failed\')\n    from bot import runner\n    child_env=runner.child_environment(15)\n    policy_file=root/\'catlog\'/\'process_policy.py\'\n    emit(stage=\'effective_policy\',tokio_worker_threads=child_env.get(\'TOKIO_WORKER_THREADS\'),rayon_threads=child_env.get(\'RAYON_NUM_THREADS\'),policy_sha256=hashlib.sha256(policy_file.read_bytes()).hexdigest())\n    emit(stage=\'inherited_limits\',nproc=list(resource.getrlimit(resource.RLIMIT_NPROC)),address_space=list(resource.getrlimit(resource.RLIMIT_AS)),stack=list(resource.getrlimit(resource.RLIMIT_STACK)))\n    budgets={}\n    for label,path in {\n        \'pids_current\':\'/sys/fs/cgroup/pids.current\',\n        \'pids_max\':\'/sys/fs/cgroup/pids.max\',\n        \'memory_current\':\'/sys/fs/cgroup/memory.current\',\n        \'memory_max\':\'/sys/fs/cgroup/memory.max\',\n        \'pids_current_v1\':\'/sys/fs/cgroup/pids/pids.current\',\n        \'pids_max_v1\':\'/sys/fs/cgroup/pids/pids.max\',\n    }.items():\n        try:\n            value=Path(path).read_text().strip()\n            if value==\'max\' or value.isdigit():budgets[label]=value\n        except OSError:pass\n    emit(stage=\'container_budgets\',**budgets)\n    # Fixed stdlib/native-version probes only. No user-supplied code.\n    # Compare inheritance with each relevant limit applied on its own.\n    # Every mode retains all host-enforced limits; no hard limit is raised.\n    thread_code="import threading,json; t=threading.Thread(target=lambda:None); t.start(); t.join(); print(json.dumps({\'thread_created\':True}))"\n    def just_nproc():resource.setrlimit(resource.RLIMIT_NPROC,(64,64))\n    def just_as():resource.setrlimit(resource.RLIMIT_AS,(4*1024**3,4*1024**3))\n    for mode,limit in [(\'inherited\',None),(\'nproc64_only\',just_nproc),(\'as4gb_only\',just_as),(\'runner_limits\',runner._apply_limits(5))]:\n        for kind,command in [(\'python_thread\',[sys.executable,\'-c\',thread_code]),(\'lune_version\',[str(root/\'lune\'),\'--version\'])]:\n            try:\n                result=subprocess.run(command,env=child_env,stdin=subprocess.DEVNULL,stdout=subprocess.PIPE,stderr=subprocess.PIPE,timeout=6,preexec_fn=limit)\n                emit(stage=\'limit_comparison\',mode=mode,probe=kind,exit_code=result.returncode,stderr=safe_stderr(result.stderr))\n            except subprocess.TimeoutExpired:emit(stage=\'limit_comparison\',mode=mode,probe=kind,error=\'timeout\')\n            except Exception as exc:emit(stage=\'limit_comparison\',mode=mode,probe=kind,error_type=type(exc).__name__)\n    original=runner._communicate_bounded\n    async def observed(proc):\n        out,err=await original(proc)\n        await proc.wait()\n        code=proc.returncode\n        try:signame=signal.Signals(-code).name if code<0 else None\n        except ValueError:signame=\'UNKNOWN\'\n        emit(stage=\'engine_process\',exit_code=code,signal=signame,stdout_bytes=len(out),stderr_bytes=len(err))\n        if err:emit(stage=\'engine_stderr\',text=safe_stderr(err))\n        return out,err\n    runner._communicate_bounded=observed\n    async def probe():\n        result=await runner._run_job(b\'print("CATLOG_WISPBYTE_PROBE")\\n\',timeout=15,max_output=1048576,name=\'hosting_probe.lua\',engine=\'envlog\')\n        emit(stage=\'engine_result\',ok=bool(result.ok),output_bytes=len(result.output or b\'\'))\n    asyncio.run(probe())\nexcept Exception as exc:\n    emit(stage=\'probe_exception\',error_type=type(exc).__name__)\nafter=oom_count()\nemit(stage=\'memory_events\',oom_kill_before=before,oom_kill_after=after)\n'


def startup_diagnostics():
    """Opt-in fixed benign probe. No token inheritance or user file execution."""
    env = configure_environment()
    child_env = {key: env[key] for key in ('PATH', 'PYTHONPATH', 'LUNE_BIN', 'HOOKOP_BIN', 'LUNE_LUAU_JIT', 'LD_LIBRARY_PATH') if key in env}
    child_env.update({'CATLOG_HTTP': 'on', 'CATMIO_STELLAR_POST': '0', 'PYTHONUNBUFFERED': '1'})
    print('[CATLOG-DIAG] Beginning fixed print-only hosting probe; no Discord token sent to this child.', flush=True)
    try:
        subprocess.run([sys.executable, '-u', '-c', DIAGNOSTIC_PROGRAM, str(ROOT)], cwd=str(ROOT), env=child_env, stdin=subprocess.DEVNULL, timeout=90, check=False)
    except subprocess.TimeoutExpired:
        print('[CATLOG-DIAG] probe_timeout=90s', flush=True)
    except OSError:
        print('[CATLOG-DIAG] diagnostic_child_could_not_start', flush=True)
    print('[CATLOG-DIAG] End of probe. Copy only CATLOG-DIAG lines for troubleshooting.', flush=True)


def configure_environment(env=None):
    result = dict(os.environ if env is None else env)
    result['PATH'] = str(NODE / 'bin') + os.pathsep + result.get('PATH', '/usr/bin:/bin')
    result['PYTHONPATH'] = str(PYDEPS) + os.pathsep + result.get('PYTHONPATH', '')
    result['LUNE_BIN'] = str(ROOT / 'lune')
    result['HOOKOP_BIN'] = str(ROOT / 'lute')
    result.setdefault('PYTHONUNBUFFERED', '1')
    result.setdefault('TIMEOUT', '60')
    result.setdefault('JOB_TIMEOUT', '60')
    result.setdefault('MAX_DL', '2097152')
    result.setdefault('MAX_INPUT_BYTES', '2097152')
    result.setdefault('MAX_OUTPUT_BYTES', '4194304')
    result.setdefault('CONCURRENCY', '1')
    result.setdefault('COOLDOWN_SECONDS', '30')
    result.setdefault('PREFIX', '.l')
    result.setdefault('CATLOG_DAYLIMIT_DB', str(ROOT / 'bot_tmp' / 'daylimit.sqlite3'))
    # Script HTTPS is brokered by the runner; external publishing and JIT stay off.
    result.setdefault('CATLOG_HTTP', 'on')
    result['CATMIO_STELLAR_POST'] = '0'
    result['LUNE_LUAU_JIT'] = '0'
    return result


def run(args, *, cwd=ROOT, timeout=600):
    subprocess.run([str(x) for x in args], cwd=str(cwd), env=configure_environment(), check=True, timeout=timeout)


def arch_problem():
    if platform.system() != 'Linux' or platform.machine().lower() not in ('x86_64', 'amd64'):
        return 'This package contains Linux x86_64 binaries. Select a matching glibc Linux image; not Alpine/ARM.'
    if not Path('/lib64/ld-linux-x86-64.so.2').exists() and platform.libc_ver()[0] != 'glibc':
        return 'glibc Linux is required by the bundled Lune/Lute binaries.'
    return None


def install_node():
    executable = shutil.which('node', path=configure_environment()['PATH'])
    if executable:
        version = subprocess.check_output([executable, '--version'], text=True, timeout=10).strip()
        match = re.fullmatch(r'v(\d+)\..+', version)
        if match and int(match[1]) >= 20:
            print('Using installed Node.js', version, flush=True)
            return
    name = f'node-v{NODE_VERSION}-linux-x64'
    url = f'https://nodejs.org/dist/v{NODE_VERSION}/{name}.tar.xz'
    NODE.parent.mkdir(exist_ok=True)
    # Downloads go to a file and are hashed incrementally, not held in RAM.
    with tempfile.TemporaryDirectory(prefix='node-install-', dir=NODE.parent) as temporary:
        archive = Path(temporary) / 'node.tar.xz'
        digest = hashlib.sha256()
        with urllib.request.urlopen(url, timeout=60) as response, archive.open('wb') as output:
            total = 0
            while chunk := response.read(1024 * 1024):
                total += len(chunk)
                if total > 80 * 1024 * 1024:
                    raise RuntimeError('Node archive is larger than expected')
                digest.update(chunk)
                output.write(chunk)
        if digest.hexdigest() != NODE_SHA256:
            raise RuntimeError('Node download checksum mismatch; not installed')
        staging = Path(temporary) / 'extracted'
        staging.mkdir()
        with tarfile.open(archive, 'r:xz') as tar:
            # Python 3.12 data filter rejects path traversal and unsafe links.
            tar.extractall(staging, filter='data')
        if NODE.exists():
            shutil.rmtree(NODE)
        shutil.move(str(staging / name), str(NODE))
    print('Installed checksum-verified Node.js without sudo.', flush=True)


def setup():
    if sys.version_info < (3, 12):
        raise RuntimeError("Select Python 3.12 or newer before setup.")
    problem = arch_problem()
    if problem:
        raise RuntimeError(problem)
    for name in ('lune', 'lute'):
        path = ROOT / name
        path.chmod(path.stat().st_mode | 0o111)
    # Wheels only: no compiler or arbitrary sdist build step required.
    run([sys.executable, '-m', 'pip', 'install', '--disable-pip-version-check', '--no-cache-dir',
         '--only-binary=:all:', '--upgrade', '--target', PYDEPS, '-r', ROOT / 'requirements-wispbyte.txt'])
    install_node()
    npm = shutil.which('npm', path=configure_environment()['PATH'])
    if not npm:
        raise RuntimeError('Node.js was found but npm is missing; choose an image with npm or install the pinned local Node distribution.')
    run([npm, 'ci', '--omit=dev', '--omit=optional', '--ignore-scripts', '--no-audit', '--no-fund'], cwd=ROOT / 'v1sexy')
    print('Dependencies installed. Set private panel variables, then run: python3 -u wispbyte.py', flush=True)


def setup_fingerprint():
    """Invalidate successful setup when pinned dependencies or Python ABI change."""
    digest = hashlib.sha256()
    digest.update(json.dumps({
        'schema': 1, 'python_abi': sys.implementation.cache_tag,
        'python_executable': sys.executable, 'platform': platform.machine(),
        'node': NODE_VERSION, 'node_sha256': NODE_SHA256,
    }, sort_keys=True).encode())
    for name in ('requirements-wispbyte.txt', 'v1sexy/package-lock.json', 'RUNTIME_SHA256.json'):
        digest.update(name.encode())
        digest.update((ROOT / name).read_bytes())
    return digest.hexdigest()


def ensure_setup():
    """Managed eggs can launch this file directly; no custom shell command needed.

    Mark success only after installation and dependency checks finish. No secrets
    are written to the marker, and a failed install is retried on next startup.
    """
    marker = ROOT / '.catlog_setup.json'
    key = setup_fingerprint()
    if marker.is_file() and not marker.is_symlink():
        try:
            if json.loads(marker.read_text()).get('fingerprint') == key:
                return
        except (OSError, ValueError, AttributeError):
            pass
    print('[CATLOG-SETUP] First start or dependencies changed; installing. Do not stop the server.', flush=True)
    setup()
    errors = checks(credentials=False)
    if errors:
        for error in errors:
            print('ERROR:', error, flush=True)
        raise RuntimeError('Post-install dependency checks failed')
    # Replace a stale symlink itself; do not follow it when writing success.
    with tempfile.NamedTemporaryFile(mode='w', prefix='.catlog-setup-', dir=ROOT, delete=False) as handle:
        temporary = Path(handle.name)
        json.dump({'fingerprint': key}, handle)
    try:
        os.replace(temporary, marker)
    finally:
        temporary.unlink(missing_ok=True)
    print('[CATLOG-SETUP] Installation validated; continuing startup.', flush=True)


def checks(*, credentials=False):
    errors = []
    if sys.version_info < (3, 12):
        errors.append('Select Python 3.12 or newer for this deployment helper.')
    if problem := arch_problem():
        errors.append(problem)
    for name in ('bot.py', 'router.py', 'main.luau', 'lune', 'lute', 'core/io/apidump.json', 'v1sexy/main.js'):
        if not (ROOT / name).is_file():
            errors.append('Missing runtime file: ' + name)
    # Verify the native runtimes match the selected repository snapshot.
    manifest_path = ROOT / 'RUNTIME_SHA256.json'
    if manifest_path.exists():
        manifest = json.loads(manifest_path.read_text())
        for name in ('lune', 'lute'):
            path = ROOT / name
            if path.is_file() and hashlib.sha256(path.read_bytes()).hexdigest() != manifest[name]:
                errors.append('Bundled runtime integrity mismatch: ' + name)
    else:
        errors.append('RUNTIME_SHA256.json is missing; re-upload the complete package.')
    if str(PYDEPS) not in sys.path:
        sys.path.insert(0, str(PYDEPS))
    for module in REQUIRED_MODULES:
        if importlib.util.find_spec(module) is None:
            errors.append('Missing Python dependency: ' + module + '; run --setup')
    node = shutil.which('node', path=configure_environment()['PATH'])
    if not node:
        errors.append('Node.js is missing; run --setup')
    else:
        try:
            version = subprocess.check_output([node, '--version'], text=True, timeout=10).strip()
            if not re.fullmatch(r'v\d+\.\d+\.\d+', version) or int(version[1:].split('.')[0]) < 20:
                errors.append('Node.js 20 or newer is required.')
        except (OSError, subprocess.SubprocessError):
            errors.append('Node.js cannot run on this host.')
    if not (ROOT / 'v1sexy/node_modules/luau-web/package.json').is_file():
        errors.append('luau-web is missing; run --setup')
    for name in ('lune', 'lute'):
        path = ROOT / name
        if path.is_file() and not os.access(path, os.X_OK):
            errors.append(name + ' is not executable; run --setup')
    if credentials:
        token = os.environ.get('DISCORD_TOKEN', '').strip()
        if not token or token == 'replace-with-your-discord-bot-token':
            errors.append('DISCORD_TOKEN is missing. Set it privately in .env or panel variables; do not send it in chat.')
        raw_channels = ','.join((os.environ.get('CHANNEL_ID', ''), os.environ.get('CHANNEL_IDS', '')))
        channels = [value.strip() for value in raw_channels.split(',') if value.strip()]
        if not channels or any(not value.isascii() or not value.isdigit() or int(value) <= 0 for value in channels):
            errors.append('Set CHANNEL_ID and/or CHANNEL_IDS to valid numeric channel IDs before starting.')
        if os.environ.get('CATLOG_TRUSTED_INPUTS_ONLY') != '1':
            errors.append('This deployment is not an OS sandbox; restrict bot access to trusted users and inputs. Restricted trusted-input deployment requires CATLOG_TRUSTED_INPUTS_ONLY=1.')
    return errors


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group()
    group.add_argument('--setup', action='store_true')
    group.add_argument('--check', action='store_true')
    group.add_argument('--probe', action='store_true')
    args = parser.parse_args()
    os.chdir(ROOT)
    try:
        load_file_settings()
    except (OSError, RuntimeError, UnicodeError) as exc:
        print("ERROR:", str(exc) if isinstance(exc, RuntimeError) else "Could not read .env; check encoding and permissions.", flush=True)
        return 2
    if args.setup:
        setup()
        return 0
    if not (args.check or args.probe):
        ensure_setup()
    errors = checks(credentials=not (args.check or args.probe))
    for error in errors:
        print('ERROR:', error, flush=True)
    if errors:
        return 2
    if args.check:
        print('Static/dependency checks passed. No Discord login or engine job executed. Use --probe for an explicit fixed sample.', flush=True)
        return 0
    os.environ.update(configure_environment())
    if args.probe:
        sys.path.insert(0, str(ROOT))
        from catlog.lune_setup import problems
        issues = problems()
        for issue in issues:
            print('ENGINE ERROR:', issue, flush=True)
        if not issues:
            print('Fixed benign engine preflight passed. No Discord login.', flush=True)
        return 2 if issues else 0
    if os.environ.get('CATLOG_DIAGNOSTICS') == '1':
        startup_diagnostics()
    (ROOT / 'bot_tmp').mkdir(exist_ok=True)
    http_state = 'ON (validated public GET only)' if os.environ.get('CATLOG_HTTP') == 'on' else 'OFF'
    print('Starting CatLog. Script HTTPS: ' + http_state + '; external Stellar posting: OFF.', flush=True)
    print('WARNING: same-account child processes are not an OS sandbox; restrict bot channels to trusted users.', flush=True)
    # Replace this process so panel stop/restart signals reach the bot directly.
    os.execve(sys.executable, [sys.executable, '-u', str(ROOT / 'bot.py'), 'bot'], configure_environment())
    return 0


if __name__ == '__main__':
    try:
        raise SystemExit(main())
    except (OSError, RuntimeError, ValueError, subprocess.SubprocessError):
        print('Deployment setup failed. Check image compatibility, disk, network and dependency installer output. No credentials were printed by this helper.', file=sys.stderr)
        raise SystemExit(2)
