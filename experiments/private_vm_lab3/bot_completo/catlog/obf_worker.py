"""Bounded obfuscation worker. Compile checks do NOT load or execute the input."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import sys

sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from catlog.obfuscator import MAX_OUTPUT, ObfuscationError, validate_source
from catlog.vm_obfuscator import MAX_VM_INPUT, VMCompileError, obfuscate_vm, ENGINE_REVISION


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('input');parser.add_argument('output')
    parser.add_argument('--lune',required=True)
    parser.add_argument('--max-output',type=int,default=MAX_OUTPUT)
    args=parser.parse_args()
    try:
        path=Path(args.input)
        if path.stat().st_size>MAX_VM_INPUT: raise ObfuscationError('VM input exceeds 512 KiB')
        with path.open('rb') as stream: source=stream.read(MAX_VM_INPUT+1)
        validate_source(source)
        result=subprocess.run([args.lune,'run',str(Path(__file__).with_name('obf_compile.luau')),str(path)],
                              stdin=subprocess.DEVNULL,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,
                              timeout=12,check=False)
        if result.returncode: raise ObfuscationError('Luau syntax validation failed')
        payload=obfuscate_vm(source,max_output=args.max_output)
        Path(args.output).write_bytes(payload)
        checked=subprocess.run([args.lune,'run',str(Path(__file__).with_name('obf_compile.luau')),str(Path(args.output))],
                               stdin=subprocess.DEVNULL,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,
                               timeout=12,check=False)
        if checked.returncode: raise ObfuscationError('VM output validation failed')
        report=dict(ok=True,version=7,engine_revision=ENGINE_REVISION,target='roblox-executor',executed=False,syntax_validated=True,
                    input_sha256=hashlib.sha256(source).hexdigest(),output_sha256=hashlib.sha256(payload).hexdigest())
        print('CATMIO_OBF_RESULT '+json.dumps(report,separators=(',',':')))
        return 0
    except (ObfuscationError,VMCompileError) as exc:
        print('CATMIO_OBF_RESULT '+json.dumps(dict(ok=False,error=str(exc))))
    except subprocess.TimeoutExpired:
        print('CATMIO_OBF_RESULT '+json.dumps(dict(ok=False,error='Luau syntax validation timed out')))
    except OSError:
        print('CATMIO_OBF_RESULT '+json.dumps(dict(ok=False,error='obfuscation runtime is unavailable')))
    return 1


if __name__=='__main__': raise SystemExit(main())
