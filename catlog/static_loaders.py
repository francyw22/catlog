"""Bounded DATA extraction from whole-chunk loaders; no eval, VM or HTTP.

Library names can be shadowed. Extracting their literal arguments is NOT proof
that the actual program calls the stock library, nor wrapper equivalence.
"""
from __future__ import annotations

MAX_BYTES = 2 * 1024 * 1024
MAX_NODES = 8192
MAX_DEPTH = 24
MAX_ITEMS = 4096


class NoMatch(ValueError):
    pass


class Reader:
    def __init__(self, tokens):
        self.ts = tokens
        self.p = 0
        self.nodes = 0

    def peek(self):
        return self.ts[self.p].text if self.p < len(self.ts) else ''

    def take(self, text):
        if self.peek() != text:
            raise NoMatch()
        self.p += 1

    def integer(self):
        if self.p >= len(self.ts) or self.ts[self.p].kind != 'number':
            raise NoMatch()
        text = self.ts[self.p].text
        if len(text) > 12:
            raise NoMatch()
        try:
            value = int(text, 16 if text.lower().startswith('0x') else 10)
        except ValueError:
            raise NoMatch() from None
        self.p += 1
        return value

    @staticmethod
    def bounded(value):
        if len(value) > MAX_BYTES:
            raise NoMatch()
        return value

    def expression(self, depth=0):
        if depth > MAX_DEPTH:
            raise NoMatch()
        parts = [self.atom(depth)]
        size = len(parts[0])
        while self.peek() == '..':
            self.take('..')
            value = self.atom(depth)
            size += len(value)
            if size > MAX_BYTES:
                raise NoMatch()
            parts.append(value)
        return b''.join(parts)

    def atom(self, depth):
        self.nodes += 1
        if self.nodes > MAX_NODES or depth > MAX_DEPTH or self.p >= len(self.ts):
            raise NoMatch()
        token = self.ts[self.p]
        if token.kind == 'string':
            self.p += 1
            return self.bounded(token.value)
        if self.peek() == '(':
            self.take('(')
            value = self.expression(depth + 1)
            self.take(')')
            return value
        library = self.peek()
        if library not in ('string', 'table'):
            raise NoMatch()
        self.take(library)
        self.take('.')
        method = self.peek()
        self.take(method)
        self.take('(')
        if library == 'string' and method == 'char':
            values = []
            if self.peek() != ')':
                while True:
                    value = self.integer()
                    if not 0 <= value <= 255 or len(values) >= MAX_ITEMS:
                        raise NoMatch()
                    values.append(value)
                    if self.peek() != ',':
                        break
                    self.take(',')
            result = bytes(values)
        elif library == 'string' and method in ('reverse', 'rep'):
            value = self.expression(depth + 1)
            if method == 'reverse':
                result = value[::-1]
            else:
                self.take(',')
                count = self.integer()
                if not 0 <= count <= MAX_ITEMS or len(value) * count > MAX_BYTES:
                    raise NoMatch()
                result = value * count
        elif library == 'table' and method == 'concat':
            self.take('{')
            values = []
            size = 0
            while self.peek() != '}':
                if len(values) >= MAX_ITEMS:
                    raise NoMatch()
                value = self.expression(depth + 1)
                size += len(value)
                if size > MAX_BYTES:
                    raise NoMatch()
                values.append(value)
                if self.peek() not in (',', ';'):
                    break
                self.p += 1
            self.take('}')
            separator = b''
            if self.peek() == ',':
                self.take(',')
                separator = self.expression(depth + 1)
            if size + len(separator) * max(0, len(values) - 1) > MAX_BYTES:
                raise NoMatch()
            result = separator.join(values)
        else:
            raise NoMatch()
        self.take(')')
        return self.bounded(result)


def _reader(tokens):
    reader = Reader(tokens)
    if reader.peek() == 'return':
        reader.take('return')
    return reader


def _end(reader):
    reader.take('(')
    if reader.peek() == '...':
        reader.take('...')
    reader.take(')')
    while reader.peek() == ';':
        reader.take(';')
    if reader.p != len(reader.ts):
        raise NoMatch()


def literal_loader(tokens):
    try:
        reader = _reader(tokens)
        asserted = reader.peek() == 'assert'
        if asserted:
            reader.take('assert')
            reader.take('(')
        compiler = reader.peek()
        if compiler not in ('loadstring', 'load'):
            return None
        reader.take(compiler)
        if reader.peek() == '(':
            reader.take('(')
            value = reader.expression()
            reader.take(')')
        else:
            value = reader.atom(0)
        if asserted:
            reader.take(')')
        _end(reader)
        return value
    except (NoMatch, RecursionError):
        return None


def http_loader(tokens):
    """Only a whole loadstring(game:HttpGet(LITERAL_DATA))() chunk."""
    try:
        reader = _reader(tokens)
        compiler = reader.peek()
        if compiler not in ('loadstring', 'load'):
            return None
        reader.take(compiler)
        reader.take('(')
        reader.take('game')
        style = reader.peek()
        if style not in (':', '.'):
            return None
        reader.take(style)
        method = reader.peek()
        if method not in ('HttpGet', 'HttpGetAsync'):
            return None
        reader.take(method)
        reader.take('(')
        if style == '.':
            reader.take('game')
            reader.take(',')
        value = reader.expression()
        if not 0 < len(value) <= 4096:
            return None
        reader.take(')')
        reader.take(')')
        _end(reader)
        return value.decode('ascii')
    except (NoMatch, UnicodeError, RecursionError):
        return None
