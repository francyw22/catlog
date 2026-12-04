"""Explicitly run selected existing VM tests with the EXPERIMENTAL generator.

This substitution is confined to this test process. Production files are not
edited. Loader-specific old-buffer tests are not claimed as covered here.
"""
from pathlib import Path
import os,sys
ROOT=Path(__file__).resolve().parent
BASE=Path(os.environ.get('CATMIO_SOURCE_ROOT',ROOT/'bot_completo'))
if not BASE.exists():BASE=Path('/home/user/catlog_current')
sys.path.insert(0,str(BASE));sys.path.insert(0,str(ROOT))
import pytest
from unittest.mock import patch
from catlog import vm_obfuscator as vm
from streaming_experiment import obfuscate_streaming

SUITES=['test_vm_obfuscator.py','test_vm_closures.py','test_vm_conditionals.py','test_vm_iteration.py','test_vm_numbers.py','test_vm_lazy_strings.py','test_vm_literal_operands.py','test_vm_superinstructions.py','test_vm_verifier.py']
if __name__=='__main__':
    print('EXPERIMENTAL GENERATOR SUBSTITUTION; selected semantic/verifier suites, not full production regression')
    with patch.object(vm,'obfuscate_vm',side_effect=obfuscate_streaming):
        status=pytest.main(['-q','-k','not worker',*[str(BASE/'tests'/suite)for suite in SUITES]])
    raise SystemExit(status)
