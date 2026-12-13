"""Deliver only clean original source: keep obfuscator output out of results.

The bot attaches exactly one result file per job. For a long time that file
could also be an obfuscated stage, a packed buffer, or a trace dominated by
VM decode writes (whole outputs made of ``buffer.writestring`` calls or
numeric decode tables). That is not what the person asked for: it is the
obfuscator's machinery, not their script.

This gate is a delivery policy, not a recovery claim. It never says a
payload is the *original* source; it only says the payload is not fit to
be presented as the result. Verified audited reconstructions (hash-locked
profiles) bypass the status denial, because their authenticity comes from
the pinned sha256, not from heuristics; their content still has to look
like readable source.

The thresholds come from measured corpora, with wide margins on both
sides: decode-noise traces show 55-99% noise lines while recovered
readable sources stay under 8%, and packed stages are one huge line while
readable sources keep lines short. No single metric decides: every
rejection names its reason so the failure footer can tell the truth.
"""
from __future__ import annotations

import re

from bot.detector import detect as _detect_fingerprints

# Statuses whose output is a verified reconstruction, not a heuristic guess.
# Their artifacts are pinned by sha256 in catlog/recovery, catlog/volt and
# catlog/orvyn; the content checks below still apply to them.
AUDITED_COMPLETE = (
    'finished: audited payload reconstruction',
    'finished: volt audited',
    'finished: orvyn profile',
    'finished: catmio-obf',
)

# Loader / VM statuses: the payload is an intermediate stage or still a VM,
# never the original script the person uploaded.
_LOADER_ONLY = re.compile(
    r'(?:^static loader recovered;)'
    r'|(?:^generic static partial:)'
    r'|(?:^voltfuscator partial:)'
    r'|(?:\bvm\b.*\bremains?\b|\bremains?\b.*\bvm\b)'
    r'|(?:could not be downloaded)'
    r'|(?:was not lua)'
    r'|(?:could not be decoded safely)'
    r'|(?:loader chain cycle)'
    r'|(?:loader chain depth)'
    r'|(?:during static loader recovery)'
    r'|(?:the remaining stage is still obfuscated)')

_BINARY_MAGIC = (b'\x1bLJ', b'\x1bLua')
_PACKED_MAGIC = (b'ANTI!!', b'SOTR>', b'SOTR?', b'LPH!')

# A decode-table noise line: only digits, separators and brackets.
_NUMERIC_NOISE = re.compile(r'^[\s\d,{};.\[\]]*$')
# The engine's collapsed decode-run shape: writestring(buf, offset, "lit").
_DECODE_WRITE = re.compile(rb'buffer\.writestring\s*\(\s*[\w.\[\]\'"]+\s*,\s*\d+\s*,\s*["\']')
# Engine-generated introspection loops and probes, never original code.
_ENGINE_NOISE = re.compile(
    r'^\s*(?:for\s+_i,\s+_v\s+in\s+pairs\(|for\s+__catmio|'
    r'debug\.(?:getinfo|info|traceback)\()')

# Ratio gates (measured margins: noise traces 55-99%, clean sources < 8%).
MIN_RATIO_LINES = 16
MAX_NUMERIC_NOISE = 0.35
MAX_DECODE_WRITES = 0.50
MAX_ENGINE_NOISE = 0.08
MAX_LONG_LINES = 0.10
LONG_LINE_BYTES = 512
# A packed blob is a handful of lines with a giant one (measured stages are
# 1-4 lines), not one long config line inside a 1000+ line readable source.
BLOB_MAX_LINES = 8
BLOB_MIN_BYTES = 2048


def status_reject(status: str) -> bool:
    """True when the run status itself says the output is not the script."""
    text = (status or '').lower()
    if not text:
        return False
    if text.startswith(AUDITED_COMPLETE):
        return False
    return bool(_LOADER_ONLY.search(text))


def _noise_ratios(data: bytes) -> tuple[float, float, float, float]:
    """(numeric, decode-write, engine-noise, long) line ratios for the payload."""
    lines = data.split(b'\n')
    total = len(lines)
    if total < MIN_RATIO_LINES:
        return 0.0, 0.0, 0.0, 0.0
    numeric = writes = engine = longs = 0
    for line in lines:
        stripped = line.strip()
        if not stripped:
            continue
        if _NUMERIC_NOISE.match(stripped.decode('utf-8', 'replace')):
            numeric += 1
        if _DECODE_WRITE.search(line):
            writes += 1
        if _ENGINE_NOISE.match(line.decode('utf-8', 'replace')):
            engine += 1
        if len(line) > LONG_LINE_BYTES:
            longs += 1
    return (numeric / total, writes / total, engine / total, longs / total)


def _packed_blob(data: bytes) -> bool:
    """A stage compressed into a few lines with one giant payload line."""
    lines = [line for line in data.split(b'\n') if line.strip()]
    if len(lines) > BLOB_MAX_LINES:
        return False
    return any(len(line) > BLOB_MIN_BYTES for line in lines)


def reject_reason(data: bytes) -> str | None:
    """A public reason when the payload must not be the job result; None if clean.

    The returned sentences are fixed text: nothing from the payload is echoed.
    """
    if not data or not data.strip():
        return 'no recoverable source was observed'
    head = data[:4096]
    if any(magic in head[:4] for magic in _BINARY_MAGIC) or b'\x00' in head:
        return 'a binary bytecode payload remains; the original source was not recovered'
    if any(magic in data[:64] for magic in _PACKED_MAGIC):
        return 'a packed obfuscator buffer remains; the original source was not recovered'
    if _packed_blob(data):
        return 'the payload is still one packed data blob; the original source was not recovered'
    try:
        text = data.decode('utf-8', 'replace')
    except UnicodeError:
        return 'the recovered payload is not readable Lua source'
    from catlog.generic.backend import looks_like_source
    if not looks_like_source(data[:512 * 1024]):
        return 'the recovered payload is not readable Lua source'
    for hit in _detect_fingerprints(text):
        if hit.weight >= 0.80:
            return (f'the payload still carries a {hit.display} signature; '
                    'the original source was not recovered')
    numeric, writes, engine, longs = _noise_ratios(data)
    if writes > MAX_DECODE_WRITES:
        return 'the output is dominated by VM decode writes, not by the original script'
    if numeric > MAX_NUMERIC_NOISE:
        return 'the output is dominated by obfuscator decode tables, not by the original script'
    if engine > MAX_ENGINE_NOISE:
        return 'the output is dominated by environment probes, not by the original script'
    if longs > MAX_LONG_LINES:
        return 'the output is dominated by packed data lines, not by the original script'
    return None


def delivery_gate(status: str, body: bytes) -> tuple[bool, str | None]:
    """(deliver, reason): the whole attachment policy for a job payload.

    ``deliver`` is False when the payload must not be attached. ``reason``
    is a fixed public sentence when the content itself is unfit (so the
    footer can name it); it is None when the run status already explains
    the denial and ``failure_reason`` will phrase it.

    Audited complete reconstructions pass untouched: their authenticity is
    the pinned sha256, not a heuristic, so a config-heavy table layout in
    a verified artifact must not be second-guessed here.
    """
    if (status or '').lower().startswith(AUDITED_COMPLETE):
        return True, None
    if status_reject(status):
        return False, None
    reason = reject_reason(body)
    if reason:
        return False, reason
    return True, None
