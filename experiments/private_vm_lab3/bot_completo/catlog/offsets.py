"""Offline lookup of unverified offsets supplied by users.

This module is reference-only: it does not attach to, read, or write processes.
No version or architecture is inferred from an address or an unversioned list.
"""
from __future__ import annotations
import argparse
import json
from pathlib import Path

CATALOG = Path(__file__).resolve().parents[1] / 'core' / 'offsets' / 'catalog.json'


def load_catalog(path: Path = CATALOG) -> dict:
    data = json.loads(path.read_text(encoding='utf8'))
    if data.get('schema_version') != 1 or not isinstance(data.get('sources'), list):
        raise ValueError('unsupported offset catalog')
    return data


def sources(data: dict) -> list[dict]:
    return [{k: s[k] for k in ('id', 'references', 'sha256', 'declared_build',
                               'declared_client_version', 'version_verified', 'platform')}
            | {'entries': len(s['entries'])} for s in data['sources']]


def lookup(data: dict, name: str, source_id: str | None = None,
           version: str | None = None) -> list[dict]:
    """Find exact names; preserve sources, repeated names and unknown values."""
    result = []
    for source in data['sources']:
        if source_id is not None and source_id.casefold() != source['id'].casefold():
            continue
        if version is not None and version not in (source['declared_build'], source['declared_client_version']):
            continue
        for entry in source['entries']:
            qualified = f"{entry['namespace']}::{entry['name']}" if entry['namespace'] else entry['name']
            if name.casefold() not in (entry['name'].casefold(), qualified.casefold()):
                continue
            result.append({'source': source['id'],
                           'declared_build': source['declared_build'],
                           'declared_client_version': source['declared_client_version'],
                           'version_verified': source['version_verified'], **entry})
    return result


def main() -> None:
    p = argparse.ArgumentParser(description='Look up user-supplied offsets, offline and without patching.')
    sub = p.add_subparsers(dest='command', required=True)
    sub.add_parser('sources', help='List sources and their declared versions')
    query = sub.add_parser('find', help='Find an exact symbol name or namespace-qualified name')
    query.add_argument('name')
    query.add_argument('--source')
    query.add_argument('--version', help='Only a matching declared version; excludes unknown versions')
    args = p.parse_args()
    data = load_catalog()
    out = sources(data) if args.command == 'sources' else lookup(data, args.name, args.source, args.version)
    print(json.dumps(out, indent=2, ensure_ascii=False))


if __name__ == '__main__':
    main()
