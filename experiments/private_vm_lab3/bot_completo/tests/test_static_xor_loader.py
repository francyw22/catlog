"""Regression coverage for offline loaders and conservative static decoding."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
FIXTURE = ROOT / 'tests/fixtures/offline-xor-loader.luau'


class StaticXorLoaderTests(unittest.TestCase):
    def run_script(self, source):
        lune = Path(os.environ.get('CATLOG_TEST_LUNE', ROOT / 'lune'))
        if not lune.is_file():
            self.skipTest('Lune runtime unavailable')
        with tempfile.TemporaryDirectory() as tmp:
            inp, out = Path(tmp) / 'input.lua', Path(tmp) / 'output.lua'
            inp.write_text(source)
            run = subprocess.run([str(lune), 'run', 'main.luau', str(inp), str(out)],
                                 cwd=ROOT, capture_output=True, text=True, timeout=30)
            self.assertEqual(run.returncode, 0, run.stdout + run.stderr)
            self.assertTrue(out.is_file(), run.stdout + run.stderr)
            return run.stdout, out.read_text()

    def test_normal_early_return_recovers_static_code_not_trace(self):
        log, output = self.run_script(FIXTURE.read_text())
        self.assertNotIn('COROUTINE ERROR', log)
        self.assertIn('STATIC LOADER ONLY: an HTTP request was not executed;', log)
        self.assertIn('literal strings folded: 2', log)
        self.assertIn('local url="https://example.invalid/main.lua";', output)
        self.assertIn('local message="private;payload not fetched";', output)
        self.assertIn('if not r.Success then warn(message);', output)
        self.assertNotIn('request({Url =', output)
        self.assertNotIn('loadstring("{}")', output)

    def test_alias_reassignment_disables_static_xor_rewrite(self):
        source = FIXTURE.read_text().replace('local url=v7(', 'v0=v0;\nlocal url=v7(', 1)
        log, output = self.run_script(source)
        self.assertIn('literal strings folded: 0', log)
        self.assertIn('local url=v7(', output)
        self.assertNotIn('local url="https://example.invalid/main.lua"', output)

    def test_nonmatching_helper_is_not_decoded(self):
        source = FIXTURE.read_text().replace('%256', '%255', 1)
        log, output = self.run_script(source)
        self.assertIn('literal strings folded: 0', log)
        self.assertIn('local url=v7(', output)

    def test_http_trace_does_not_mangle_literal_main_lua(self):
        log, output = self.run_script('print("https://example.invalid/main.lua")')
        self.assertNotIn('STATIC LOADER ONLY', log)
        self.assertIn('https://example.invalid/main.lua', output)

    def test_completed_local_load_not_misclassified_as_partial_loader(self):
        code = '''local f = loadstring("return 4")
assert(f() == 4)
local r = request({Url="https://example.invalid/main.lua"})
print("continued after offline request")'''
        log, output = self.run_script(code)
        self.assertNotIn('STATIC LOADER ONLY', log)
        self.assertIn('continued after offline request', output)
