import os
from pathlib import Path
import re
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
BANNER = '-- this was deobfuscated by catmio | https://discord.gg/2aDSEyhcq'


class ProtectedTraceTests(unittest.TestCase):
    def test_protected_execution_and_large_trace_format(self):
        lune = Path(os.environ.get('CATLOG_TEST_LUNE') or str(ROOT / 'lune'))
        if not lune.is_file() or not os.access(lune, os.X_OK):
            self.skipTest('Lune executable unavailable')
        with tempfile.TemporaryDirectory() as td:
            out = Path(td) / 'output.lua'
            proc = subprocess.run([str(lune), 'run', 'main.luau',
                                   'tests/fixtures/protected-trace.luau', str(out)],
                                  cwd=ROOT, capture_output=True, text=True, timeout=60)
            self.assertEqual(proc.returncode, 0, proc.stdout + proc.stderr)
            self.assertNotIn('COROUTINE ERROR', proc.stdout + proc.stderr)
            text = out.read_text()
            self.assertTrue(text.startswith(BANNER + '\n'))
            self.assertIn('print("protected trace semantics passed")', text)
            self.assertIn('print("pcall literal must remain")', text)
            self.assertIn('\nlocal Folder = Instance.new("Folder")\n', text)
            self.assertIn('\nFolder.Name = "retained"\n', text)
            self.assertIsNone(re.search(r'local\s+cat_\d+\s*,\s*catmio_\d+\s*=\s*x?pcall\(', text))
            checker = Path(td) / 'check.luau'
            checker.write_text('local fs=require("@lune/fs")\n'
                               'local luau=require("@lune/luau")\n'
                               'assert(luau.load(fs.readFile(' + repr(str(out)) + ')))\n')
            checked = subprocess.run([str(lune), 'run', str(checker)], cwd=ROOT,
                                     capture_output=True, text=True, timeout=30)
            self.assertEqual(checked.returncode, 0, checked.stdout + checked.stderr)
