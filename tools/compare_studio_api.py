#!/usr/bin/env python3
"""Compare two Roblox Studio API metadata dumps, not engine implementations.

No network access or sample execution: the caller supplies two JSON files.
"""
import argparse
import json
from pathlib import Path

MAX_BYTES = 32 * 1024 * 1024


def load_dump(path):
    path = Path(path)
    with path.open('rb') as stream:
        raw = stream.read(MAX_BYTES + 1)
    if len(raw) > MAX_BYTES:
        raise ValueError('API dump exceeds 32 MiB')
    data = json.loads(raw)
    if not isinstance(data, dict) or not isinstance(data.get('Classes'), list) or not isinstance(data.get('Enums'), list):
        raise ValueError('expected API dump with Classes and Enums arrays')
    return data


def keyed(items, fields, label):
    result = {}
    for item in items:
        if not isinstance(item, dict) or any(not isinstance(item.get(f), str) or not item[f] for f in fields):
            raise ValueError(f'invalid {label}')
        key = tuple(item[f] for f in fields)
        if key in result:
            raise ValueError(f'duplicate {label}: {key}')
        result[key] = item
    return result


def shape(member):
    # Names, tags, signatures and security are metadata only. Ignore ordering
    # of tags but preserve parameter order, types and defaults.
    fields = ('ValueType', 'ReturnType', 'Parameters', 'Security', 'ThreadSafety', 'Tags')
    result = {k: member[k] for k in fields if k in member}
    if isinstance(result.get('Tags'), list):
        result['Tags'] = sorted(result['Tags'], key=lambda value: json.dumps(value, sort_keys=True, ensure_ascii=False))
    return result


def compare(before, after):
    old_classes = keyed(before['Classes'], ('Name',), 'class')
    new_classes = keyed(after['Classes'], ('Name',), 'class')
    old_enums = keyed(before['Enums'], ('Name',), 'enum')
    new_enums = keyed(after['Enums'], ('Name',), 'enum')

    def names(keys):
        return sorted(key[0] for key in keys)

    def members(classes):
        output = {}
        for (name,), cls in classes.items():
            if not isinstance(cls.get('Members'), list):
                raise ValueError(f'invalid members for class {name}')
            for (kind, member_name), member in keyed(cls['Members'], ('MemberType', 'Name'), 'member').items():
                output[(name, kind, member_name)] = member
        return output

    old_members, new_members = members(old_classes), members(new_classes)
    common = old_members.keys() & new_members.keys()
    changed = [key for key in common if shape(old_members[key]) != shape(new_members[key])]
    superclass_changes = sorted(name[0] for name in old_classes.keys() & new_classes.keys()
                                if old_classes[name].get('Superclass') != new_classes[name].get('Superclass'))
    return {
        'note': 'API metadata comparison only; it does not implement Roblox services or verify runtime behavior.',
        'before': {'classes': len(old_classes), 'members': len(old_members), 'enums': len(old_enums)},
        'after': {'classes': len(new_classes), 'members': len(new_members), 'enums': len(new_enums)},
        'classes_added': names(new_classes.keys() - old_classes.keys()),
        'classes_removed': names(old_classes.keys() - new_classes.keys()),
        'superclass_changed': superclass_changes,
        'enums_added': names(new_enums.keys() - old_enums.keys()),
        'enums_removed': names(old_enums.keys() - new_enums.keys()),
        'members_added': [list(key) for key in sorted(new_members.keys() - old_members.keys())],
        'members_removed': [list(key) for key in sorted(old_members.keys() - new_members.keys())],
        'members_changed': [list(key) for key in sorted(changed)],
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('before', help='baseline API dump JSON')
    parser.add_argument('after', help='newer API dump JSON')
    args = parser.parse_args()
    try:
        print(json.dumps(compare(load_dump(args.before), load_dump(args.after)), ensure_ascii=False, indent=2))
    except (OSError, ValueError, TypeError, KeyError) as exc:
        parser.exit(2, f'API comparison failed: {exc}\n')


if __name__ == '__main__':
    main()
