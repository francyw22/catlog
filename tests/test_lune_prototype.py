import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]


class LunePrototypeTests(unittest.TestCase):
    def test_real_lune_driver_when_available(self):
        binary = os.environ.get('TEST_LUNE') or shutil.which('lune')
        if not binary:
            self.skipTest('Lune CLI not installed; real driver is unverified')
        source = '''local part = Instance.new('Part')
assert(part:IsA('BasePart') and part:IsA('Instance'))
assert(typeof(part.Size) == 'Vector3')
assert(not pcall(function() part.Size = 'bad' end))
part.Size = Vector3.new(2, 3, 4)
assert(typeof(part.Size) == 'Vector3')
assert(game:GetService('RunService'):IsClient())
local fired = false
task.delay(0.05, function() fired = true end)
task.wait(0.1)
assert(fired)
shared = 17
assert(getfenv().shared == 17 and _G.shared == 17)
assert(loadstring('assert(shared == 17); shared = 18'))()
assert(shared == 18)
print('lune smoke')
'''
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / 'smoke.luau'
            path.write_text(source, encoding='utf-8')
            proc = subprocess.run([binary, 'run', str(ROOT / 'lune_envlogger/run.luau'), str(path)],
                                  cwd=ROOT, capture_output=True, timeout=20)
        self.assertEqual(proc.returncode, 0, proc.stderr.decode('utf-8', 'replace'))
        result = json.loads(proc.stdout)
        self.assertEqual(result['status'], 'finished', bytes.fromhex(result['error_hex']).decode('utf-8', 'replace'))
        self.assertIn('print("lune smoke")', [bytes.fromhex(v).decode() for v in result['events_hex']])

    def test_portable_core_contract(self):
        binary = Path(os.environ.get('TEST_LUAU', ROOT / '.luau-local' / 'luau'))
        if not binary.is_file():
            self.skipTest('Luau CLI not installed; see lune_envlogger/README.md')
        result = subprocess.run([str(binary), str(ROOT / 'lune_envlogger/spec.luau')],
                                capture_output=True, text=True, timeout=15)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('core tests passed', result.stdout)

    def test_driver_compiles_when_luau_available(self):
        compiler = ROOT / '.luau-local' / 'luau-compile'
        if not compiler.is_file():
            self.skipTest('Luau compiler not installed')
        for file in ('logger.luau', 'run.luau'):
            result = subprocess.run([str(compiler), str(ROOT / 'lune_envlogger' / file)],
                                    capture_output=True, timeout=15)
            self.assertEqual(result.returncode, 0, result.stderr.decode('utf-8', 'replace'))
