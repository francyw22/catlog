#!/usr/bin/env python3
"""Offline experiment, not a sandbox: run only in an isolated disposable host.

Lune mode exercises the real standalone driver. Portable mode tests the same
core with the Luau CLI and no Lune/Roblox datatype library; it is not a Lune
compatibility test. Results are observations, never original-source scores.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
LOGGER = ROOT / 'lune_envlogger'


def lua_string(data):
    # Decimal escapes preserve arbitrary bytes, including non-UTF8 input.
    return '"' + ''.join('\\%03d' % b for b in data) + '"'


def run_sample(runtime, path, timeout, portable=False):
    data = path.read_bytes()
    result = {'file': path.name, 'sha256': hashlib.sha256(data).hexdigest(),
              'input_bytes': len(data), 'backend': 'luau-portable' if portable else 'lune',
              'original_source_verified': False}
    if len(data) > 2 * 1024 * 1024:
        return dict(result, status='input_limit')
    tmp = None
    try:
        if portable:
            code = '''local logger = require('./logger')
local function load(src, env)
  local fn, err = loadstring(src, 'Script')
  if not fn then error(err) end
  setfenv(fn, env)
  return fn
end
local l = logger.new({load=load, roblox={Vector3={new=vector.create}}, typeof=typeof})
local r = l.run(SOURCE)
local errorHex = string.gsub(r.error, '.', function(c) return string.format('%02x', string.byte(c)) end)
print('RESULT:' .. r.status .. ':' .. #r.events .. ':' .. #r.chunks .. ':' .. errorHex .. ':'
  .. (r.unsupported_values or 0) .. ':' .. (r.signal_subscriptions or 0) .. ':'
  .. (r.scheduled_callbacks or 0) .. ':' .. (r.pending_tasks or 0) .. ':' .. (r.callback_errors or 0))
'''.replace('SOURCE', lua_string(data))
            with tempfile.NamedTemporaryFile(mode='w', suffix='.luau', prefix='bench_',
                                             dir=LOGGER, delete=False, encoding='ascii') as f:
                tmp = Path(f.name)
                f.write(code)
            command = [str(runtime), str(tmp)]
        else:
            command = [str(runtime), 'run', str(LOGGER / 'run.luau'), str(path.resolve())]
        proc = subprocess.run(command, capture_output=True, timeout=timeout, cwd=ROOT)
        if proc.returncode != 0:
            return dict(result, status='driver_error')
        if portable:
            line = proc.stdout.decode('utf-8', 'replace').strip().splitlines()[-1]
            marker, status, events, chunks, error_hex, unsupported, subscriptions, scheduled, pending, errors = line.split(':')
            if marker != 'RESULT':
                raise ValueError('missing result marker')
            return dict(result, status=status, events=int(events), captured_chunks=int(chunks),
                        diagnostic=bytes.fromhex(error_hex).decode('utf-8', 'replace'),
                        unsupported_values=int(unsupported), signal_subscriptions=int(subscriptions),
                        scheduled_callbacks=int(scheduled), pending_tasks=int(pending), callback_errors=int(errors))
        output = json.loads(proc.stdout)
        if output.get('version') != 1:
            raise ValueError('unknown protocol')
        return dict(result, status=output['status'], events=len(output['events_hex']),
                    captured_chunks=len(output['chunks_hex']),
                    diagnostic=bytes.fromhex(output['error_hex']).decode('utf-8', 'replace'),
                    unsupported_values=output['unsupported_values'], signal_subscriptions=output['signal_subscriptions'],
                    scheduled_callbacks=output['scheduled_callbacks'], pending_tasks=output['pending_tasks'],
                    callback_errors=output['callback_errors'])
    except subprocess.TimeoutExpired:
        return dict(result, status='timeout')
    except (OSError, ValueError, KeyError, IndexError, json.JSONDecodeError):
        return dict(result, status='driver_error')
    finally:
        if tmp:
            tmp.unlink(missing_ok=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('directory', type=Path, help='directory of local sample files')
    parser.add_argument('--runtime', required=True, type=Path, help='path to lune, or luau with --portable')
    parser.add_argument('--portable', action='store_true', help='Luau-only core test; not a Lune test')
    parser.add_argument('--timeout', type=int, default=10)
    args = parser.parse_args()
    if args.timeout < 1 or args.timeout > 300:
        parser.error('timeout must be between 1 and 300 seconds')
    for path in sorted(args.directory.iterdir()):
        if path.is_file() and path.suffix in {'.lua', '.luau', '.txt'}:
            print(json.dumps(run_sample(args.runtime.resolve(), path, args.timeout, args.portable)), flush=True)


if __name__ == '__main__':
    main()
