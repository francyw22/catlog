#!/usr/bin/env python3
"""Extract useful *source/reference* files from a nested Roblox Studio bundle.

This is an offline importer, not an emulator or module loader. It deliberately
never runs the imported source and does not extract executables or plugins.
"""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import shutil
import tempfile
import zipfile

PACKAGES = {
    'extracontent-scripts.zip': 'scripts',
    'extracontent-luapackages.zip': 'luapackages',
}
MAX_OUT = 128 * 1024 * 1024
MAX_ENTRY = 16 * 1024 * 1024


def safe_name(name: str) -> PurePosixPath:
    name = name.replace('\\', '/')
    path = PurePosixPath(name)
    if not name or name.startswith('/') or path.is_absolute() or '..' in path.parts or ':' in name or '\x00' in name:
        raise ValueError(f'unsafe ZIP path: {name!r}')
    return path


def manifest(data: bytes) -> dict[str, tuple[str, int]]:
    lines = data.decode('utf-8').splitlines()
    if not lines or lines[0] != 'v0' or (len(lines) - 1) % 4:
        raise ValueError('invalid Roblox package manifest')
    result = {}
    for i in range(1, len(lines), 4):
        name, md5, packed, _ = lines[i:i + 4]
        if name in result or safe_name(name).name != name:
            raise ValueError('invalid or duplicate manifest package name')
        result[name] = (md5.lower(), int(packed))
    return result


def extract(archive: Path, destination: Path) -> dict:
    destination = destination.resolve()
    if destination.exists() and any(destination.iterdir()):
        raise ValueError('destination must be empty')
    total = 0
    counts: dict[str, int] = {}
    hashes: dict[str, str] = {}
    with zipfile.ZipFile(archive) as outer:
        packages = manifest(outer.read('manifiestos/rbxPkgManifest.txt'))
        for package, subdir in PACKAGES.items():
            if package not in packages:
                raise ValueError(f'package missing from manifest: {package}')
            expected_md5, expected_size = packages[package]
            with tempfile.SpooledTemporaryFile(max_size=8 * 1024 * 1024) as temp:
                h = hashlib.md5()
                size = 0
                with outer.open('paquetes/' + package) as member:
                    while chunk := member.read(1024 * 1024):
                        size += len(chunk)
                        if size > expected_size:
                            raise ValueError(f'package too large: {package}')
                        h.update(chunk)
                        temp.write(chunk)
                if size != expected_size or h.hexdigest() != expected_md5:
                    raise ValueError(f'package integrity check failed: {package}')
                hashes[package] = h.hexdigest()
                temp.seek(0)
                with zipfile.ZipFile(temp) as inner:
                    count = 0
                    seen: set[str] = set()
                    for info in inner.infolist():
                        normalized = info.filename.replace('\\', '/')
                        if not normalized or normalized.endswith('/') or not normalized.lower().endswith(('.lua', '.luau')):
                            continue
                        rel = safe_name(normalized)
                        key = str(rel).casefold()
                        if key in seen:
                            raise ValueError(f'duplicate source path: {rel}')
                        seen.add(key)
                        if info.file_size > MAX_ENTRY or total + info.file_size > MAX_OUT:
                            raise ValueError('source extraction limit exceeded')
                        out = destination / subdir / Path(*rel.parts)
                        out.parent.mkdir(parents=True, exist_ok=True)
                        with inner.open(info) as src, out.open('xb') as dst:
                            shutil.copyfileobj(src, dst, 1024 * 1024)
                        count += 1
                        total += info.file_size
                    counts[subdir] = count
    report = {'packages_md5': hashes, 'source_files': counts,
              'uncompressed_bytes': total,
              'note': 'Reference source only; no automatic execution, integration or 1:1 compatibility.'}
    destination.mkdir(parents=True, exist_ok=True)
    (destination / 'import-report.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf8')
    return report


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('bundle', type=Path, help='ZIP containing paquetes/ and manifiestos/')
    parser.add_argument('output', type=Path, help='new or empty output directory')
    args = parser.parse_args()
    try:
        print(json.dumps(extract(args.bundle, args.output), indent=2))
    except (OSError, ValueError, KeyError, zipfile.BadZipFile) as exc:
        parser.exit(1, f'import failed: {exc}\n')


if __name__ == '__main__':
    main()
