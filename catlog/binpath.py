"""Locate the Luau CLI tools (luau, luau-ast).

The binaries are deliberately not committed. They are looked up in this order:

1. ``deobf/bin/`` (the historical location, what ``build_luau.py`` produces)
2. ``$LUAU_BIN``
3. ``$PATH``

Everything in the engine should ask this module instead of joining paths by
hand, so a missing binary fails with one clear message instead of a
FileNotFoundError from deep inside subprocess.
"""
from __future__ import annotations

import os
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
BIN = os.path.join(HERE, "bin")


def tool(name: str) -> str:
    """Absolute path to a Luau CLI tool, or a path that will fail loudly."""
    exe = name + (".exe" if os.name == "nt" else "")
    for candidate in (os.path.join(BIN, exe),
                      os.path.join(os.environ.get("LUAU_BIN", ""), exe)):
        if os.path.isfile(candidate):
            return candidate
    on_path = shutil.which(exe.rsplit(".exe", 1)[0]) or shutil.which(exe)
    if on_path:
        return on_path
    return os.path.join(BIN, exe)


def missing(name: str) -> None:
    exe = name + (".exe" if os.name == "nt" else "")
    sys.exit(f"{exe} not found. Build it with `python deobf/build_luau.py`, put it in "
             f"{BIN}, or point LUAU_BIN at a directory holding it.")
