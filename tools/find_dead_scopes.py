#!/usr/bin/env python3
"""Find `do` blocks that read a local declared inside a block that already closed.

Some deobfuscators (2hbj's, which produced the HoneyLUA file) emit blocks whose
closing `end` lands one block too early: the file is balanced and compiles, and
the names parse as globals, so the only symptom is a run-time
`attempt to call a nil value` on the first statement of a block whose locals
went out of scope. That symptom looks exactly like "the environment is missing
an API", and chasing it in the environment wastes a lot of time — hence a check
that answers it structurally.

    python3 tools/find_dead_scopes.py FILE

Exit 0 when no block reads an out-of-scope local, 1 when at least one does.
It only reports; it never edits the file.
"""
from __future__ import annotations

import re
import sys

LOCAL_DECL = re.compile(r'^\s*local\s+([A-Za-z_][\w]*(?:\s*,\s*[A-Za-z_]\w*)*)')
IDENT = re.compile(r'\b([A-Za-z_]\w*)\b')
KEYWORDS = {
    "and", "break", "do", "else", "elseif", "end", "false", "for", "function",
    "if", "in", "local", "nil", "not", "or", "repeat", "return", "then", "true",
    "until", "while", "continue",
}
OPEN_TAIL = re.compile("{b}(?:then|do){s}*$".format(b=chr(92)+"b", s=chr(92)+"s"))
OPEN_HEAD = re.compile("{b}function{s}*{lp}|^{s}*repeat{b}".format(b=chr(92)+"b", s=chr(92)+"s", lp=chr(92)+"("))


def indent(s: str) -> int:
    return len(s) - len(s.lstrip())


def code_of(line: str) -> str:
    return re.sub(r"--.*$", "", re.sub(r'"[^"]*"|\'[^\']*\'', '""', line))


def audit(path: str) -> int:
    with open(path, "r", encoding="utf-8", errors="surrogateescape") as f:
        lines = f.read().splitlines()

    stack: list[dict] = [{"line": 0, "locals": set()}]
    closed: dict[str, int] = {}       # local name -> line of the block that closed it
    problems: list[tuple[int, str, int]] = []

    for n, raw in enumerate(lines, 1):
        code = code_of(raw)
        stripped = code.strip()
        if not stripped:
            continue
        ind = indent(raw)
        # a block closes: pop every frame opened at this indent or deeper
        if stripped in ("end", "end)", "end;", "until") or stripped.startswith("until "):
            while len(stack) > 1 and stack[-1].get("ind", 1 << 30) >= ind:
                frame = stack.pop()
                for name in frame["locals"]:
                    closed[name] = frame["line"] or n
        # names used in this statement must be resolvable in an open frame
        declared_here = set()
        m = LOCAL_DECL.match(code)
        if m:
            declared_here = {x.strip() for x in m.group(1).split(",") if x.strip()}
        for ident in IDENT.finditer(code):
            name = ident.group(1)
            if name in KEYWORDS or name in declared_here:
                continue
            if any(name in f["locals"] for f in stack):
                continue
            if name in closed:
                problems.append((n, name, closed[name]))
                break
        if declared_here:
            stack[-1]["locals"] |= declared_here
        # a block opens; its header may bind names (parameters, loop counters)
        if OPEN_TAIL.search(stripped) or OPEN_HEAD.search(stripped):
            header = set()
            fm = re.search(r'function\s*\(([^)]*)\)', stripped)
            if fm:
                header = {x.strip() for x in fm.group(1).split(",")
                          if x.strip() and x.strip() not in ("...",)}
            for lm in re.finditer(r'\bfor\s+([\w, ]+?)\s+(?:=|in)\b', stripped):
                header |= {x.strip() for x in lm.group(1).split(",") if x.strip()}
            stack.append({"line": n, "locals": header, "ind": ind})

    for line, name, closed_at in problems:
        print("%s:%d: reads `%s`, a local of the block that closed at line %d"
              % (path, line, name, closed_at))
    if not problems:
        print("%s: no block reads an out-of-scope local" % path)
    return 1 if problems else 0


if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("usage: find_dead_scopes.py FILE")
        sys.exit(2)
    sys.exit(audit(sys.argv[1]))
