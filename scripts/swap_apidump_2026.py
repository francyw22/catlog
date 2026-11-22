#!/usr/bin/env python3
"""Swap catlog's 2016-era apidump for the current Roblox Studio dump.

Source: MaximumADHD/Roblox-Client-Tracker master API-Dump.json
(955 classes / 664 enums, generated from the live Studio client).

Conservative merge: the new dump is authoritative for classes/enums it
knows. Classes present in our old dump but ABSENT in the new one (20,
mostly 2016-era internal service shells like MegaClusterInstance) are
re-appended with their old definition so no existing engine surface
shrinks. Members inside shared classes: new wins, old-only members are
kept (again additive only).

Writes catlog/core/io/apidump.json in the exact schema the engine reads:
Classes[{Name, Superclass, Members[]}] with MemberType/ValueType/Tags,
Enums[{Name, Items[{Name, Value}]}].
"""
import json
from pathlib import Path

CATLOG = Path('/home/z/my-project/repos/catlog')
NEW = Path('/tmp/jt/new_dump.json')
OLD = CATLOG / 'catlog' / 'core' / 'io' / 'apidump.json'
OUT = OLD

new = json.loads(NEW.read_text())
old = json.loads(OLD.read_text())

new_classes = {c['Name']: c for c in new['Classes']}
old_classes = {c['Name']: c for c in old['Classes']}

merged = []
# 1) all new-dump classes, in the new dump's order
for c in new['Classes']:
    name = c['Name']
    if name in old_classes:
        # keep old-only members additively (e.g. anything the 2016
        # reflection had that the tracker dump omits)
        oldmem = {m['Name']: m for m in old_classes[name].get('Members', [])}
        seen = {m['Name'] for m in c.get('Members', [])}
        extra = [m for n, m in oldmem.items() if n not in seen]
        if extra:
            c = dict(c)
            c['Members'] = list(c.get('Members', [])) + extra
    merged.append(c)

# 2) old-only classes appended (keeps engine surface from shrinking)
added_back = []
for name, c in old_classes.items():
    if name not in new_classes:
        merged.append(c)
        added_back.append(name)

new_enums = {e['Name']: e for e in new.get('Enums', [])}
old_enums = {e['Name']: e for e in old.get('Enums', [])}
merged_enums = list(new.get('Enums', []))
enum_added_back = []
for name, e in old_enums.items():
    if name not in new_enums:
        merged_enums.append(e)
        enum_added_back.append(name)

out = {
    'Version': new.get('Version', 1),
    'Classes': merged,
    'Enums': merged_enums,
}
OUT.write_text(json.dumps(out))
print('classes: %d (new %d, legacy kept %d)' % (len(merged), len(new_classes), len(added_back)))
print('legacy classes kept:', sorted(added_back)[:10], '...' if len(added_back) > 10 else '')
print('enums: %d (legacy kept %d)' % (len(merged_enums), len(enum_added_back)))
print('size MB: %.1f' % (OUT.stat().st_size / 1e6))
