"""Reattack our reviewed fixture; do not point this runtime harness at unknown Lua."""
import contextlib
import io
import json
import os
import subprocess
from pathlib import Path
import audit_observers
import adapted_static_audit
import mutate_sample

ROOT=Path(__file__).resolve().parent
BASE=Path(os.environ.get('CATMIO_SOURCE_ROOT',ROOT/'bot_completo'))
if not BASE.exists():BASE=Path('/home/user/catlog_current')


def run(path):
    completed=subprocess.run([str(BASE/'lune'),'run',str(ROOT/'execute_fixture.luau'),str(path)],capture_output=True,text=True,timeout=30)
    if completed.returncode:raise RuntimeError(completed.stdout+completed.stderr)
    return json.loads(completed.stdout)


def main():
    sample=ROOT/'samples/experimental.lua'
    observation=audit_observers.audit(sample,ROOT/'audit_final')
    adapted_static_audit.audit(sample,ROOT/'audit_static_adapted')
    with contextlib.redirect_stdout(io.StringIO()):mutate_sample.create_variants(sample,ROOT/'audit_mutation')
    results={'original':run(sample),'recovered_equivalent':run(ROOT/'audit_static_adapted/recovered_equivalent.luau')}
    for name in ['unrepaired','outer_only','fully_repaired','invalid_register_repaired']:
        results[name]=run(ROOT/'audit_mutation'/(name+'.lua'))
    assert results['original']==results['recovered_equivalent']
    assert results['original']['ok'] and results['fully_repaired']['ok']
    assert results['original']['values'][0]!=results['fully_repaired']['values'][0]
    for name in ['unrepaired','outer_only','invalid_register_repaired']:
        assert not results[name]['ok'] and 'invalid bytecode' in results[name]['error']
    for key in ['xor_calls','fromstring_calls','readu32_calls','writeu8_calls','function_fields_frozen']:
        assert observation[key]==0,(key,observation[key])
    assert not observation['validator_calls'] and not observation['dispatch_calls']
    assert b'PRIVATE_VM_LAB3_SENTINEL' in [bytes.fromhex(s) for s in observation['concat_strings']]
    report={'experimental_not_deployed':True,'sample_executed':True,'blind_test':False,
            'attack_tools_import_compiler':False,'attack_harness_imports_project_test_adapter':False,
            'native_instruction_observer_routes_closed':True,'function_map_freeze_observer_closed':True,
            'active_string_still_observable':True,'adapted_static_recovery_succeeded':True,
            'repaired_offline_mutation_still_accepted':True,'global_anti_dump_claim':False,
            'runtime_results':results}
    (ROOT/'attack_summary.json').write_text(json.dumps(report,indent=2)+'\n')
    print(json.dumps(report,indent=2))


if __name__=='__main__':main()
