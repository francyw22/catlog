#!/usr/bin/env python3
"""Generate Zstandard test vectors for the pure-Luau decoder in core/io/zstd.

Usage: python3 tests/zstd_vectors.py <out_dir> [--small]

Writes <out_dir>/<name>.zst (frame) and <out_dir>/<name>.bin (exact decoded
bytes) plus <out_dir>/manifest.json ([{name, size_known}, ...]). The vectors
cover every block type (raw / RLE / compressed), literal encodings, sequence
table modes, header variants, checksums, skippable and concatenated frames.
--small keeps the set to a few hundred KiB (what tests/data/zstd holds);
the full set adds multi-megabyte frames with treeless literals and repeated
frequency tables. Requires the python-zstandard package.
"""
import json
import random
import shutil
import sys
from pathlib import Path

import zstandard as z

SMALL = "--small" in sys.argv[2:]
OUT = Path(sys.argv[1]).resolve()
ROOT = Path(__file__).resolve().parent.parent

readme = (ROOT / "README.md").read_text("utf-8", "replace")
runner = (ROOT / "bot" / "runner.py").read_text("utf-8", "replace")
rng = random.Random(20261129)
WORDS = ("local", "function", "return", "end", "game", "workspace", "print",
         "coroutine", "loadstring", "getgenv", "task.wait", "Instance.new")


def rand_text(n):
    out, size = [], 0
    while size < n:
        w = rng.choice(WORDS)
        out.append(w)
        size += len(w) + 1
    return " ".join(out)[:n].encode()


def rand_bytes(n):
    return bytes(rng.getrandbits(8) for _ in range(n))


def frame(data, level=3, **kw):
    return z.ZstdCompressor(level=level, **kw).compress(data)


def nosize(data, level=3):
    return z.ZstdCompressor(level=level, write_content_size=False).compress(data)


vectors = []


def add(name, plain, compressed, size_known=True):
    vectors.append((name, plain, compressed, size_known))


small = b"print('hello world')\n"
text32k = rand_text(32 * 1024)
pattern = b"abcdefgh" * 8000  # 64 KiB, matches at offset 8
rle_small = b"a" * 40000 + b"b" * 40000 + b"c" * 40000 + rand_text(5000)

add("empty", b"", frame(b"", 3))
add("one-byte", b"a", frame(b"a", 3))
for lvl in (1, 3, 9, 19):
    add(f"small-l{lvl}", small, frame(small, lvl))
for lvl in ((1, 3, 19) if SMALL else (1, 3, 6, 12, 19)):
    add(f"readme-l{lvl}", readme.encode(), frame(readme.encode(), lvl))
add("runner-l3", runner.encode(), frame(runner.encode(), 3))
add("runner-sha", runner.encode(),
    z.ZstdCompressor(level=3, write_checksum=True).compress(runner.encode()))
rb = rand_bytes(32 * 1024)
add("random-32k", rb, frame(rb, 3))
add("pattern-64k", pattern, frame(pattern, 3))
add("nosize-small", readme.encode(), nosize(readme.encode()), size_known=False)
add("nosize-32k", text32k, nosize(text32k), size_known=False)
add("concat-2", readme.encode() + small, frame(readme.encode(), 3) + frame(small, 5))
skip = (0x184D2A50).to_bytes(4, "little") + (16).to_bytes(4, "little") + bytes(range(16))
add("skippable", readme.encode(), skip + frame(readme.encode(), 3))
for n in (255, 256, 257, 65791, 65792, 65793):
    if SMALL and n > 65791:
        break
    d = rand_text(n)
    add(f"boundary-{n}", d, frame(d, 3))
add("rle-small", rle_small, frame(rle_small, 2))

if not SMALL:
    text1m = rand_text(1024 * 1024)
    rb100 = rand_bytes(100 * 1024)
    add("random-100k", rb100, frame(rb100, 3))
    zeros = b"\0" * (1024 * 1024)
    add("zeros-1m", zeros, frame(zeros, 1))
    pat240 = b"abcdefgh" * 30000
    add("pattern-240k", pat240, frame(pat240, 3))
    add("text-1m-l1", text1m, frame(text1m, 1))
    add("text-1m-l19", text1m, frame(text1m, 19))
    mixed = ((readme * 40 + rand_text(200 * 1024).decode()).encode()
             + rand_bytes(64 * 1024))
    add("mixed-l9", mixed, frame(mixed, 9))
    add("mixed-sha", mixed,
        z.ZstdCompressor(level=9, write_checksum=True).compress(mixed))
    # long distance matches: the second half repeats the first
    add("longmatch-2m", text1m + text1m, frame(text1m + text1m, 7))
    add("nosize-1m", text1m, nosize(text1m), size_known=False)
    # streaming compression (many blocks, repeated frequency tables)
    cobj = z.ZstdCompressor(level=5).compressobj()
    chunks = []
    for i in range(0, len(text1m), 4096):
        data = cobj.compress(text1m[i:i + 4096])
        if data:
            chunks.append(data)
    chunks.append(cobj.flush())
    add("streamed-1m", text1m, b"".join(chunks))
    rle_big = (b"a" * 70000 + b"b" * 70000 + b"c" * 70000 + rand_text(5000)) * 3
    add("rle-blocks", rle_big, frame(rle_big, 2))

if OUT.exists():
    shutil.rmtree(OUT)
OUT.mkdir(parents=True)
manifest = []
for name, plain, compressed, size_known in vectors:
    (OUT / f"{name}.zst").write_bytes(compressed)
    (OUT / f"{name}.bin").write_bytes(plain)
    manifest.append({"name": name, "size_known": size_known})
(OUT / "manifest.json").write_text(json.dumps(manifest, indent=1) + "\n")
total = sum(p.stat().st_size for p in OUT.iterdir())
print(f"{len(vectors)} vectors, {total} bytes -> {OUT}")
