#!/usr/bin/env python3
"""Build an inert reference catalog from local, untrusted offset lists.

Parses text; never downloads, evaluates C++, applies addresses or patches a process.
Line numbers and duplicates are preserved. A declared version is merely a claim
from the source, not verification of a binary, target architecture, or offset.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import re
from pathlib import Path

ASSIGN = re.compile(r'\b([A-Za-z_]\w*)\s*=\s*(?:REBASE\(\s*)?(0x[\da-fA-F]+|INLINED|MERGED|[0-9]+)\b')
NS = re.compile(r'^\s*namespace\s+([A-Za-z_]\w*)\s*\{')
VERSION = re.compile(r'Roblox Version:\s*([^\s*]+)')
CLIENT_VERSION = re.compile(r'ClientVersion\s*=\s*"([^"]+)"')


def parse_text(text: str) -> tuple[list[dict], list[dict]]:
    namespace: list[str] = []
    entries, unknown = [], []
    for number, raw in enumerate(text.splitlines(), 1):
        line = raw.split('//', 1)[0]
        match = NS.search(line)
        if match:
            namespace.append(match.group(1))
            continue
        if re.match(r'^\s*}', line):
            if namespace:
                namespace.pop()
            continue
        if '=' not in line or 'ClientVersion' in line:
            continue
        match = ASSIGN.search(line)
        if not match:
            unknown.append({'line': number, 'text': raw[:256]})
            continue
        name, value = match.groups()
        entry = {'line': number, 'name': name, 'value': value,
                 'namespace': '::'.join(namespace),
                 'notation': 'REBASE' if re.search(r'=\s*REBASE\(', line) else 'literal'}
        entries.append(entry)
    return entries, unknown


def load_source(path: Path, source_id: str, references: list[str], synthetic=False) -> dict:
    data = path.read_bytes()
    if len(data) > 1024 * 1024:
        raise ValueError('source exceeds 1 MiB')
    text = data.decode('utf-8')
    entries, unparsed = parse_text(text)
    version = VERSION.search(text)
    client = CLIENT_VERSION.search(text)
    if unparsed:
        raise ValueError(f'{source_id}: {len(unparsed)} assignments could not be parsed')
    return {'id': source_id, 'references': references,
            'sha256': hashlib.sha256(data).hexdigest() if not synthetic else None,
            'declared_build': version.group(1) if version else None,
            'declared_client_version': client.group(1) if client else None,
            'version_verified': False, 'platform': None,
            'input_note': 'transcribed from user message' if synthetic else 'user-provided or user-linked text',
            'entries': entries}


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('source_directory', type=Path, help='directory containing chat.txt and the five linked files named <id>.txt')
    p.add_argument('output', type=Path)
    args = p.parse_args()
    specs = [('chat', ['user message'], True),
             ('CobraMenacing', ['https://paste.c-net.org/CobraMenacing'], False),
             ('ManicLooked', ['https://paste.c-net.org/ManicLooked'], False),
             ('RooneyDames', ['https://paste.c-net.org/RooneyDames', 'attachment:message (25).txt'], False),
             ('WatchesHayes', ['https://paste.c-net.org/WatchesHayes', 'attachment:message.c'], False),
             ('SpeckMarriage', ['https://paste.c-net.org/SpeckMarriage', 'attachment:day2.c'], False)]
    sources = [load_source(args.source_directory / (name + '.txt'), name, refs, synthetic) for name, refs, synthetic in specs]
    obj = {'schema_version': 1, 'notice': 'Unverified reference data. Not executable; not mapped to a live process.', 'sources': sources}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(obj, indent=2, ensure_ascii=False) + '\n', encoding='utf8')
    for source in sources:
        print(source['id'], len(source['entries']), source['declared_client_version'] or 'unknown version')


if __name__ == '__main__':
    main()
