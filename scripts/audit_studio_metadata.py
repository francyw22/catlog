#!/usr/bin/env python3
"""Compare CatLog's API metadata with documentation shipped in Roblox Studio.

This inventory uses names and inheritance; it does not prove semantics, exact
signatures, security permissions, nor that the runtime behaves like Studio.
Inputs are local files from an official Studio distribution. No code is run.
"""
from __future__ import annotations
import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path
import xml.etree.ElementTree as ET


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open('rb') as f:
        for block in iter(lambda: f.read(1024 * 1024), b''):
            h.update(block)
    return h.hexdigest()


def audit(documentation: Path, metadata: Path, dump: Path) -> dict:
    docs = json.loads(documentation.read_text(encoding='utf-8'))
    api = json.loads(dump.read_text(encoding='utf-8'))
    classes = {v['Name']: v for v in api['Classes']}
    missing_classes, missing_members = [], []
    doc_classes = count = 0
    for key, obj in docs.items():
        prefix = '@roblox/globaltype/'
        if not key.startswith(prefix) or not isinstance(obj, dict):
            continue
        name = key[len(prefix):]
        if any(c in name for c in './') or '/classes/' not in obj.get('learn_more_link', ''):
            continue
        doc_classes += 1
        if name not in classes:
            missing_classes.append(name)
            continue
        for member in (obj.get('keys') or {}):
            count += 1
            current, seen = name, set()
            while current in classes and current not in seen:
                seen.add(current)
                cls = classes[current]
                if any(item['Name'] == member for item in cls['Members']):
                    break
                current = cls['Superclass']
            else:
                missing_members.append([name, member])
    item_counts = Counter(item.attrib.get('class', '') for item in ET.parse(metadata).getroot().iter('Item'))
    return {
        'input_sha256': {'studio_docs_en': sha256(documentation), 'studio_reflection': sha256(metadata),
                         'catlog_api_dump': sha256(dump)},
        'studio_documentation_entries': len(docs), 'documented_classes': doc_classes,
        'documented_class_names_absent_from_dump': sorted(missing_classes),
        'documented_member_names_compared': count,
        'documented_member_names_absent_from_dump': sorted(missing_members),
        'dump_classes': len(classes), 'dump_enums': len(api.get('Enums', [])),
        'reflection_item_counts': dict(sorted(item_counts.items())),
        'limitations': 'Name comparison only; documentation is not a complete API dump. The dump provenance and behavioral equivalence are not established.',
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('documentation', type=Path, help='English Studio API documentation JSON')
    parser.add_argument('reflection', type=Path, help='Studio ReflectionMetadata.xml')
    parser.add_argument('--dump', type=Path, default=Path(__file__).resolve().parents[1] / 'core/io/apidump.json')
    args = parser.parse_args()
    print(json.dumps(audit(args.documentation, args.reflection, args.dump), indent=2, ensure_ascii=False))


if __name__ == '__main__':
    main()
