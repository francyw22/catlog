"""Reproduce the exact-specimen static recovery, offline; no payload dispatch."""
from pathlib import Path
import hashlib
import subprocess
import sys

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT))
from catlog.volt.recovered import OUTPUT_SHA256


def main():
    for script in ('extract_vm.py', 'decode_blocks.py', 'verify_decode.py',
                   'lift_vm.py', 'structure_cfg.py'):
        subprocess.run([sys.executable, str(HERE/script)], cwd=str(ROOT), check=True)
    output = HERE/'volt_devirtualized.lua'
    if hashlib.sha256(output.read_bytes()).hexdigest() != OUTPUT_SHA256:
        raise ValueError('Rebuilt result differs from the audited recovery')
    print('Verified static rebuild:', output)
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
