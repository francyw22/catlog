"""Constant folding is bounded, literal-only, and reported as partial."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
FIXTURE = ROOT / 'tests/fixtures/offline-positional-loader.luau'


class PositionalXorTests(unittest.TestCase):
    def probe(self, code):
        lune = Path(os.environ.get('CATLOG_TEST_LUNE', ROOT / 'lune'))
        if not lune.is_file():
            self.skipTest('Lune unavailable')
        with tempfile.TemporaryDirectory() as td:
            source, out = Path(td) / 'in.lua', Path(td) / 'out.lua'
            source.write_text(code)
            run = subprocess.run([str(lune), 'run', 'main.luau', str(source), str(out)],
                                 cwd=ROOT, capture_output=True, text=True, timeout=30)
            self.assertEqual(run.returncode, 0, run.stdout + run.stderr)
            self.assertTrue(out.is_file(), run.stdout + run.stderr)
            return run.stdout, out.read_text()

    def test_folds_exact_helper_without_trace(self):
        log, out = self.probe(FIXTURE.read_text())
        self.assertIn('literal strings folded: 1', log)
        self.assertIn('local msg = "hello; safe"', out)
        self.assertIn('if not r.Success then return end', out)
        self.assertNotIn('request({Url =', out)

    def test_helper_mutation_fails_closed(self):
        src = FIXTURE.read_text().replace('local msg =', '_k4at=7\nlocal msg =')
        log, out = self.probe(src)
        self.assertIn('literal strings folded: 0', log)
        self.assertIn('local msg = _czrb(', out)

    def test_library_mutation_fails_closed(self):
        src = FIXTURE.read_text().replace('local msg =', 'string.byte = function() return 1 end\nlocal msg =')
        log, out = self.probe(src)
        self.assertIn('literal strings folded: 0', log)
        self.assertIn('local msg = _czrb(', out)

    def test_nonliteral_decoder_use_fails_closed(self):
        src = FIXTURE.read_text().replace('local r =', 'local z = _czrb(msg)\nlocal r =')
        log, out = self.probe(src)
        self.assertIn('literal strings folded: 0', log)
        self.assertIn('local msg = _czrb(', out)

    def test_native_vector_and_bit_buffer_when_supported(self):
        log, _ = self.probe('''
if type(vector) == "table" then
 local v=vector.create(1,2,3)
 assert(vector.magnitude(v)>3)
 print("native vector available")
else
 assert(type(vector)=="function" or vector==nil)
 print("legacy vector")
end
if buffer.readbits and buffer.writebits then
 local b=buffer.create(2)
 buffer.writebits(b,3,5,21)
 assert(buffer.readbits(b,3,5)==21)
 print("native bit buffer available")
end
''')
        self.assertNotIn('COROUTINE ERROR:', log)
        self.assertTrue('native vector available' in log or 'legacy vector' in log)

if __name__ == '__main__':
    unittest.main()
