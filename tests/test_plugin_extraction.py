import importlib.util
import json
from pathlib import Path
import struct
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('plugin_extract', ROOT / 'scripts/extract_plugin_bytecode.py')
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


def string(value):
    return struct.pack('<I', len(value)) + value


def chunk(tag, payload):
    return tag + struct.pack('<III', 0, len(payload), 0) + payload


def model():
    inst = struct.pack('<I', 2) + string(b'ModuleScript') + b'\x00' + struct.pack('<I', 2)
    names = struct.pack('<I', 2) + string(b'Name') + b'\x01' + string(b'../../bad') + string(b'Empty')
    sources = struct.pack('<I', 2) + string(b'Source') + b'\x1d' + string(b'\x0e\x03example') + string(b'')
    return (module.MAGIC + b'\x00' * (32-len(module.MAGIC)) + chunk(b'INST', inst) +
            chunk(b'PROP', names) + chunk(b'PROP', sources) + chunk(b'END\x00', b'</roblox>'))


class PluginExtractionTests(unittest.TestCase):
    def test_extracts_binary_and_does_not_use_instance_name_as_path(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            source = root / 'model.rbxm'
            source.write_bytes(model())
            summary = module.extract(source, root / 'out')
            self.assertEqual(summary, {'scripts': 1, 'binary': 1, 'source_strings': 0})
            manifest = json.loads((root/'out/index.json').read_text())
            script = manifest['scripts'][0]
            self.assertEqual(script['name'], '../../bad')
            self.assertEqual(script['first_byte'], 14)
            self.assertEqual((root/'out'/script['file']).read_bytes(), b'\x0e\x03example')
            self.assertFalse((root/'bad').exists())

    def test_rejects_truncated_and_non_model_files(self):
        for data in (b'garbage', model()[:-4]):
            with self.subTest(data=data[:10]):
                with self.assertRaises(ValueError): module.parse(data)

    def test_does_not_overwrite_nonempty_output(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            source = root/'model.rbxm'
            source.write_bytes(model())
            (root/'out').mkdir()
            (root/'out'/'existing').write_text('keep')
            with self.assertRaises(ValueError): module.extract(source, root/'out')
            self.assertEqual((root/'out'/'existing').read_text(), 'keep')

    def test_decodes_zstandard_when_installed(self):
        try:
            import zstandard
        except ImportError:
            self.skipTest('optional zstandard dependency not installed')
        original = b'example' * 100
        encoded = zstandard.ZstdCompressor().compress(original)
        self.assertEqual(module.decode_chunk(encoded, len(original)), original)
