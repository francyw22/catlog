import hashlib
import importlib.util
import json
from pathlib import Path
import subprocess
import sys
import unittest

from catlog import offsets

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('offset_import', ROOT / 'scripts/import_offset_catalog.py')
importer = importlib.util.module_from_spec(spec)
spec.loader.exec_module(importer)


class OffsetCatalogTests(unittest.TestCase):
    def setUp(self):
        self.data = offsets.load_catalog()

    def test_all_supplied_sources_and_counts(self):
        self.assertEqual({s['id']: len(s['entries']) for s in self.data['sources']},
                         {'chat':104, 'CobraMenacing':177, 'ManicLooked':177,
                          'RooneyDames':176, 'WatchesHayes':515, 'SpeckMarriage':470})
        self.assertTrue(all(not s['version_verified'] and s['platform'] is None for s in self.data['sources']))

    def test_user_offsets_unknown_and_duplicates_preserved(self):
        found = offsets.lookup(self.data, 'integrity', 'chat')
        self.assertEqual(len(found), 103)
        self.assertTrue(all(r['declared_client_version'] is None for r in found))
        self.assertGreater(sum(int(r['value'], 16) == 0x01285485 for r in found), 1)
        self.assertEqual(offsets.lookup(self.data, 'integrity', 'chat', '0.743.0.7431129'), [])
        self.assertEqual(len(offsets.lookup(self.data, 'ProcssCheck', 'chat')), 1)

    def test_separate_versions_and_namespaces(self):
        a = offsets.lookup(self.data, 'LuaBPrint', version='0.743.0.7431129')
        b = offsets.lookup(self.data, 'Offsets::LuaB::LuaBPrint', version='0.743.0.7431134')
        self.assertEqual((len(a), len(b)), (1, 1))
        self.assertNotEqual(a[0]['value'], b[0]['value'])
        self.assertTrue(a[0]['notation'] == 'REBASE' and not a[0]['version_verified'])

    def test_inlined_and_merged_are_not_addresses(self):
        result = offsets.lookup(self.data, 'lua_resumeerror', 'SpeckMarriage')
        self.assertEqual(result[0]['value'], 'INLINED')
        self.assertEqual(offsets.lookup(self.data, 'luaD_pcall', 'SpeckMarriage')[0]['value'], 'MERGED')

    def test_parser_preserves_namespaces_unknowns_and_duplicates(self):
        data, unmatched = importer.parse_text('namespace Offsets {\n namespace LuaB {\n inline constexpr size_t A = REBASE(0x30);\n A = INLINED\n A = MERGED\n B = complicated()\n }\n}\n')
        self.assertEqual([v['value'] for v in data], ['0x30', 'INLINED', 'MERGED'])
        self.assertTrue(all(v['namespace'] == 'Offsets::LuaB' for v in data))
        self.assertEqual(unmatched[0]['line'], 6)

    def test_cli_emits_json(self):
        proc = subprocess.run([sys.executable, '-m', 'catlog.offsets', 'find', 'LuaBPrint',
                               '--version', '0.743.0.7431129'], cwd=ROOT,
                              capture_output=True, text=True, timeout=10, check=True)
        self.assertEqual(json.loads(proc.stdout)[0]['source'], 'CobraMenacing')
