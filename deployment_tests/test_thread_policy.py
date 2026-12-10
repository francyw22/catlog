import importlib.util,os,unittest
from pathlib import Path
from unittest.mock import patch
ROOT=Path(__file__).resolve().parent.parent
spec=importlib.util.spec_from_file_location('policy',ROOT/'catlog/process_policy.py')
policy=importlib.util.module_from_spec(spec);spec.loader.exec_module(policy)
class ThreadPolicyTests(unittest.TestCase):
    def test_single_thread_and_no_credentials(self):
        with patch.dict(os.environ,{'TOKIO_WORKER_THREADS':'999','RAYON_NUM_THREADS':'999','DISCORD_TOKEN':'DUMMY'},clear=True):
            env=policy.child_environment(60)
        self.assertEqual(env['TOKIO_WORKER_THREADS'],'1')
        self.assertEqual(env['RAYON_NUM_THREADS'],'1')
        self.assertNotIn('DISCORD_TOKEN',env)
        self.assertEqual(env['CATLOG_HTTP'],'off')
        self.assertEqual(env['LUNE_LUAU_JIT'],'0')
if __name__=='__main__':unittest.main()
