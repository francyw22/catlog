import hashlib
import importlib.util
import io
from pathlib import Path
import tempfile
import unittest
import zipfile

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('studio_import', ROOT / 'scripts/import_studio.py')
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


def nested(entries):
    data = io.BytesIO()
    with zipfile.ZipFile(data, 'w', zipfile.ZIP_DEFLATED) as z:
        for name, content in entries:
            z.writestr(name, content)
    return data.getvalue()


def bundle(path, sources, corrupt=False):
    packages = {
        'extracontent-scripts.zip': nested(sources),
        'extracontent-luapackages.zip': nested([('Packages\\Example.luau', 'return 2')]),
    }
    entries = ['v0']
    with zipfile.ZipFile(path, 'w') as z:
        for name, data in packages.items():
            digest = hashlib.md5(data).hexdigest()
            entries.extend([name, '0' * 32 if corrupt else digest, str(len(data)), '0'])
            z.writestr('paquetes/' + name, data)
        z.writestr('manifiestos/rbxPkgManifest.txt', '\n'.join(entries))


class StudioImportTests(unittest.TestCase):
    def test_extracts_only_luau_or_lua_and_normalizes_paths(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            bundle(root/'input.zip', [('CoreScripts\\A.lua', 'return 1'), ('file.exe', 'ignore')])
            report = module.extract(root/'input.zip', root/'out')
            self.assertEqual(report['source_files'], {'scripts': 1, 'luapackages': 1})
            self.assertEqual((root/'out/scripts/CoreScripts/A.lua').read_text(), 'return 1')
            self.assertFalse((root/'out/scripts/file.exe').exists())

    def test_rejects_paths_that_escape_destination(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            bundle(root/'input.zip', [('../../escape.lua', 'bad')])
            with self.assertRaises(ValueError): module.extract(root/'input.zip', root/'out')
            self.assertFalse((root/'escape.lua').exists())

    def test_rejects_bad_manifest_hash(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            bundle(root/'input.zip', [('ok.lua', 'return 1')], corrupt=True)
            with self.assertRaisesRegex(ValueError, 'integrity'): module.extract(root/'input.zip', root/'out')

    def test_refuses_nonempty_destination(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            bundle(root/'input.zip', [('ok.lua', 'return 1')])
            (root/'out').mkdir()
            (root/'out'/'keep').write_text('keep')
            with self.assertRaisesRegex(ValueError, 'empty'): module.extract(root/'input.zip', root/'out')
            self.assertEqual((root/'out'/'keep').read_text(), 'keep')
