"""Bounded Lua/Luau lexer for generic extraction; never evaluates source."""

from __future__ import annotations

from dataclasses import dataclass
import hashlib
import json
import re


class ProfileMismatch(ValueError):
    pass


@dataclass(frozen=True)
class Token:
    kind: str
    text: str
    start: int
    end: int
    value: bytes | None = None


_LONG = re.compile(r"\[(=*)\[")
_NUMBER = re.compile(
    r"(?:0[xX][0-9a-fA-F]+(?:\.[0-9a-fA-F]*)?(?:[pP][+-]?\d+)?|(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?)"
)
_NAME = re.compile(r"[A-Za-z_][A-Za-z_0-9]*")
_ESCAPES = {
    "a": 7,
    "b": 8,
    "f": 12,
    "n": 10,
    "r": 13,
    "t": 9,
    "v": 11,
    "\\": 92,
    '"': 34,
    "'": 39,
}


def _long(source: str, at: int):
    match = _LONG.match(source, at)
    if not match:
        return None
    close = "]" + match[1] + "]"
    end = source.find(close, match.end())
    if end < 0:
        raise ProfileMismatch("unterminated long string/comment")
    value = source[match.end() : end].replace("\r\n", "\n").replace("\r", "\n")
    if value.startswith("\n"):
        value = value[1:]
    return end + len(close), value.encode("utf-8")


def tokenize(source: str) -> list[Token]:
    if len(source.encode("utf-8")) > 4 * 1024 * 1024:
        raise ProfileMismatch("Static input exceeds 4 MiB")
    tokens = []
    i = 0
    while i < len(source):
        ch = source[i]
        if ch.isspace() or (i == 0 and ch == "\ufeff"):
            i += 1
            continue
        if source.startswith("--", i):
            block = _long(source, i + 2)
            if block:
                i = block[0]
            else:
                newline = source.find("\n", i + 2)
                i = len(source) if newline < 0 else newline + 1
            continue
        start = i
        if ch in ('"', "'"):
            quote = ch
            value = bytearray()
            i += 1
            while i < len(source) and source[i] != quote:
                ch = source[i]
                if ch in "\r\n":
                    raise ProfileMismatch("newline in quoted string")
                if ch != "\\":
                    value.extend(ch.encode("utf-8"))
                    i += 1
                    continue
                i += 1
                if i >= len(source):
                    raise ProfileMismatch("unterminated escape")
                ch = source[i]
                if ch in _ESCAPES:
                    value.append(_ESCAPES[ch])
                    i += 1
                elif ch.isascii() and ch.isdigit():
                    match = re.match(r"[0-9]{1,3}", source[i:])
                    number = int(match[0])
                    if number > 255:
                        raise ProfileMismatch("invalid byte escape")
                    value.append(number)
                    i += len(match[0])
                elif ch == "x":
                    digits = source[i + 1 : i + 3]
                    if not re.fullmatch(r"[a-fA-F0-9]{2}", digits):
                        raise ProfileMismatch("invalid hex escape")
                    value.append(int(digits, 16))
                    i += 3
                elif ch == "u":
                    match = re.match(r"u\{([0-9a-fA-F]{1,6})\}", source[i:])
                    if not match:
                        raise ProfileMismatch("invalid Unicode escape")
                    try:
                        value.extend(chr(int(match[1], 16)).encode("utf-8"))
                    except (ValueError, UnicodeError) as exc:
                        raise ProfileMismatch("invalid Unicode scalar") from exc
                    i += len(match[0])
                elif ch == "z":
                    i += 1
                    while i < len(source) and source[i].isspace():
                        i += 1
                elif ch in "\r\n":
                    if ch == "\r" and source[i : i + 2] == "\r\n":
                        i += 1
                    value.append(10)
                    i += 1
                else:
                    raise ProfileMismatch("unsupported escape")
            if i >= len(source):
                raise ProfileMismatch("unterminated quoted string")
            i += 1
            tokens.append(Token("string", source[start:i], start, i, bytes(value)))
        elif ch == "`":
            from catlog.redact import _interpolated_end
            i = _interpolated_end(source, i)
            tokens.append(Token("template", source[start:i], start, i))
        elif ch == "[" and (block := _long(source, i)):
            i, value = block
            tokens.append(Token("string", source[start:i], start, i, value))
        elif match := _NAME.match(source, i):
            i = match.end()
            tokens.append(Token("name", match[0], start, i))
        elif match := _NUMBER.match(source, i):
            i = match.end()
            tokens.append(Token("number", match[0], start, i))
        else:
            op = next(
                (
                    op
                    for op in (
                        "...",
                        "..=",
                        "//=",
                        "==",
                        "~=",
                        "<=",
                        ">=",
                        "::",
                        "->",
                        "+=",
                        "-=",
                        "*=",
                        "/=",
                        "%=",
                        "^=",
                        "..",
                        "//",
                    )
                    if source.startswith(op, i)
                ),
                ch,
            )
            i += len(op)
            tokens.append(Token("symbol", op, start, i))
        if len(tokens) > 500_000:
            raise ProfileMismatch("token limit exceeded")
    return tokens


def signature(tokens: list[Token]) -> str:
    shape = [
        (t.kind, "*" if t.kind == "string" else t.text) for t in tokens if t.text != ";"
    ]
    return hashlib.sha256(json.dumps(shape, separators=(",", ":")).encode()).hexdigest()
