#!/usr/bin/env python3
"""Extend catlog's API surface with the francyw22/ROBLOX 2016 source.

Parses the C++ Reflection descriptors of the ROBLOX repo (class names +
superclasses from DescribedCreatable declarations, properties from
BoundProp, functions from BoundFuncDesc, yield functions from
BoundYieldFuncDesc, events from EventDesc, enums from EnumDesc addPair)
and merges them into catlog's apidump.json (same schema the engine
already consumes: Classes[{Name, Superclass, Members[]}], Enums[...]).

Also writes the repo's service list to a file the engine-side patch
consumes, and prints a coverage report: what is new vs catlog's 887
classes.

Usage: python3 scripts/extend_apisurface.py [--repo PATH] [--dry]
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

CATLOG = Path('/home/z/my-project/repos/catlog')
REPO = Path('/home/z/my-project/repos/ROBLOX')
DUMP = CATLOG / 'catlog' / 'core' / 'io' / 'apidump.json'

# class -> superclass from DescribedCreatable<Class, Super, sClass>
CREATABLE = re.compile(
    r'DescribedCreatable<\s*([A-Za-z0-9_]+)\s*,\s*([A-Za-z0-9_:]+)\s*,\s*s\1')
PROP = re.compile(
    r'Reflection::(?:BoundProp|PropDescriptor)<[^;]*?>\s+\w+::(\w+)\s*\(\s*"([^"]+)"')
FUNC = re.compile(
    r'Reflection::(?:BoundFuncDesc|FuncDesc)<\s*([A-Za-z0-9_]+)\s*,.*?>\s+\w+\(\s*&\w+::\w+,\s*"([^"]+)"', re.S)
YIELD = re.compile(
    r'Reflection::(?:BoundYieldFuncDesc|YieldFuncDesc)<\s*([A-Za-z0-9_]+)\s*,.*?>\s+\w+\(\s*&\w+::\w+,\s*"([^"]+)"', re.S)
EVENT = re.compile(
    r'Reflection::EventDesc<\s*([A-Za-z0-9_]+)\s*,.*?>\s+\w+\(\s*&\w+::\w+Signal?,\s*"([^"]+)"', re.S)
ENUM_PAIR = re.compile(
    r'addPair\(\s*[^,]+,\s*"([^"]+)"\s*\)')
# services: classes that appear in a .cpp as `className == "X"` service registration
SERVICE_HINT = re.compile(r's([A-Z][A-Za-z0-9]*)Service\b')

# superclasses that exist in catlog's dump (Instance, GuiLayerCollector...);
# C++-side names that only make sense in the engine internals get mapped down
SUPER_MAP = {
    'Base': 'Instance',
    'Service': 'Instance',
    'DescribedCreatable': 'Instance',
}

# C++ names that are engine internals, not Roblox API surface: reject.
# (prop_*/desc_* variables caught by looser regexes, studio verbs, profiler
# counters, settings pages...) A real Roblox class name is CamelCase, starts
# uppercase, has no separator prefixes, and is >= 3 chars.
NAME_OK = re.compile(r'^[A-Z][a-z0-9]+(?:[A-Z][a-z0-9]+)+$|^Instance$|^Workspace$|^Terrain$|^Part$|^Wedge$')

# 2016-era classes whose modern Roblox name differs; map to the modern one
# so the engine's proxies resolve members the way scripts expect them.
MODERN_ALIAS = {
    'ModelInstance': 'Model',
    'ChatService': 'Chat',
    'DebrisService': 'Debris',
    'StarterGuiService': 'StarterGui',
    'StarterPlayerService': 'StarterPlayer',
    'StatsService': 'Stats',
    'PersonalServerService': 'Players',
    'PlatformService': 'AppUpdateService',
    # C++ class name -> real Roblox class name (sDoubleValue = "NumberValue")
    'DoubleValue': 'NumberValue',
}


def _valid_class(name: str) -> bool:
    if name.startswith(('prop_', 'desc_')):
        return False
    if not NAME_OK.match(name):
        return False
    if name.endswith(('Verb', 'Command', 'Count', 'Item', 'Button')):
        # engine-internal verbs/counters/toolbar buttons, not surface
        return False
    return True


def parse_repo(repo: Path):
    classes: dict[str, dict] = {}      # name -> {Superclass, Members{}}
    enum_pairs: dict[str, list] = {}   # enum holder -> item names
    services: set[str] = set()

    files = list((repo / 'App' / 'include' / 'v8datamodel').glob('*.h'))
    files += list((repo / 'App' / 'v8datamodel').glob('*.cpp'))
    files += list((repo / 'App' / 'include' / 'v8tree').glob('*.h'))
    files += list((repo / 'App' / 'v8tree').glob('*.cpp'))

    for f in files:
        try:
            text = f.read_text(errors='replace')
        except OSError:
            continue
        for m in CREATABLE.finditer(text):
            cls, sup = m.group(1), m.group(2)
            sup = SUPER_MAP.get(sup, sup)
            entry = classes.setdefault(cls, {'Superclass': sup, 'Members': {}})
            # keep the most specific superclass seen (shortest chain wins)
            if entry['Superclass'] in ('Instance',) and sup != 'Instance':
                entry['Superclass'] = sup
        for m in PROP.finditer(text):
            cls, name = m.group(1), m.group(2)
            classes.setdefault(cls, {'Superclass': 'Instance', 'Members': {}})['Members'][name] = {
                'MemberType': 'Property', 'ValueType': None}
        for m in FUNC.finditer(text):
            cls, name = m.group(1), m.group(2)
            classes.setdefault(cls, {'Superclass': 'Instance', 'Members': {}})['Members'][name] = {
                'MemberType': 'Function'}
        for m in YIELD.finditer(text):
            cls, name = m.group(1), m.group(2)
            classes.setdefault(cls, {'Superclass': 'Instance', 'Members': {}})['Members'][name] = {
                'MemberType': 'YieldFunction'}
        for m in EVENT.finditer(text):
            cls, name = m.group(1), m.group(2)
            classes.setdefault(cls, {'Superclass': 'Instance', 'Members': {}})['Members'][name] = {
                'MemberType': 'Event'}
        for m in SERVICE_HINT.finditer(text):
            services.add(m.group(1) + 'Service')

    # enums: pair items grouped per file (one EnumDesc per file scope is
    # the common layout; good enough for coverage purposes)
    for f in (repo / 'App' / 'v8datamodel').glob('*.cpp'):
        text = f.read_text(errors='replace')
        if 'EnumDesc<' not in text:
            continue
        holder = f.stem
        items = enum_pairs.setdefault(holder, [])
        for m in ENUM_PAIR.finditer(text):
            items.append(m.group(1))

    return classes, enum_pairs, services


VT_EMPTY = {'Category': 'Primitive', 'Name': 'string'}


def main() -> int:
    dry = '--dry' in sys.argv
    dump = json.loads(DUMP.read_text())
    known = {c['Name'] for c in dump['Classes']}
    known_members = {c['Name']: {m['Name'] for m in c['Members']} for c in dump['Classes']}
    known_enums = {e['Name'] for e in dump['Enums']}

    classes, enum_pairs, services = parse_repo(REPO)

    new_classes, new_members, merged = 0, 0, 0
    by_name = {c['Name']: c for c in dump['Classes']}

    for cls, data in sorted(classes.items()):
        if not _valid_class(cls):
            continue
        cls = MODERN_ALIAS.get(cls, cls)
        if cls in known:
            target = by_name[cls]
            names = {m['Name'] for m in target['Members']}
            for mname, mdata in data['Members'].items():
                if mname in names:
                    continue
                target['Members'].append({
                    'Name': mname,
                    'MemberType': mdata['MemberType'],
                    'Category': 'Data' if mdata['MemberType'] == 'Property' else 'Class',
                    'Security': {'Read': 'None', 'Write': 'None'},
                    'Serialization': {'CanLoad': False, 'CanSave': False},
                    'Tags': ['NotScriptable'] if mdata['MemberType'] != 'Property' else [],
                    'ValueType': VT_EMPTY,
                })
                new_members += 1
            merged += 1
        else:
            dump['Classes'].append({
                'Name': cls,
                'Superclass': data['Superclass'],
                'Tags': ['NotCreatable' if cls.endswith('Verb') or cls.endswith('Command') else ''],
                'Members': [{
                    'Name': mname,
                    'MemberType': mdata['MemberType'],
                    'Category': 'Data' if mdata['MemberType'] == 'Property' else 'Class',
                    'Security': {'Read': 'None', 'Write': 'None'},
                    'Serialization': {'CanLoad': False, 'CanSave': False},
                    'Tags': [],
                    'ValueType': VT_EMPTY,
                } for mname, mdata in sorted(data['Members'].items())],
            })
            new_classes += 1

    # enums: only add whole new enum types (name = class holding it) when
    # the name itself looks like an enum (has 2+ pairs and no clash)
    for holder, items in enum_pairs.items():
        if len(items) < 2:
            continue
        name = 'Rbx' + holder  # avoid clobbering real Roblox enum names
        if name in known_enums:
            continue
        seen = set()
        uniq = [i for i in items if not (i in seen or seen.add(i))]
        dump['Enums'].append({'Name': name, 'Items': [
            {'Name': i, 'Value': v} for v, i in enumerate(uniq)]})

    if not dry:
        DUMP.write_text(json.dumps(dump, separators=(',', ':')))
        out = CATLOG / 'catlog' / 'core' / 'io' / 'repo_services.txt'
        out.write_text('\n'.join(sorted(services)) + '\n')

    n_enums = len(dump['Enums'])
    print(f'classes in dump now: {len(dump["Classes"])} (was {len(known)})')
    print(f'  new classes: {new_classes}, new members on known classes: {new_members}, '
          f'known classes touched: {merged}')
    print(f'enums in dump now: {n_enums}')
    print(f'service candidates extracted: {len(services)}')
    if new_classes:
        fresh = [c for c in dump['Classes'] if c['Name'] not in known]
        print('sample new classes:', [c['Name'] for c in fresh[:12]])
    return 0


if __name__ == '__main__':
    sys.exit(main())
