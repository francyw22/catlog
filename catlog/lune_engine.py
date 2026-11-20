"""Bridge CatLog to the independent Lune logger through the isolated runner.

The result is an observed trace, not recovered original source. Fail closed when
isolation is unavailable; never fall back to executing a sample on the host.
"""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

import traceout

ROOT = Path(__file__).resolve().parent.parent
RUNNER = ROOT / 'tools' / 'run_lune_isolated.sh'
MAX_PROTOCOL = 20 * 1024 * 1024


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
    env = dict(os.environ, CATLOG_LUNE_TIMEOUT=str(timeout))
    env.pop('DISCORD_TOKEN', None)
    with tempfile.TemporaryFile() as stdout, tempfile.TemporaryFile() as stderr:
        try:
            proc = subprocess.run([str(RUNNER), os.path.abspath(input_path)], env=env,
                                  stdout=stdout, stderr=stderr, timeout=timeout + 10)
        except subprocess.TimeoutExpired:
            proc = None
        stdout.seek(0)
        raw = stdout.read(MAX_PROTOCOL + 1)
        stderr.seek(0)
        diagnostics = stderr.read(65536)
    if getattr(args, 'raw', None):
        Path(args.raw).write_bytes(raw[:MAX_PROTOCOL])
    if proc is None or proc.returncode in (124, 137, 152):
        print('[*] environment logger timed out before completing the trace', file=sys.stderr)
        Path(out_path).write_text('', encoding='utf-8')
        return out_path
    if proc.returncode and b'CATLOG_ISOLATION_SETUP_FAILED:' in diagnostics:
        print('[*] isolated Lune runner setup failed; check namespaces and mounts', file=sys.stderr)
        Path(out_path).write_text('', encoding='utf-8')
        return out_path
    try:
        if proc.returncode or len(raw) > MAX_PROTOCOL:
            raise ValueError('logger process failed')
        result = json.loads(raw)
        if result.get('version') != 1:
            raise ValueError('invalid protocol')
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
        print('[*] environment logger did not return a complete trace', file=sys.stderr)
        Path(out_path).write_text('', encoding='utf-8')
        return out_path
    # Captured loadstring arguments are raw bytes, not necessarily valid source.
    if getattr(args, 'chunks', None):
        folder = Path(args.chunks)
        folder.mkdir(parents=True, exist_ok=True)
        for i, chunk in enumerate(chunks, 1):
            (folder / f'{i:02d}_chunk.bin').write_bytes(chunk)
    if getattr(args, 'recover', False) and chunks:
        folder = Path(out_path).with_suffix('').with_name(Path(out_path).stem + '.recovered')
        folder.mkdir(parents=True, exist_ok=True)
        for i, chunk in enumerate(chunks, 1):
            (folder / f'{i:02d}_loadstring.bin').write_bytes(chunk)
    if status == 'script_error':
        print('[*] run status: script error: ' + error.replace('\n', ' ')[:500], file=sys.stderr)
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
    return out_path
