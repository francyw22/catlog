"""Code pasted straight into a message: ```fenced``` blocks and `inline` code.

A prefix command arrives as one message, so the script has to be taken out of
the text without eating the command itself, the prose around it, or the
backticks that delimit it.

Order of preference when a message has both: fenced block, then inline code.
An unclosed fence (someone hit send too early, or Discord swallowed the closing
one) takes the rest of the message rather than nothing.

There is no size limit here beyond Discord's own: a message is at most 4000
characters, so a pasted script is small by construction. Anything bigger belongs
in an attachment, and that route is unchanged.
"""
from __future__ import annotations

import re

# Find fenced blocks with or without a language tag or a final newline.
FENCE = re.compile(r"```(.*?)(?:```|\Z)", re.S)
INLINE = re.compile(r"`([^`\n]+)`")
LANGUAGES = {"lua", "luau", "lua5.1", "lua51"}


def _fenced_body(raw: str) -> str:
    raw = raw.replace("\r\n", "\n")
    first, newline, rest = raw.partition("\n")
    if newline and first.strip().lower() in LANGUAGES | {""}:
        return rest.strip("\n")
    # A language tag can also be followed by code on the same line.
    match = re.match(r"^[ \t]*(lua|luau|lua5\.1|lua51)[ \t]+", raw, re.I)
    return (raw[match.end():] if match else raw).strip("\n")


MIN_CODE = 3            # fewer characters than this is not a script


def _looks_like_lua(text: str) -> bool:
    return bool(re.search(r"\b(local|function|return|print|game|task|while|for|if)\b", text))


def plain_code(content: str, prefix: str = ".") -> str:
    """Keep bare Lua command bodies intact, including key setup before a URL.

    This recognizes source syntax only; it never evaluates the text. A raw URL,
    Markdown link, or ordinary prose remains on the existing URL/input path.
    """
    text = (content or "").strip()
    if prefix and text.startswith(prefix):
        parts = text.split(None, 1)
        text = parts[1] if len(parts) > 1 else ""
    if re.match(r"^(?:local\s|return\b|(?:getgenv|getrenv|getfenv)\s*\(|"
                r"(?:_G|shared)\s*[.\[]|game\s*[:.]|"
                r"(?:loadstring|load|print|warn|pcall|xpcall)\s*[(\"']|"
                r"[A-Za-z_]\w*(?:\.\w+)+\s*=)", text):
        return text
    return ""


def extract_code(content: str, prefix: str = ".") -> str:
    """The script inside ``content``, or '' when there is none.

    The command word (``.l``) is always stripped first, so `.l ```lua print(1)``` `
    yields `print(1)` and never `.l print(1)`.
    """
    if not content:
        return ""
    text = content
    stripped = text.strip()
    if stripped.startswith(prefix):
        # drop only the command word: ".l", ".get", ".detect"
        parts = stripped.split(None, 1)
        text = parts[1] if len(parts) > 1 else ""
    if not text.strip():
        return ""

    blocks = [_fenced_body(raw) for raw in FENCE.findall(text)]
    blocks = [b for b in blocks if b.strip()]

    # a fenced block that was opened but never closed is caught by FENCE's \Z
    if blocks:
        # the biggest block is the script; a tiny one is usually an example in prose
        blocks.sort(key=len, reverse=True)
        return blocks[0] if len(blocks[0]) >= MIN_CODE else ""

    bare = plain_code(text, "")
    if bare:
        return bare

    inline = [m.strip() for m in INLINE.findall(text) if m.strip()]
    if inline:
        inline.sort(key=len, reverse=True)
        best = inline[0]
        if len(best) >= MIN_CODE and _looks_like_lua(best):
            return best
        return ""
    return ""


def has_code(content: str, prefix: str = ".") -> bool:
    return bool(extract_code(content, prefix))


def name_for(code: str) -> str:
    """A harmless filename for a pasted script."""
    return "pasted.lua" if code else ""
