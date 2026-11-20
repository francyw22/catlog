#!/usr/bin/env python3
"""Rebuild the fallback width table from DejaVu Sans 2.37 with fontTools.

Usage: python generate_dejavu_metrics.py /path/to/DejaVuSans.ttf > dejavu_metrics.luau
The font used for the checked-in file has SHA-256
abdc775b21b1bc470d50c97e790d276f2054b7504e56e5bd3e64f48d68582322.
The generated metrics and the font are covered by DEJAVU-LICENSE.txt.
"""
import sys
from fontTools.ttLib import TTFont

font = TTFont(sys.argv[1])
units = font['head'].unitsPerEm
widths = font['hmtx'].metrics
cmap = font.getBestCmap()
missing = widths['.notdef'][0]
print('-- Advance widths extracted from DejaVu Sans 2.37; see DEJAVU-LICENSE.txt.')
print('return {unitsPerEm=%d, missing=%d, widths={' % (units, missing))
for i, (codepoint, glyph) in enumerate(sorted(cmap.items())):
    print('[%d]=%d,' % (codepoint, widths[glyph][0]), end='')
    if i % 12 == 11:
        print()
print('}}')
