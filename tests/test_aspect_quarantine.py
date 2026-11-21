"""Static guardrails for the untrusted upstream snapshot; never execute it."""
import hashlib
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
ASPECT = ROOT / 'aspect_envlogger'


class AspectQuarantineTests(unittest.TestCase):
    def test_snapshot_is_pinned(self):
        expected = {
            'aspect.luau': '830501f273f2586c4759d129a7d6456160b84f4be45581ed78935f7ed1f4757e',
            'core/io/apidump.json': '88de6ce88153b2c7d226d7c2d22752e6e04d266c28b36809d9d61bf8256cf6bd',
        }
        for path, digest in expected.items():
            self.assertEqual(hashlib.sha256((ASPECT / path).read_bytes()).hexdigest(), digest)

    def test_upstream_exposes_host_apis_and_is_not_active(self):
        source = (ASPECT / 'aspect.luau').read_text(encoding='utf-8')
        self.assertIn('require = require,', source)
        self.assertIn('_G = _G,', source)
        self.assertIn('return fs.readFile(s)', source)
        runner = (ROOT / 'tools/run_lune_isolated.sh').read_text(encoding='utf-8')
        engine = (ROOT / 'catlog/engine.py').read_text(encoding='utf-8')
        self.assertIn('/lune_envlogger', runner)
        self.assertIn('return lune_engine.deobfuscate', engine)
        self.assertNotIn('aspect_envlogger', runner)

    def test_no_upstream_input_or_output_sample(self):
        self.assertFalse((ASPECT / 'core/io/obfuscated.lua').exists())
        self.assertFalse((ASPECT / 'core/io/dumped_output.lua').exists())
