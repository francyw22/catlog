"""Source-output regressions; no uploaded or native script is executed."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]


class SourceOnlyOutputTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        source = (ROOT / 'main.luau').read_text()
        cls.loader = source.split('loadstring = function(code, cname)', 1)[1].split('\nload = loadstring', 1)[0]
        cls.compilation = cls.loader.split('local chunk, e = _loadstr(', 1)[1]

    def test_compiling_a_stage_does_not_emit_an_execution_statement(self):
        self.assertNotIn('out(', self.compilation)
        self.assertNotIn('loadstring(%q)', self.compilation)

    def test_failed_compile_does_not_dump_source_prefix(self):
        self.assertNotIn('code:sub(1,200)', self.compilation)
        self.assertNotIn('__lerr_', self.compilation)
        self.assertIn('return nil, err_str', self.compilation)

    def test_real_chunk_and_environment_are_unchanged(self):
        self.assertIn('_pcall(_setfenv, chunk, env)', self.compilation)
        self.assertIn('return chunk', self.compilation)
        self.assertIn('_loadstr(code, cname or "loadstring", "t", env)', self.loader)

    def test_capture_remains_internal_and_before_compilation(self):
        self.assertLess(self.loader.index('st._pending_stages'), self.loader.index('local chunk, e = _loadstr('))
        self.assertIn('source=code', self.loader)
        self.assertIn('st._stage_count < 8', self.loader)
        self.assertNotIn('fs.writeFile', self.loader)

    def test_unresolved_http_loader_is_not_silently_deleted(self):
        unresolved = self.loader.split('if code == ""', 1)[0]
        self.assertIn('loadstring(game:HttpGet', unresolved)
        self.assertIn('return mock', unresolved)


if __name__ == '__main__':
    unittest.main()
