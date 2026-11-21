import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools'))
from compare_studio_api import compare, load_dump


def dump(classes=(), enums=()):
    return {'Classes': list(classes), 'Enums': [{'Name': name} for name in enums]}


def cls(name, members=(), superclass='Instance'):
    return {'Name': name, 'Superclass': superclass, 'Members': list(members)}


class StudioMetadataComparison(unittest.TestCase):
    def test_add_remove_change_and_order_independent_tags(self):
        old = dump([cls('A', [{'Name':'X', 'MemberType':'Property', 'Tags':['B','A'], 'ValueType':{'Name':'int'}},
                               {'Name':'F', 'MemberType':'Function', 'Parameters':[]}]), cls('Removed')], ['Old'])
        new = dump([cls('A', [{'Name':'X', 'MemberType':'Property', 'Tags':['A','B'], 'ValueType':{'Name':'int'}},
                               {'Name':'F', 'MemberType':'Function', 'Parameters':[{'Name':'x'}]},
                               {'Name':'Signal', 'MemberType':'Event'}], superclass='Object'), cls('Added')], ['New'])
        result = compare(old, new)
        self.assertEqual(result['classes_added'], ['Added'])
        self.assertEqual(result['classes_removed'], ['Removed'])
        self.assertEqual(result['superclass_changed'], ['A'])
        self.assertEqual(result['enums_added'], ['New'])
        self.assertEqual(result['enums_removed'], ['Old'])
        self.assertEqual(result['members_added'], [['A', 'Event', 'Signal']])
        self.assertEqual(result['members_changed'], [['A', 'Function', 'F']])

    def test_full_dump_tags_can_mix_strings_and_objects(self):
        member = {'Name':'X', 'MemberType':'Property', 'Tags':['Hidden', {'Name':'Internal'}]}
        reverse = {'Name':'X', 'MemberType':'Property', 'Tags':[{'Name':'Internal'}, 'Hidden']}
        result = compare(dump([cls('A', [member])]), dump([cls('A', [reverse])]))
        self.assertEqual(result['members_changed'], [])

    def test_rejects_duplicate_and_malformed_entries(self):
        with self.assertRaisesRegex(ValueError, 'duplicate class'):
            compare(dump([cls('A'), cls('A')]), dump())
        with self.assertRaisesRegex(ValueError, 'duplicate member'):
            compare(dump([cls('A', [{'Name':'X','MemberType':'Property'}] * 2)]), dump())
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / 'bad.json'
            path.write_text(json.dumps({'Classes': []}))
            with self.assertRaisesRegex(ValueError, 'Classes and Enums'):
                load_dump(path)

    def test_cli_rejects_non_json(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / 'bad.json'
            path.write_text('{broken')
            proc = subprocess.run([sys.executable, str(ROOT / 'tools/compare_studio_api.py'), str(path), str(path)], capture_output=True)
        self.assertEqual(proc.returncode, 2)
        self.assertIn(b'API comparison failed', proc.stderr)

    def test_oversized_input_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / 'big.json'
            with path.open('wb') as f:
                f.truncate(32 * 1024 * 1024 + 1)
            with self.assertRaisesRegex(ValueError, '32 MiB'):
                load_dump(path)
