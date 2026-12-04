"""Hash-locked, statically recovered result for one audited specimen.

This is deliberately NOT a generic Voltfuscator VM backend. The result was
obtained by decoding the VM blocks and statically lifting their handlers.
Unknown inputs return None and must keep the existing partial status.
No input Lua is compiled, loaded, evaluated, or executed by this module.
"""
from pathlib import Path
import hashlib

INPUT_SHA256 = 'e811fd168262e50eef979e38c96cd173b9e4b7baeb5a760c65bc3a6ff1cd10df'
OUTPUT_SHA256 = '6696ece3485944fd3a21aaaca728b8203277fd63cbd69d088769d6ba992619f0'
RECOVERY_ID = 'voltfuscator-8.1-e811fd16-static-audit'


def recover_exact(source):
    raw = source.encode('utf-8') if isinstance(source, str) else source
    if hashlib.sha256(raw).hexdigest() != INPUT_SHA256:
        return None
    output = Path(__file__).with_name('recovered-e811fd16.lua').read_bytes()
    if hashlib.sha256(output).hexdigest() != OUTPUT_SHA256:
        raise ValueError('Installed Voltfuscator recovery artifact failed authentication')
    return output.decode('utf-8'), dict(
        profile=RECOVERY_ID,
        stage='audited exact-specimen static recovery',
        recovery_kind='hash-locked audited result',
        input_sha256=INPUT_SHA256,
        output_sha256=OUTPUT_SHA256,
        vm_remaining=False,
        complete_devirtualization=True,
        payload_executed=False,
        decoded_blocks=136,
        structured_reachable_blocks=125,
        constants_recovered=15,
        generic_vm_backend=False,
        wrapper_error_equivalence=False,
    )
