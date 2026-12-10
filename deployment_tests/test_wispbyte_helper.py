"""Tests for the NEW hosting helper. Never import or run upstream bot/engine code."""
from pathlib import Path
import ast
import hashlib
import importlib.util
import json
import os
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT=Path(__file__).resolve().parent/'package'
if not ROOT.is_dir():ROOT=Path(__file__).resolve().parent.parent
spec=importlib.util.spec_from_file_location('hosthelper',ROOT/'wispbyte.py')
helper=importlib.util.module_from_spec(spec);spec.loader.exec_module(helper)

class Tests(unittest.TestCase):
    def test_source_parses(self):
        for p in ROOT.rglob('*.py'):
            with self.subTest(file=str(p.relative_to(ROOT))):ast.parse(p.read_text(),filename=str(p))
    def test_defaults(self):
        env=helper.configure_environment({'PATH':'/usr/bin'})
        self.assertEqual(env['TIMEOUT'],'60');self.assertEqual(env['CONCURRENCY'],'1')
        self.assertEqual(env['CATLOG_HTTP'],'on')
        self.assertEqual(env['MAX_DL'],'2097152');self.assertEqual(env['MAX_INPUT_BYTES'],'2097152')
        self.assertTrue(env['HOOKOP_BIN'].endswith('/lute'));self.assertTrue(env['LUNE_BIN'].endswith('/lune'))
    def test_http_preference_preserved_and_unsafe_switches_disabled(self):
        env=helper.configure_environment({'CATLOG_HTTP':'on','CATMIO_STELLAR_POST':'1','LUNE_LUAU_JIT':'1'})
        self.assertEqual(env['CATLOG_HTTP'],'on');self.assertEqual(env['CATMIO_STELLAR_POST'],'0');self.assertEqual(env['LUNE_LUAU_JIT'],'0')
    def test_explicit_timeouts_preserved(self):
        env=helper.configure_environment({'TIMEOUT':'90','MAX_DL':'1048576'})
        self.assertEqual(env['TIMEOUT'],'90');self.assertEqual(env['MAX_DL'],'1048576')
    def test_credentials_required_for_start_only(self):
        with patch.dict(os.environ,{},clear=True):
            plain=helper.checks(credentials=False)
            real=helper.checks(credentials=True)
        self.assertFalse(any('DISCORD_TOKEN' in x for x in plain))
        self.assertTrue(any('DISCORD_TOKEN' in x for x in real))
        self.assertTrue(any('CHANNEL_ID' in x for x in real))
        self.assertTrue(any('TRUSTED_INPUTS_ONLY' in x for x in real))
    def test_secret_not_reported(self):
        value='DUMMY_NOT_A_REAL_DISCORD_TOKEN_123456'
        with patch.dict(os.environ,{'DISCORD_TOKEN':value,'CHANNEL_ID':'123','CATLOG_TRUSTED_INPUTS_ONLY':'1'},clear=True):errors=helper.checks(credentials=True)
        self.assertFalse(any(value in x for x in errors))
        self.assertFalse(any('DISCORD_TOKEN' in x for x in errors))
        self.assertFalse(any('CHANNEL_ID' in x for x in errors))
    def test_invalid_channel_rejected(self):
        with patch.dict(os.environ,{'DISCORD_TOKEN':'DUMMY','CHANNEL_ID':'bad','CATLOG_TRUSTED_INPUTS_ONLY':'1'},clear=True):errors=helper.checks(credentials=True)
        self.assertTrue(any('CHANNEL_ID' in x for x in errors))
    def test_env_file_supported(self):
        with tempfile.TemporaryDirectory() as temporary, patch.object(helper, 'ROOT', Path(temporary)), patch.dict(os.environ, {}, clear=True):
            (Path(temporary)/'.env').write_text('DISCORD_TOKEN=FAKE_FOR_UNIT_TEST_ONLY\nCHANNEL_ID=123\n')
            helper.load_file_settings()
            self.assertEqual(os.environ['DISCORD_TOKEN'], 'FAKE_FOR_UNIT_TEST_ONLY')
            self.assertEqual(os.environ['CHANNEL_ID'], '123')
    def test_arm_image_rejected(self):
        with patch.object(helper.platform,'system',return_value='Linux'),patch.object(helper.platform,'machine',return_value='aarch64'):
            self.assertIn('x86_64',helper.arch_problem())
    def test_checks_do_not_start_engine_or_bot(self):
        with patch.object(helper.subprocess,'check_output',return_value='v22.21.1\n') as version,patch.object(helper.subprocess,'run')as run,patch.object(helper.os,'execve')as execve:
            helper.checks(credentials=False)
            run.assert_not_called();execve.assert_not_called()
            for call in version.call_args_list:self.assertIn('--version',call.args[0])
    def test_probe_never_implicit(self):
        source=(ROOT/'wispbyte.py').read_text()
        self.assertIn('if args.probe:',source)
        self.assertIn('os.execve(sys.executable',source)
    def test_bundled_manifest(self):
        manifest=json.loads((ROOT/'RUNTIME_SHA256.json').read_text())
        for name,digest in manifest.items():
            with self.subTest(file=name):self.assertEqual(hashlib.sha256((ROOT/name).read_bytes()).hexdigest(),digest)
    def test_no_nested_historical_bots(self):
        self.assertFalse((ROOT/'experiments/private_vm_lab3/bot_completo').exists())
    def test_required_runtime_files_present(self):
        for name in ['bot.py','router.py','bot/config.py','bot/main.py','bot/runner.py','requirements.txt','main.luau','env/Exec.lua','core/io/apidump.json']:
            with self.subTest(file=name): self.assertTrue((ROOT/name).is_file())

if __name__=='__main__':unittest.main(verbosity=2)
