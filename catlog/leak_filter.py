"""Best-effort output redaction, NOT a sandbox or a leak-prevention guarantee.

Only applies to data delivered by the Discord bots. It removes whole matching
lines, not just the keyword, so a value next to the keyword is not retained.
Binary/non-UTF-8 attachments are omitted instead of being passed through.
"""
from __future__ import annotations
import re

# Intentionally narrow: don't erase normal HttpGet loaders or Stellar links.
SENSITIVE = re.compile(
    r'discord[_-]?token|bot[_-]?token|(?<![\w])token(?![\w])|authorization|bearer\s+|'
    r'password|passwd|api[_-]?key|private[_-]?key|secret|cookie|'
    r'webhook|(?:^|[^\w])\.env(?:[^\w]|$)|'
    r'getenv|getgenv|readfile|writefile|listfiles|delfile', re.IGNORECASE)


def filter_output(data: bytes, *, secrets: tuple[str, ...] = ()) -> tuple[bytes | None, bool]:
    """Return (filtered bytes or None for binary, changed). UTF-8 only.

    A matching line is replaced by a blank line. This may make Lua invalid;
    callers must tell the user outside the file. Inputs are never blocked.
    The optional exact values are never printed or logged.
    """
    if b'\0' in data:
        return None, True
    try:
        text = data.decode('utf-8')
    except UnicodeDecodeError:
        return None, True
    exact = tuple(value for value in secrets if value and len(value) >= 8)
    out = []
    changed = False
    for line in text.splitlines(keepends=True):
        if SENSITIVE.search(line) or any(value in line for value in exact):
            changed = True
            ending = '\r\n' if line.endswith('\r\n') else '\n' if line.endswith('\n') else '\r' if line.endswith('\r') else ''
            out.append(ending)
        else:
            out.append(line)
    return ''.join(out).encode('utf-8'), changed
