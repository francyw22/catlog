#!/usr/bin/env python3
"""Generate Unicode grapheme-property tables from official UCD 15.1 files.

The inputs must be local copies. The resulting Luau table and its adjacent
Unicode license are required by the offline grapheme iterator.
"""
from pathlib import Path
import argparse
import re


def read_ranges(path, kind):
    out = []
    for line in path.read_text(encoding='utf8').splitlines():
        main = line.split('#', 1)[0].strip()
        if not main:
            continue
        fields = [x.strip() for x in main.split(';')]
        if kind == 'grapheme':
            if len(fields) != 2:
                continue
            prop = fields[1]
        elif kind == 'emoji':
            if len(fields) != 2 or fields[1] != 'Extended_Pictographic':
                continue
            prop = 'Extended_Pictographic'
        else:
            if len(fields) != 3 or fields[1] != 'InCB':
                continue
            prop = fields[2]
        m = re.fullmatch(r'([0-9A-F]+)(?:\.\.([0-9A-F]+))?', fields[0])
        if not m:
            raise ValueError(f'bad range {fields[0]!r}')
        lo, hi = int(m[1], 16), int(m[2] or m[1], 16)
        out.append((lo, hi, prop))
    out.sort()
    merged = []
    for lo, hi, prop in out:
        if merged and lo <= merged[-1][1]:
            raise ValueError(f'overlapping range {kind}: {lo:04X}')
        if merged and lo == merged[-1][1] + 1 and prop == merged[-1][2]:
            merged[-1] = (merged[-1][0], hi, prop)
        else:
            merged.append((lo, hi, prop))
    return merged


def render(directory: Path) -> str:
    tables = [('grapheme', 'GraphemeBreakProperty.txt'), ('emoji', 'emoji-data.txt'),
              ('incb', 'DerivedCoreProperties.txt')]
    out = ['-- Generated from Unicode 15.1 UCD; see UNICODE-LICENSE.txt.', 'return {']
    for name, filename in tables:
        out.append(f'    {name} = {{')
        for lo, hi, prop in read_ranges(directory / filename, name):
            out.append(f'        {{0x{lo:X}, 0x{hi:X}, "{prop}"}},')
        out.append('    },')
    return '\n'.join(out + ['}', ''])


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('ucd_dir', type=Path)
    p.add_argument('output', type=Path)
    args = p.parse_args()
    args.output.write_text(render(args.ucd_dir), encoding='utf8')


if __name__ == '__main__':
    main()
