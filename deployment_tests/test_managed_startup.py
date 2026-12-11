"""Managed-host bootstrap tests. No packages downloaded, Discord or engine executed."""
import ast
import hashlib
import importlib.util
import json
import logging
import os
from pathlib import Path
import resource
import signal
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location('managed_helper', ROOT / 'wispbyte.py')
helper = importlib.util.module_from_spec(spec)
spec.loader.exec_module(helper)


class StartupTests(unittest.TestCase):
    def test_first_install_then_skip(self):
        with tempfile.TemporaryDirectory() as temporary, patch.object(helper, 'ROOT', Path(temporary)), patch.object(helper, 'setup_fingerprint', return_value='test-key'), patch.object(helper, 'setup') as setup, patch.object(helper, 'checks', return_value=[]):
            helper.ensure_setup()
            helper.ensure_setup()
            setup.assert_called_once()
            self.assertEqual(json.loads((Path(temporary)/'.catlog_setup.json').read_text()), {'fingerprint': 'test-key'})

    def test_failed_install_not_marked(self):
        with tempfile.TemporaryDirectory() as temporary, patch.object(helper, 'ROOT', Path(temporary)), patch.object(helper, 'setup_fingerprint', return_value='test-key'), patch.object(helper, 'setup', side_effect=RuntimeError('simulated failure')):
            with self.assertRaises(RuntimeError): helper.ensure_setup()
            self.assertFalse((Path(temporary)/'.catlog_setup.json').exists())

    def test_failed_validation_not_marked(self):
        with tempfile.TemporaryDirectory() as temporary, patch.object(helper, 'ROOT', Path(temporary)), patch.object(helper, 'setup_fingerprint', return_value='test-key'), patch.object(helper, 'setup'), patch.object(helper, 'checks', return_value=['simulated missing dependency']):
            with self.assertRaises(RuntimeError): helper.ensure_setup()
            self.assertFalse((Path(temporary)/'.catlog_setup.json').exists())

    def test_changed_fingerprint_reinstalls(self):
        with tempfile.TemporaryDirectory() as temporary, patch.object(helper, 'ROOT', Path(temporary)), patch.object(helper, 'setup_fingerprint', side_effect=['one', 'two']), patch.object(helper, 'setup') as setup, patch.object(helper, 'checks', return_value=[]):
            helper.ensure_setup(); helper.ensure_setup()
            self.assertEqual(setup.call_count, 2)

    def test_corrupt_marker_reinstalls(self):
        with tempfile.TemporaryDirectory() as temporary, patch.object(helper, 'ROOT', Path(temporary)), patch.object(helper, 'setup_fingerprint', return_value='test-key'), patch.object(helper, 'setup') as setup, patch.object(helper, 'checks', return_value=[]):
            (Path(temporary)/'.catlog_setup.json').write_text('broken')
            helper.ensure_setup(); setup.assert_called_once()

    def test_symlink_marker_does_not_modify_target(self):
        with tempfile.TemporaryDirectory() as temporary, patch.object(helper, 'ROOT', Path(temporary)), patch.object(helper, 'setup_fingerprint', return_value='test-key'), patch.object(helper, 'setup'), patch.object(helper, 'checks', return_value=[]):
            target=Path(temporary)/'unrelated';target.write_text('unchanged')
            (Path(temporary)/'.catlog_setup.json').symlink_to(target)
            helper.ensure_setup()
            self.assertEqual(target.read_text(), 'unchanged')
            self.assertFalse((Path(temporary)/'.catlog_setup.json').is_symlink())

    def test_fingerprint_changes_with_pins(self):
        with tempfile.TemporaryDirectory() as temporary, patch.object(helper, 'ROOT', Path(temporary)):
            root=Path(temporary);(root/'v1sexy').mkdir()
            for name in ('requirements-wispbyte.txt','v1sexy/package-lock.json','RUNTIME_SHA256.json'):
                (root/name).write_text('initial')
            before=helper.setup_fingerprint()
            (root/'requirements-wispbyte.txt').write_text('new-pins')
            self.assertNotEqual(before,helper.setup_fingerprint())

    def test_check_mode_never_installs_or_executes(self):
        with patch.object(helper.sys,'argv',['wispbyte.py','--check']), patch.object(helper,'load_file_settings'), patch.object(helper.os,'chdir'), patch.object(helper,'checks',return_value=[]), patch.object(helper,'ensure_setup') as ensure, patch.object(helper.os,'execve') as execute:
            self.assertEqual(helper.main(),0); ensure.assert_not_called(); execute.assert_not_called()

    def test_normal_start_bootstraps_and_executes_with_bot_arg(self):
        class ExecReached(Exception): pass
        with tempfile.TemporaryDirectory() as temporary, patch.object(helper,'ROOT',Path(temporary)), patch.object(helper.sys,'argv',['wispbyte.py']), patch.object(helper,'load_file_settings'), patch.object(helper.os,'chdir'), patch.object(helper,'checks',return_value=[]), patch.object(helper,'ensure_setup') as ensure, patch.object(helper.os,'execve',side_effect=ExecReached) as execute, patch.dict(os.environ,{'CATLOG_DIAGNOSTICS':'0'}):
            with self.assertRaises(ExecReached): helper.main()
            ensure.assert_called_once()
            self.assertEqual(execute.call_args.args[1][-1],'bot')

    def test_explicit_setup_does_not_start_bot(self):
        with patch.object(helper.sys,'argv',['wispbyte.py','--setup']),patch.object(helper,'load_file_settings'),patch.object(helper.os,'chdir'),patch.object(helper,'setup') as setup,patch.object(helper,'ensure_setup') as ensure,patch.object(helper.os,'execve') as execute:
            self.assertEqual(helper.main(),0);setup.assert_called_once();ensure.assert_not_called();execute.assert_not_called()


class RunnerPolicyTests(unittest.TestCase):
    def setUp(self):
        source=ast.parse((ROOT/'bot/runner.py').read_text())
        selected=ast.Module(body=[n for n in source.body if isinstance(n,ast.FunctionDef) and n.name in {'_cgroup_pids_limit','_apply_limits','_failure_diagnostic'}],type_ignores=[])
        self.ns={'Path':Path,'LOG':logging.getLogger('policy-test'),'signal':signal,'_LIMIT_POLICY_REPORTED':False}
        exec(compile(selected,'runner_policy_only','exec'),self.ns)

    def test_only_verified_finite_cgroup_accepted(self):
        for value,expected in [('512',512),('64',64),('max',None),('1024',None),('0',None),('-1',None)]:
            with self.subTest(value=value),patch.object(Path,'read_text',return_value=value):
                self.assertEqual(self.ns['_cgroup_pids_limit'](),expected)

    def test_unreadable_cgroup_fallback(self):
        with patch.object(Path,'read_text',side_effect=OSError):
            self.assertIsNone(self.ns['_cgroup_pids_limit']())

    def test_provider_limit_preserves_other_caps(self):
        with patch.object(Path,'is_file',return_value=False),patch.dict(self.ns,{'_cgroup_pids_limit':lambda:512}),patch.object(resource,'getrlimit',return_value=(resource.RLIM_INFINITY,resource.RLIM_INFINITY)),patch.object(resource,'setrlimit') as limit:
            self.ns['_apply_limits'](62)()
            calls=[c.args for c in limit.call_args_list]
            self.assertNotIn(resource.RLIMIT_NPROC,[c[0] for c in calls])
            self.assertIn((resource.RLIMIT_CPU,(62,62)),calls)
            self.assertIn((resource.RLIMIT_AS,(4*1024**3,4*1024**3)),calls)
            self.assertIn((resource.RLIMIT_FSIZE,(20*1024**2,20*1024**2)),calls)

    def test_no_verified_limit_keeps_nproc64(self):
        with patch.object(Path,'is_file',return_value=False),patch.dict(self.ns,{'_cgroup_pids_limit':lambda:None}),patch.object(resource,'getrlimit',return_value=(resource.RLIM_INFINITY,resource.RLIM_INFINITY)),patch.object(resource,'setrlimit') as limit:
            self.ns['_apply_limits'](62)()
            self.assertIn((resource.RLIMIT_NPROC,(64,64)),[c.args for c in limit.call_args_list])

    def test_success_not_logged(self):
        with patch.object(self.ns['LOG'],'warning') as warning:
            self.assertEqual(self.ns['_failure_diagnostic']('envlog',0),'');warning.assert_not_called()

    def test_thread_failure_metadata_no_user_content(self):
        with patch.object(self.ns['LOG'],'warning') as warning:
            result=self.ns['_failure_diagnostic']('envlog',101,b'USER_SOURCE',b'OS cannot spawn worker thread PRIVATE_VALUE')
            self.assertIn('thread_creation_failed',result)
            self.assertNotIn('USER_SOURCE',str(warning.call_args))
            self.assertNotIn('PRIVATE_VALUE',str(warning.call_args))

    def test_kill_signal_not_claimed_as_oom(self):
        with patch.object(self.ns['LOG'],'warning') as warning:
            result=self.ns['_failure_diagnostic']('envlog',-9)
            self.assertIn('SIGKILL',str(warning.call_args));self.assertNotIn('oom',result)

    def test_timeout_logged(self):
        with patch.object(self.ns['LOG'],'warning') as warning:
            self.ns['_failure_diagnostic']('envlog',-9,timed_out=True)
            self.assertIn('timeout',str(warning.call_args))


if __name__=='__main__':unittest.main(verbosity=2)
