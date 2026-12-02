"""Reproducible full dump inventory. Presence is not runtime implementation."""
from pathlib import Path
import collections
import hashlib
import json
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from scripts.audit_environment_surface import audit


COPY_FIELDS = {
    'Security': 'security', 'Tags': 'tags', 'Capabilities': 'capabilities',
    'Parameters': 'parameters', 'ReturnType': 'return_type',
    'ValueType': 'value_type', 'ThreadSafety': 'thread_safety',
    'Serialization': 'serialization',
}


def build_catalog(engine: str, dump: dict) -> dict:
    inventory = audit(engine, dump)
    handlers = set(inventory['explicit_method_names'])
    match = re.search(r'local all_services\s*=\s*\{(.*?)\n\}', engine, re.S)
    compatibility = set(re.findall(r'"([A-Za-z0-9_]+)"', match.group(1))) if match else set()
    counts = collections.Counter()
    classes, services = [], []
    for cls in dump['Classes']:
        is_service = 'Service' in cls.get('Tags', [])
        row = {'name': cls['Name'], 'superclass': cls.get('Superclass'),
               'tags': cls.get('Tags', []), 'is_service': is_service, 'declared_members': []}
        if is_service:
            services.append({'name': cls['Name'], 'source': 'api-dump',
                             'catalog_registered': True,
                             'get_service_blocked': cls['Name'] == 'DebuggerManager',
                             'runtime_behavior_verified': False})
            compatibility.discard(cls['Name'])
        for member in cls.get('Members', []):
            kind = member['MemberType']
            counts[kind] += 1
            entry = {'name': member['Name'], 'kind': kind}
            for source, target in COPY_FIELDS.items():
                if source in member:
                    entry[target] = member[source]
            if kind in ('Function', 'YieldFunction'):
                found = member['Name'] in handlers
                entry['handler_name_present'] = found
                entry['status'] = 'name-match-only-not-conformance' if found else 'no-explicit-named-handler'
            else:
                entry['status'] = 'metadata-only-not-conformance'
            row['declared_members'].append(entry)
        classes.append(row)
    services.extend({'name': name, 'source': 'legacy-compatibility', 'catalog_registered': True,
                     'get_service_blocked': False, 'runtime_behavior_verified': False}
                    for name in sorted(compatibility))
    enums = [{'name': enum['Name'], 'items': enum.get('Items', []), 'status': 'dump-metadata'}
             for enum in dump.get('Enums', [])]
    return {
        'schema': 1, 'kind': 'complete-bundled-dump-inventory',
        'runtime_conformance_verified': False,
        'warning': 'All services and declared members in the bundled dump are inventoried, not all implemented. Inherited members resolve through superclass. Handler-name matches do not prove receiver coverage or correct behavior. Dump service registration does not grant native permissions, availability, networking, or backend support. Compatibility services are not native-service claims.',
        'engine_sha256': hashlib.sha256(engine.encode()).hexdigest(),
        'dump_sha256': hashlib.sha256(json.dumps(dump, sort_keys=True, separators=(',', ':')).encode()).hexdigest(),
        'summary': {'classes': len(classes), 'dump_services': sum(c['is_service'] for c in classes),
                    'compatibility_services': len(compatibility), 'catalog_services': len(services),
                    'declared_members': sum(counts.values()), 'members_by_kind': dict(sorted(counts.items())),
                    'enums': len(enums), 'enum_items': sum(len(e['items']) for e in enums),
                    'function_entries_with_name_match': inventory['summary']['method_entries_with_name_match'],
                    'function_entries_without_name_match': inventory['summary']['method_entries_without_name_match'],
                    'yield_function_entries_with_name_match': sum(
                        m['MemberType'] == 'YieldFunction' and m['Name'] in handlers
                        for c in dump['Classes'] for m in c.get('Members', [])),
                    'yield_function_entries_without_name_match': sum(
                        m['MemberType'] == 'YieldFunction' and m['Name'] not in handlers
                        for c in dump['Classes'] for m in c.get('Members', []))},
        'services': sorted(services, key=lambda s: s['name']), 'classes': classes, 'enums': enums,
    }


def main():
    if len(sys.argv) != 2:
        print('usage: python scripts/build_api_catalog.py output.json')
        return 2
    report = build_catalog((ROOT/'main.luau').read_text(), json.loads((ROOT/'core/io/apidump.json').read_text()))
    Path(sys.argv[1]).write_text(json.dumps(report, indent=2, ensure_ascii=False)+'\n')
    print(json.dumps(report['summary'], sort_keys=True))
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
