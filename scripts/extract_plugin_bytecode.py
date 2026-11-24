#!/usr/bin/env python3
"""Extract Luau bytecode from Studio's binary .rbxm plugins for inspection.

Does not decompile, execute, or integrate these scripts into the CatLog VM.
Only properties encoded as length-prefixed strings are interpreted.
"""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import struct

MAGIC = b'<roblox!\x89\xff\r\n\x1a\n\x00\x00'
MAX_CHUNK = 128 * 1024 * 1024
MAX_OUTPUT = 128 * 1024 * 1024
MAX_INPUT = 128 * 1024 * 1024
MAX_COUNT = 100_000


def read_u32(data: bytes, offset: int) -> tuple[int, int]:
    if offset < 0 or offset + 4 > len(data):
        raise ValueError('truncated integer')
    return struct.unpack_from('<I', data, offset)[0], offset + 4


def read_string(data: bytes, offset: int) -> tuple[bytes, int]:
    size, offset = read_u32(data, offset)
    if size > MAX_CHUNK or size > len(data) - offset:
        raise ValueError('truncated or oversized string')
    return data[offset:offset + size], offset + size


def decode_chunk(raw: bytes, uncompressed: int) -> bytes:
    if uncompressed > MAX_CHUNK:
        raise ValueError('chunk exceeds size limit')
    if raw.startswith(b'\x28\xb5\x2f\xfd'):
        try:
            import zstandard
        except ImportError as exc:
            raise ValueError('zstd chunk: install zstandard (python -m pip install zstandard)') from exc
        try:
            data = zstandard.ZstdDecompressor().decompress(raw, max_output_size=uncompressed)
        except zstandard.ZstdError as exc:
            raise ValueError('invalid Zstandard chunk') from exc
    else:
        try:
            import lz4.block
        except ImportError as exc:
            raise ValueError('LZ4 chunk: install lz4 (python -m pip install lz4)') from exc
        try:
            data = lz4.block.decompress(raw, uncompressed_size=uncompressed)
        except lz4.block.LZ4BlockError as exc:
            raise ValueError('invalid LZ4 chunk') from exc
    if len(data) != uncompressed:
        raise ValueError('chunk length mismatch')
    return data


def parse(model: bytes) -> list[dict]:
    if len(model) > MAX_INPUT or len(model) < 32 or not model.startswith(MAGIC):
        raise ValueError('not a supported binary .rbxm, or input too large')
    offset = 32
    classes: dict[int, tuple[str, int]] = {}
    properties: dict[tuple[int, str], tuple[int, list[bytes]]] = {}
    saw_end = False
    while offset < len(model):
        if offset + 16 > len(model):
            raise ValueError('truncated chunk header')
        tag = model[offset:offset + 4]
        compressed, unpacked, _ = struct.unpack_from('<III', model, offset + 4)
        offset += 16
        size = compressed or unpacked
        if size > MAX_CHUNK or unpacked > MAX_CHUNK or size > len(model) - offset:
            raise ValueError('truncated or oversized chunk')
        raw = model[offset:offset + size]
        offset += size
        # Only decode the chunks needed for this inventory. Other chunk types
        # contain hierarchy, signatures, properties, etc. and are not changed.
        if tag not in (b'INST', b'PROP', b'END\x00'):
            continue
        data = decode_chunk(raw, unpacked) if compressed else raw
        if tag == b'END\x00':
            saw_end = True
            break
        cid, pos = read_u32(data, 0)
        if tag == b'INST':
            name, pos = read_string(data, pos)
            if pos >= len(data): raise ValueError('truncated INST header')
            pos += 1  # service flag
            count, pos = read_u32(data, pos)
            if cid in classes or count > MAX_COUNT:
                raise ValueError('duplicate class or excessive instance count')
            classes[cid] = (name.decode('utf8', 'replace'), count)
        else:
            name, pos = read_string(data, pos)
            if pos >= len(data): raise ValueError('truncated PROP header')
            kind = data[pos]
            pos += 1
            name = name.decode('utf8', 'replace')
            if name not in ('Name', 'Source') or kind not in (0x01, 0x1d):
                continue
            if cid not in classes: raise ValueError('property before class')
            values = []
            for _ in range(classes[cid][1]):
                value, pos = read_string(data, pos)
                values.append(value)
            if pos != len(data) or (cid, name) in properties:
                raise ValueError('unexpected or duplicate property values')
            properties[(cid, name)] = (kind, values)
    if not saw_end: raise ValueError('missing END chunk')
    result = []
    total = 0
    for cid, (class_name, count) in classes.items():
        if class_name not in ('ModuleScript', 'Script', 'LocalScript'):
            continue
        source = properties.get((cid, 'Source'))
        names = properties.get((cid, 'Name'))
        if not source: continue
        for i, value in enumerate(source[1]):
            if not value: continue
            total += len(value)
            if total > MAX_OUTPUT: raise ValueError('source output exceeds size limit')
            item_name = names[1][i].decode('utf8', 'replace') if names else ''
            result.append({'class_id': cid, 'index': i, 'class': class_name,
                           'name': item_name, 'property_type': source[0], 'content': value})
    return result


def extract(path: Path, output: Path) -> dict:
    output = output.resolve()
    if output.exists() and any(output.iterdir()):
        raise ValueError('output directory must be empty')
    if path.stat().st_size > MAX_INPUT: raise ValueError('input exceeds size limit')
    model = path.read_bytes()
    scripts = parse(model)
    output.mkdir(parents=True, exist_ok=True)
    records = []
    for item in scripts:
        content = item.pop('content')
        # 0x1d is ProtectedString in the sample; the first byte is the Luau
        # bytecode version there. Do not infer arbitrary versions are text.
        binary = item['property_type'] == 0x1d
        filename = f"{item['class_id']:03d}-{item['index']:06d}." + ('luau-bytecode' if binary else 'lua')
        (output / filename).write_bytes(content)
        item.update(file=filename, size=len(content), sha256=hashlib.sha256(content).hexdigest(),
                    format='protected-string-binary' if binary else 'string',
                    first_byte=content[0])
        records.append(item)
    report = {'input_sha256': hashlib.sha256(model).hexdigest(), 'scripts': records,
              'note': 'Extracted values only. No decompilation or execution; hierarchy is not reconstructed.'}
    (output / 'index.json').write_text(json.dumps(report, indent=2, ensure_ascii=False) + '\n', encoding='utf8')
    return {'scripts': len(records), 'binary': sum(r['format'] == 'protected-string-binary' for r in records),
            'source_strings': sum(r['format'] == 'string' for r in records)}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('model', type=Path)
    parser.add_argument('output', type=Path, help='new or empty directory')
    args = parser.parse_args()
    try:
        print(json.dumps(extract(args.model, args.output), indent=2))
    except (OSError, ValueError) as exc:
        parser.exit(1, f'extraction failed: {exc}\n')


if __name__ == '__main__': main()
