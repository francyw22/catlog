"""catmio .obf: a layered Lua obfuscator, plus its exact static reverser.

Techniques combined (one per reference obfuscator the design borrows from):

* constant array / encrypted strings with a per-build key and per-string
  offset (Prometheus EncryptStrings + ConstantArray, MoonSec, AZT)
* control-flow flattening: the loader logic becomes a state machine behind
  a binary-search dispatcher with junk states and opaque predicates
  (IronBrew CFRewriter, Clyde, Lua-Polymorph)
* number obfuscation: every literal becomes an arithmetic tree
  (IronBrew BinaryTreeGenerator, Clyde obfuscateNum)
* proxy resolution: no standard global name appears in the payload path,
  every builtin is fetched through registers at runtime (Prometheus
  ProxifyLocals)
* payload container with magic, version, length and FNV-1a checksum
  (Clyde checksum, LuaProtect integrity checks); a tampered payload
  makes the loader return silently instead of executing
* multi-stage nesting: each layer's payload is the next layer's loader,
  so a dumped stage is still an obfuscated loader (MoonSec layers,
  hercules, Eatfuscator)
* register-file execution with shuffled confusable identifiers
  (ironbrew-2, AzureVM, ironveil)

The output is honest about what it is: a fixed marker comment lets
``.detect`` name it and ``.l`` reverse it byte-exactly with ``unpack()``
below. No user code is ever evaluated by this module: generation is pure
byte and string handling, and ``unpack`` only evaluates the arithmetic
expressions it emitted itself (validated charset, no names).
"""
from __future__ import annotations

import random
import re

MAGIC = b"CM1OBFX1"          # layer container magic
VERSION = 1                  # container version byte
FLAG_REVERSED = 0x01         # payload stored byte-reversed
MARKER = b"catmio-obf-v1"    # public banner identity

LEVELS = {
    "light": {"layers": 1, "junk": 4, "depth": 1, "reverse": False, "chunk": (90, 150)},
    "normal": {"layers": 2, "junk": 8, "depth": 2, "reverse": False, "chunk": (80, 140)},
    "max": {"layers": 3, "junk": 14, "depth": 2, "reverse": True, "chunk": (60, 120)},
}
DEFAULT_LEVEL = "normal"
MAX_INPUT = 2 * 1024 * 1024
DEFAULT_MAX_OUTPUT = 4 * 1024 * 1024


# ---------------------------------------------------------------------------
# small primitives
# ---------------------------------------------------------------------------


def fnv1a32(data: bytes, h: int = 0x811C9DC5) -> int:
    """FNV-1a 32-bit, used only for the fixed public marker."""
    for b in data:
        h = ((h ^ b) * 0x01000193) & 0xFFFFFFFF
    return h


def hash32(data: bytes, h: int = 5381) -> int:
    """djb2-style rolling hash used as the container checksum.

    Chosen for double precision: every intermediate value stays below 2^38,
    so Lua 5.1 doubles (executors, Lune) compute the exact same result as
    Python integers. FNV-1a's 2^56 products lose low bits in doubles.
    """
    for b in data:
        h = (h * 33 + b) & 0xFFFFFFFF
    return h


MARKER_HEX = format(fnv1a32(MARKER), "016x")
MARKER_LINE = ("-- " + MARKER_HEX).encode("ascii")

_B64_SRC = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

_ARITH_CHARS = re.compile(r"^[()0-9a-fA-FxX+\-* ]+$")


def eval_arith(expr: str) -> int:
    """Evaluate one arithmetic tree emitted by this module.

    The charset is validated first: digits, hex letters, parentheses and
    + - * only. With no letters that can form identifiers and no underscores,
    Python integer arithmetic on the expression equals the Lua arithmetic the
    generator produced.
    """
    if not expr or not _ARITH_CHARS.match(expr):
        raise ValueError("not an arithmetic expression")
    return int(eval(expr, {"__builtins__": {}}, {}))  # noqa: S307


class _Names:
    """Shuffled confusable identifiers, unique per build."""

    def __init__(self, rng: random.Random) -> None:
        pool: list[str] = []
        stems = ["l", "I", "O", "o", "_", "Z", "z", "L", "i"]
        reserved = {"end", "local", "if", "then", "else", "nil", "for", "while",
                    "do", "return", "function", "and", "or", "not", "in", "repeat",
                    "until", "break", "true", "false"}
        for a in stems:
            for b in stems + ["0", "1", "2"]:
                for c in stems + ["0", "1", "3"]:
                    name = a + b + c
                    if name not in reserved:
                        pool.append(name)
        rng.shuffle(pool)
        self._pool = pool

    def take(self) -> str:
        while self._pool:
            name = self._pool.pop()
            if name and not name[0].isdigit():
                return name
        raise RuntimeError("name pool exhausted")


def obf_num(n: int, depth: int, rng: random.Random) -> str:
    """One arithmetic tree that evaluates to n. Only ints, + - * and parens."""
    n = int(n)
    if depth <= 0 or n == 0:
        return hex(n)
    style = rng.randrange(5)
    if style == 0:
        if n < (1 << 24):
            a = rng.randrange(n + 1)
        else:
            a = rng.randrange(1 << 24)
        return "((%s)+(%s))" % (obf_num(a, depth - 1, rng),
                                obf_num(n - a, depth - 1, rng))
    if style == 1:
        b = rng.randrange(1, 4096) if n < (1 << 24) else (1 << 20)
        return "((%s)-(%s))" % (obf_num(n + b, depth - 1, rng),
                                obf_num(b, depth - 1, rng))
    if style == 2 and n >= 2:
        a = rng.randrange(2, 13)
        c = n % a
        return "((%s)*(%s)+(%s))" % (hex(a), obf_num(n // a, depth - 1, rng),
                                     obf_num(c, depth - 1, rng))
    if style == 3 and n >= 3:
        a = rng.randrange(2, 11)
        pad = rng.randrange(1, 64)
        total = n + pad
        b = total // a
        c = total - a * b
        return "(((%s)*(%s)+(%s))-(%s))" % (hex(a), obf_num(b, depth - 1, rng),
                                            obf_num(c, depth - 1, rng),
                                            obf_num(pad, depth - 1, rng))
    b = rng.randrange(1, 1 << 12)
    return "((%s)+(%s)-(%s))" % (obf_num(n // 2, depth - 1, rng),
                                 obf_num(n - n // 2, depth - 1, rng),
                                 obf_num(0, 0, rng))


# ---------------------------------------------------------------------------
# layer codec (the Python side of what the Lua loader does)
# ---------------------------------------------------------------------------


def _xor_bytes(data: bytes, key: bytes) -> bytes:
    if not key:
        return data
    return bytes(b ^ key[i % len(key)] for i, b in enumerate(data))


def _b64_encode(data: bytes, alphabet: str) -> str:
    out = []
    for i in range(0, len(data), 3):
        chunk = data[i:i + 3]
        word = chunk[0] << 16
        if len(chunk) > 1:
            word |= chunk[1] << 8
        if len(chunk) > 2:
            word |= chunk[2]
        out.append(alphabet[(word >> 18) & 63])
        out.append(alphabet[(word >> 12) & 63])
        out.append(alphabet[(word >> 6) & 63] if len(chunk) > 1 else "=")
        out.append(alphabet[word & 63] if len(chunk) > 2 else "=")
    return "".join(out)


def _b64_decode(text: str, alphabet: str) -> bytes:
    lookup = {ch: i for i, ch in enumerate(alphabet)}
    out = bytearray()
    word = 0
    count = 0
    for ch in text:
        v = lookup.get(ch, 0)
        word = (word * 64 + v) & 0xFFFFFF
        count += 1
        if count == 4:
            out.append((word >> 16) & 0xFF)
            out.append((word >> 8) & 0xFF)
            out.append(word & 0xFF)
            word = 0
            count = 0
    return bytes(out)


def _encrypt_strings(strings: list[bytes], key: int) -> list[bytes]:
    """XOR each string with a stream keyed by (key, index, position)."""
    return [bytes(b ^ ((key + i + j + 1) & 0xFF) for j, b in enumerate(s))
            for i, s in enumerate(strings)]


def _build_container(payload: bytes, *, reversed_payload: bool) -> bytes:
    body = payload[::-1] if reversed_payload else payload
    header = (MAGIC + bytes([VERSION, FLAG_REVERSED if reversed_payload else 0])
              + len(body).to_bytes(4, "little") + hash32(body).to_bytes(4, "little"))
    return header + body


def _parse_container(blob: bytes) -> bytes | None:
    if len(blob) < 18 or blob[:8] != MAGIC or blob[8] != VERSION:
        return None
    flags = blob[9]
    length = int.from_bytes(blob[10:14], "little")
    crc = int.from_bytes(blob[14:18], "little")
    if len(blob) < 18 + length:
        return None
    body = blob[18:18 + length]
    if hash32(body) != crc:
        return None
    return body[::-1] if flags & FLAG_REVERSED else body


# ---------------------------------------------------------------------------
# loader generation
# ---------------------------------------------------------------------------


def _make_alphabet(rng: random.Random) -> str:
    chars = list(_B64_SRC)
    rng.shuffle(chars)
    return "".join(chars)


def _escape_lua(byte_string: bytes) -> str:
    return '"' + "".join("\\%03d" % b for b in byte_string) + '"'


def _generate_loader(container: bytes, level: dict, rng: random.Random) -> str:
    """One obfuscated layer that decodes `container` and runs its payload."""
    names = _Names(rng)
    n_s, n_k = names.take(), names.take()
    n_p, n_q = names.take(), names.take()
    n_dx, n_hv = names.take(), names.take()
    n_r, n_j = names.take(), names.take()

    alphabet = _make_alphabet(rng)
    key = rng.randrange(1 << 30, 1 << 31)
    qkey = bytes(rng.randrange(256) for _ in range(16))

    b64 = _b64_encode(_xor_bytes(container, qkey), alphabet)
    lo, hi = level["chunk"]
    chunks = []
    i = 0
    while i < len(b64):
        size = rng.randrange(lo, hi)
        chunks.append(b64[i:i + size])
        i += size

    strings = [alphabet.encode("ascii"), b"string", b"table", b"bit32", b"pcall",
               b"loadstring", b"concat", b"sub", b"byte", b"char", b"bxor",
               b"reverse", MAGIC, b"_G"]
    enc = _encrypt_strings(strings, key)
    depth = level["depth"]

    s_line = "local %s={%s}" % (n_s, ",".join(_escape_lua(s) for s in enc))
    k_line = "local %s=%s" % (n_k, obf_num(key, depth, rng))
    p_line = "local %s={%s}" % (n_p, ",".join('"%s"' % c for c in chunks))
    q_line = "local %s={%s}" % (n_q, ",".join(obf_num(b, depth, rng) for b in qkey))

    stub = (
        "local function {dx}(s,k,o)local r={{}}for i=1,#s do "
        "r[i]=string.char(bit32.band(bit32.bxor(string.byte(s,i),k+o+i),{m})) end "
        "return table.concat(r) end;"
        "local function {hv}(s)local h={f1}for i=1,#s do "
        "h=(h*33+string.byte(s,i))%{w} end return h end;"
    ).format(dx=n_dx, hv=n_hv, f1=obf_num(5381, depth, rng),
             m=obf_num(255, 1, rng),
             w=obf_num(0x100000000, 1, rng))

    def reg(idx: int) -> str:
        num = obf_num(idx, depth, rng) if rng.random() < 0.45 else str(idx)
        return "%s[%s]" % (n_r, num)

    r1, r2, r3, r4, r5, r6 = reg(1), reg(2), reg(3), reg(4), reg(5), reg(6)
    r7, r8, r9, r10, r11, r12 = reg(7), reg(8), reg(9), reg(10), reg(11), reg(12)
    r20, r21, r22, r23, r24 = reg(20), reg(21), reg(22), reg(23), reg(24)
    r25, r26, r27, r28, r29 = reg(25), reg(26), reg(27), reg(28), reg(29)
    r30, r31, r32 = reg(30), reg(31), reg(32)

    steps = [
        "for i=1,#{s} do {s}[i]={dx}({s}[i],{k},i-1) end".format(s=n_s, dx=n_dx, k=n_k),
        "{r1}=(getfenv and getfenv(0)) or _ENV or _G".format(r1=r1),
        "{r2}={r1}[{s}[2]]".format(r2=r2, r1=r1, s=n_s),
        "{r3}={r1}[{s}[3]]".format(r3=r3, r1=r1, s=n_s),
        "{r4}={r1}[{s}[4]]".format(r4=r4, r1=r1, s=n_s),
        "{r5}={r1}[{s}[5]]".format(r5=r5, r1=r1, s=n_s),
        "{r6}={r1}[{s}[6]]".format(r6=r6, r1=r1, s=n_s),
        "{r7}={r3}[{s}[7]]".format(r7=r7, r3=r3, s=n_s),
        "{r8}={r2}[{s}[8]]".format(r8=r8, r2=r2, s=n_s),
        "{r9}={r2}[{s}[9]]".format(r9=r9, r2=r2, s=n_s),
        "{r10}={r2}[{s}[10]]".format(r10=r10, r2=r2, s=n_s),
        "{r11}={r4}[{s}[11]]".format(r11=r11, r4=r4, s=n_s),
        "{r12}={r2}[{s}[12]]".format(r12=r12, r2=r2, s=n_s),
        "{r20}={r7}({p})".format(r20=r20, r7=r7, p=n_p),
        "{r21}={{}}for i=1,#{s}[1] do {r21}[{r8}({s}[1],i,i)]=i-1 end".format(
            r21=r21, s=n_s, r8=r8),
        ("{r22}={{}}{r23}=0 for i=1,#{r20} do {r24}={r21}[{r8}({r20},i,i)] "
         "if {r24}==nil then {r24}=0 end {r23}={r23}*64+{r24} "
         "if i%4==0 then {r22}[#{r22}+1]={r10}({r23}//65536%256,{r23}//256%256,"
         "{r23}%256) {r23}=0 end end {r25}={r7}({r22})").format(
            r22=r22, r23=r23, r24=r24, r21=r21, r8=r8, r20=r20, r10=r10,
            r25=r25, r7=r7),
        ("{r26}={{}}for i=1,#{r25} do "
         "{r26}[i]={r10}({r11}({r9}({r25},i),{q}[(i-1)%#{q}+1])) end "
         "{r27}={r7}({r26})").format(r26=r26, r25=r25, r10=r10, r11=r11,
                                     r9=r9, q=n_q, r7=r7, r27=r27),
        "if {r8}({r27},1,8)~={s}[13] then return end".format(r8=r8, r27=r27, s=n_s),
        "{r28}={r9}({r27},10,10)".format(r28=r28, r9=r9, r27=r27),
        ("{r29}={r9}({r27},11,11)+{r9}({r27},12,12)*256+"
         "{r9}({r27},13,13)*65536+{r9}({r27},14,14)*16777216").format(
            r29=r29, r9=r9, r27=r27),
        ("{r30}={r9}({r27},15,15)+{r9}({r27},16,16)*256+"
         "{r9}({r27},17,17)*65536+{r9}({r27},18,18)*16777216").format(
            r30=r30, r9=r9, r27=r27),
        "{r31}={r8}({r27},19,{r29}+18)".format(r31=r31, r8=r8, r27=r27, r29=r29),
        "if #{r31}~={r29} then return end".format(r31=r31, r29=r29),
        "if {hv}({r31})~={r30} then return end".format(
            hv=n_hv, r31=r31, r30=r30),
        "if {r28}==1 then {r31}={r12}({r31}) end".format(
            r28=r28, r31=r31, r12=r12),
        "{r32}={r6}({r31}) if {r32} then {r5}({r32}) end return".format(
            r32=r32, r6=r6, r31=r31, r5=r5),
    ]

    return _flatten(steps, level["junk"], rng, depth,
                    [s_line, k_line, p_line, q_line, stub], n_j, n_r)


def _flatten(states: list[str], junk: int, rng: random.Random, depth: int,
             header: list[str], n_j: str, n_r: str) -> str:
    """Turn the ordered steps into a dispatcher state machine with junk."""
    count = len(states)
    total = count + junk
    ids = sorted(rng.sample(range(16, 16 + 4 * total + 2, 2), total))
    state_ids, junk_ids = ids[:count], ids[count:]

    lines = list(header)
    lines.append("local %s={}" % n_r)

    def body_next(index: int) -> str:
        if index + 1 < len(state_ids):
            return "%s %s=%s" % (states[index], n_j,
                                 obf_num(state_ids[index + 1], depth, rng))
        return states[index]

    leaves = [(sid, body_next(i)) for i, sid in enumerate(state_ids)]
    for jid in junk_ids:
        target = state_ids[rng.randrange(count)]
        a = rng.randrange(1, 1 << 20)
        b = a + rng.randrange(1, 1 << 12)
        opaque = "if %s==%s then %s[%s]=nil end" % (
            obf_num(a, 1, rng), obf_num(b, 1, rng), n_r,
            obf_num(rng.randrange(1, 40), 1, rng))
        leaves.append((jid, "%s %s=%s" % (opaque, n_j,
                                          obf_num(target, depth, rng))))

    lines.append("local %s=%s" % (n_j, obf_num(state_ids[0], depth, rng)))

    def tree(items: list[tuple[int, str]]) -> list[str]:
        if len(items) == 1:
            sid, body = items[0]
            return ["if %s==%s then %s end" % (n_j, obf_num(sid, depth, rng), body)]
        mid = len(items) // 2
        pivot = items[mid][0]
        left = [" " + l for l in tree(items[:mid])]
        right = [" " + l for l in tree(items[mid:])]
        # strict '<': the pivot leaf itself lives in the right branch, so an
        # equal j must take 'else' or it would spin the dispatcher forever
        return (["if %s<%s then" % (n_j, obf_num(pivot, depth, rng))] + left
                + ["else"] + right + ["end"])

    lines.append("while true do")
    lines += [" " + l for l in tree(leaves)]
    lines.append("end")
    return "\n".join(lines) + "\n"


# ---------------------------------------------------------------------------
# public API
# ---------------------------------------------------------------------------


def generate(source: bytes, level: str = DEFAULT_LEVEL, *, seed: int | None = None,
             max_output: int = DEFAULT_MAX_OUTPUT) -> bytes:
    """Obfuscate `source` into a standalone layered Lua loader."""
    if not isinstance(source, (bytes, bytearray)) or not source:
        raise ValueError("nothing to obfuscate")
    source = bytes(source)
    if len(source) > MAX_INPUT:
        raise ValueError("input is larger than the obfuscator accepts")
    level = (level or DEFAULT_LEVEL).strip().lower()
    if level not in LEVELS:
        raise ValueError("level must be one of: " + ", ".join(LEVELS))
    cfg = LEVELS[level]

    for layers in range(cfg["layers"], 0, -1):
        rng = random.Random(seed if seed is not None else random.randrange(1 << 62))
        payload = source
        for layer in range(layers):
            container = _build_container(
                payload, reversed_payload=cfg["reverse"] and layer == layers - 1)
            payload = _generate_loader(container, cfg, rng).encode("ascii")
        if len(payload) <= max_output:
            return MARKER_LINE + b"\n" + payload
    raise ValueError("the obfuscated output does not fit the size limit "
                     "even at one layer")


_S_TABLE = re.compile(
    r'local (\w+)\s*=\s*\{("(?:\\\d{3})+"(?:,"(?:\\\d{3})+")*)\}')
_K_LINE = re.compile(r'local (\w+)\s*=\s*([()0-9a-fA-FxX+\-* ]+)')
_P_TABLE = re.compile(
    r'local (\w+)\s*=\s*\{("(?:[^"\\\n]+)"(?:,"(?:[^"\\\n]+)")*)\}')
_Q_TABLE = re.compile(r'local (\w+)\s*=\s*\{([()0-9a-fA-FxX+\-* ,]+)\}')


def looks_like_catmio_obf(data: bytes) -> bool:
    """Fast structural probe: marker line or the canonical table skeleton.

    The loader always starts with the escaped-string table followed by the
    arithmetic key local, so the first kilobyte is enough; the payload
    tables further down are unpack's business, not the probe's.
    """
    if not isinstance(data, bytes) or len(data) < 64:
        return False
    head = data[:1024]
    if head.startswith(MARKER_LINE + b"\n"):
        return True
    try:
        text = head.decode("ascii")
    except UnicodeDecodeError:
        return False
    return bool(_S_TABLE.search(text) and _K_LINE.search(text))


def unpack(data: bytes, *, max_depth: int = 8) -> bytes | None:
    """Statically reverse this module's own output. No Lua is evaluated."""
    if not isinstance(data, bytes) or len(data) < 64:
        return None
    try:
        text = data.decode("ascii")
    except UnicodeDecodeError:
        return None
    text = text.lstrip("\ufeff").lstrip("\n")
    if text.startswith(MARKER_LINE.decode("ascii")):
        text = text.split("\n", 1)[1] if "\n" in text else ""

    for _layer in range(max_depth):
        m_s = _S_TABLE.search(text)
        if not m_s:
            return None
        after = text[m_s.end():]

        m_k = _K_LINE.match(after.lstrip("\n"))
        if not m_k:
            return None
        key = eval_arith(m_k.group(2))

        raw = re.findall(r'"((?:\\\d{3})+)"', m_s.group(2))
        if len(raw) < 14:
            return None
        s_strings = [bytes(int(x) for x in re.findall(r"\\(\d{3})", lit))
                     for lit in raw]
        strings = _encrypt_strings(s_strings, key)      # xor is symmetric
        try:
            alphabet = strings[0].decode("ascii")
        except UnicodeDecodeError:
            return None
        if len(set(alphabet)) < 64:
            return None

        m_p = _P_TABLE.search(after)
        m_q = _Q_TABLE.search(after[m_p.end():]) if m_p else None
        if not m_p or not m_q:
            return None
        chunks = re.findall(r'"([^"\\\n]+)"', m_p.group(2))
        if not chunks:
            return None
        try:
            q_bytes = bytes(eval_arith(e) & 0xFF
                            for e in m_q.group(2).split(",") if e.strip())
        except ValueError:
            return None
        if len(q_bytes) < 4:
            return None

        blob = _b64_decode("".join(chunks), alphabet)
        container = _parse_container(_xor_bytes(blob, q_bytes))
        if container is None:
            return None
        if container.startswith(MARKER_LINE):
            text = container.decode("ascii", "replace").lstrip("\n")
            continue
        inner_head = container[:4096].decode("ascii", "replace")
        if _S_TABLE.search(inner_head) and _K_LINE.search(inner_head):
            text = container.decode("ascii", "replace").lstrip("\n")
            continue
        return container
    return None
