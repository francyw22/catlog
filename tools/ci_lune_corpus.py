#!/usr/bin/env python3
"""Smoke-test pinned public samples in disposable, network-disabled containers.

Only use on a disposable CI runner with Docker. A container is defense in depth,
not proof that arbitrary untrusted code is safe. No recovered source is claimed.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import resource
import subprocess
import tempfile
import urllib.parse
import urllib.request
import uuid

ROOT = Path(__file__).resolve().parents[1]
COMMIT = '6fe426e556401fe204e704f3d424f0cdc90232dc'
SAMPLES = {
    '77fuscator/0.4.7/6ccb51ff80b8ca2c.lua': '6ccb51ff80b8ca2c411ebeaaedcadb455398d4ecb85ba8694373a2df05b0030b',
    'Boronide/Default/9ba83fa4ab6b65dc.lua': '4a7dffd31f15c69350d95e48da14c83643e8ca60f0088537c331dd469330dbf1',
    'IronBrew2/26d9d1a19aa5aca2.lua': '26d9d1a19aa5aca2a23f40d558f0130669f7487c3fa462378bf2bc3cb722c4cb',
    'LuaObfuscator/ChaoticEvil/6e2085a5e17f667e.lua': '6e2085a5e17f667e684a1e0aa3eb9f95c32f4a7db8044a2382e10f52954a1d01',
    'MoonSec/V2/f59111719bb6d92c.lua': 'd794fa34f84fb7d095f4d80e8ff3fb08364c469691ef18f3a72bc682738147e0',
    'PSU/v4.0A/fd2c0b1848eb0bd8.lua': 'a373af0e2bdd285e3f62ba3d91ab55e2e4dd8700b12af83ae2b1d9a3b9226d3f',
    'Prometheus/Medium/beddbac3c8653f79.lua': 'beddbac3c8653f7983d30944024b7f561abe4bd1382e2b64b6229ab620524174',
    'SynapseXen/unknown/c7da946c13cc0099.lua': '926b8ab5c9f3c0ac1e02fab0e260caffed656d4843e5a556de3c47cf543f726f',
}


def download(path, digest, destination):
    url = f'https://raw.githubusercontent.com/terrorlua/obfuscator-samples/{COMMIT}/' + urllib.parse.quote(path)
    with urllib.request.urlopen(url, timeout=20) as response:
        data = response.read(2 * 1024 * 1024 + 1)
    if len(data) > 2 * 1024 * 1024 or hashlib.sha256(data).hexdigest() != digest:
        raise ValueError(f'input hash/size check failed for {path}')
    destination.write_bytes(data)


def run_in_container(binary, sample, timeout):
    container = 'catlog-test-' + uuid.uuid4().hex
    command = [
        'docker', 'run', '--rm', '--name', container, '--network', 'none',
        '--read-only', '--user', '65534:65534', '--cap-drop', 'ALL',
        '--security-opt', 'no-new-privileges', '--pids-limit', '64',
        '--memory', '512m', '--cpus', '1', '--tmpfs', '/tmp:rw,nosuid,nodev,noexec,size=64m',
        '--mount', f'type=bind,src={ROOT / "lune_envlogger"},dst=/work,readonly',
        '--mount', f'type=bind,src={binary},dst=/usr/local/bin/lune,readonly',
        '--mount', f'type=bind,src={sample},dst=/input.lua,readonly',
        '--workdir', '/work', '--env', 'HOME=/tmp', 'ubuntu:24.04',
        '/usr/local/bin/lune', 'run', '/work/run.luau', '/input.lua',
    ]
    try:
        def limit_output():
            resource.setrlimit(resource.RLIMIT_FSIZE, (20 * 1024 * 1024, 20 * 1024 * 1024))

        with tempfile.TemporaryFile() as output:
            proc = subprocess.run(command, stdout=output, stderr=subprocess.DEVNULL,
                                  timeout=timeout, preexec_fn=limit_output)
            if proc.returncode:
                return {'status': 'driver_error', 'exit_code': proc.returncode,
                        'original_source_verified': False}
            output.seek(0)
            data = json.load(output)
        if data.get('version') != 1:
            raise ValueError('unknown protocol')
        # Deliberately do not print raw script content or recovered chunks.
        return {'status': data['status'], 'events': len(data['events_hex']),
                'chunks': len(data['chunks_hex']), 'pending_tasks': data['pending_tasks'],
                'unsupported_values': data['unsupported_values'],
                'observed_ud': b'print("ud")' in [bytes.fromhex(event) for event in data['events_hex']],
                'original_source_verified': False}
    except subprocess.TimeoutExpired:
        return {'status': 'timeout', 'original_source_verified': False}
    finally:
        # Killing docker's CLI at timeout does not necessarily stop the container.
        subprocess.run(['docker', 'rm', '-f', container], stdout=subprocess.DEVNULL,
                       stderr=subprocess.DEVNULL, timeout=15, check=False)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--lune', type=Path, required=True)
    parser.add_argument('--timeout', type=int, default=12)
    args = parser.parse_args()
    if not 1 <= args.timeout <= 60:
        parser.error('timeout must be 1–60 seconds')
    binary = args.lune.resolve(strict=True)
    if not binary.is_file() or not os.access(binary, os.X_OK):
        parser.error('lune must be an executable file')
    # Files and directory must be readable by the unprivileged container user.
    with tempfile.TemporaryDirectory(prefix='lune-corpus-') as tmp:
        folder = Path(tmp)
        folder.chmod(0o755)
        for index, (path, sha256) in enumerate(SAMPLES.items()):
            sample = folder / f'{index}.lua'
            download(path, sha256, sample)
            sample.chmod(0o644)
            try:
                result = run_in_container(binary, sample, args.timeout)
            except (ValueError, KeyError, json.JSONDecodeError):
                result = {'status': 'invalid_protocol', 'original_source_verified': False}
            print(json.dumps({'sample': path, 'sha256': sha256, **result}), flush=True)


if __name__ == '__main__':
    main()
