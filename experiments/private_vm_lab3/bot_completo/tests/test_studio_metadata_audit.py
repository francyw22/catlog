import importlib.util
import json
from pathlib import Path
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('studio_metadata_audit', ROOT / 'scripts/audit_studio_metadata.py')
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


class MetadataAuditTests(unittest.TestCase):
    def test_inherited_members_and_missing_names(self):
        docs = {
            '@roblox/globaltype/Base': {'learn_more_link': 'https://create.roblox.com/docs/reference/engine/classes/Base', 'keys': {'Name': 'x'}},
            '@roblox/globaltype/Child': {'learn_more_link': 'https://create.roblox.com/docs/reference/engine/classes/Child', 'keys': {'Name': 'x', 'Known': 'y', 'Missing': 'z'}},
            '@roblox/globaltype/Absent': {'learn_more_link': 'https://create.roblox.com/docs/reference/engine/classes/Absent', 'keys': {}},
            '@roblox/global/Vector3': {'keys': {'new': 'x'}},
        }
        api = {'Classes': [
            {'Name': 'Base', 'Superclass': '<<<ROOT>>>', 'Members': [{'Name': 'Name'}]},
            {'Name': 'Child', 'Superclass': 'Base', 'Members': [{'Name': 'Known'}]},
        ], 'Enums': []}
        xml = '<roblox><Item class="ReflectionMetadataClass"/><Item class="ReflectionMetadataMember"/></roblox>'
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp); a = root/'docs.json'; b = root/'reflection.xml'; c = root/'api.json'
            a.write_text(json.dumps(docs)); b.write_text(xml); c.write_text(json.dumps(api))
            report = module.audit(a,b,c)
        self.assertEqual(report['documented_classes'], 3)
        self.assertEqual(report['documented_class_names_absent_from_dump'], ['Absent'])
        self.assertEqual(report['documented_member_names_compared'], 4)
        self.assertEqual(report['documented_member_names_absent_from_dump'], [['Child', 'Missing']])
        self.assertEqual(report['reflection_item_counts']['ReflectionMetadataMember'], 1)
        self.assertEqual(len(report['input_sha256']['studio_docs_en']), 64)
