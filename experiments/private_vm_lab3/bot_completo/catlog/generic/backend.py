"""Bounded obfuscator-independent extraction. No eval, Lua VM, or host requests.

Decoded blobs and literal loader stages are candidates, never proof of reachability
or of whole-program equivalence. Only lexical string normalization edits source.
"""
from __future__ import annotations
import base64
import hashlib
import json
import lzma
import re
import struct
import zlib
from dataclasses import dataclass
from .lexer import tokenize, ProfileMismatch
from catlog.output import brand_lua

MAX_INPUT = 4 * 1024 * 1024
MAX_BLOB = 2 * 1024 * 1024
MAX_TOTAL = 6 * 1024 * 1024
MAX_ARTIFACTS = 48
MAX_DEPTH = 3


class StaticLimit(ValueError):
    pass


def sha(data):
    return hashlib.sha256(data).hexdigest()


def quote(value):
    out = ['"']
    for b in value:
        if b == 34: out.append('\\"')
        elif b == 92: out.append('\\\\')
        elif 32 <= b <= 126: out.append(chr(b))
        else: out.append('\\%03d' % b)
    return ''.join(out) + '"'


def literal_loader(tokens):
    """Recognize only a whole chunk consisting of a direct literal loader call.

    This extracts its input; it does NOT assert that loadstring is the stock
    compiler, validate the embedded language, or execute the resulting function.
    """
    ts = list(tokens)
    while ts and ts[-1].text == ';': ts.pop()
    if ts and ts[0].text == 'return': ts.pop(0)
    if not ts or ts[0].text not in ('loadstring', 'load'): return None
    p = 1
    if p < len(ts) and ts[p].text == '(':
        p += 1
        if p >= len(ts) or ts[p].kind != 'string': return None
        blob = ts[p].value; p += 1
        while p + 1 < len(ts) and ts[p].text == '..' and ts[p+1].kind == 'string':
            blob += ts[p+1].value; p += 2
            if len(blob) > MAX_BLOB: return None
        if p >= len(ts) or ts[p].text != ')': return None
        p += 1
    elif p < len(ts) and ts[p].kind == 'string':
        blob = ts[p].value; p += 1
    else: return None
    suffix = [t.text for t in ts[p:]]
    if suffix not in (['(', ')'], ['(', '...', ')']): return None
    return blob


def looks_like_source(blob):
    try: text = blob.decode('utf-8')
    except UnicodeError: return False
    if '\x00' in text or not text.strip(): return False
    if sum(c.isprintable() or c in '\r\n\t' for c in text) / len(text) < .95: return False
    return bool(re.search(r'\b(local|return|function|print|warn|loadstring)\b', text))


def decoded_forms(blob):
    """Small explicit codec set, strict alphabets and bounded decompression."""
    if not 8 <= len(blob) <= MAX_BLOB: return
    compact = re.sub(rb'\s+', b'', blob)
    if len(compact) >= 16 and len(compact) % 2 == 0 and re.fullmatch(rb'[0-9a-fA-F]+', compact):
        yield 'hex', bytes.fromhex(compact.decode('ascii'))
    if len(compact) >= 16 and len(compact) % 4 == 0 and re.fullmatch(rb'[A-Za-z0-9+/]*={0,2}', compact):
        try:
            value = base64.b64decode(compact, validate=True)
            if base64.b64encode(value) == compact: yield 'base64', value
        except ValueError: pass
    if len(compact) >= 16 and len(compact) % 4 == 0 and re.fullmatch(rb'[A-Za-z0-9_\-]*={0,2}', compact) and (b'_' in compact or b'-' in compact):
        value = base64.urlsafe_b64decode(compact)
        if base64.urlsafe_b64encode(value) == compact: yield 'base64url', value
    if blob.startswith(b'<~') and blob.endswith(b'~>'):
        try: yield 'ascii85', base64.a85decode(blob, adobe=True)
        except ValueError: pass
    if blob.startswith((b'SOTR>', b'SOTR?')):
        data = blob[5:].replace(b'z', b'!!!!!')
        if len(data) <= MAX_BLOB and len(data) % 5 == 0 and all(33 <= b <= 117 for b in data):
            out = bytearray()
            for p in range(0, len(data), 5):
                v = 0
                for b in data[p:p+5]: v = v * 85 + b - 33
                if v > 0xffffffff: break
                out.extend(struct.pack('<I', v))
            else: yield 'sotr-base85-le', bytes(out)
    if blob.startswith(b'\x1f\x8b') or (len(blob) >= 2 and blob[0] == 120 and (blob[0]*256+blob[1]) % 31 == 0):
        try:
            decoder = zlib.decompressobj(31 if blob.startswith(b'\x1f\x8b') else 15)
            value = decoder.decompress(blob, MAX_BLOB+1)
            if decoder.eof and not decoder.unused_data and len(value) <= MAX_BLOB:
                yield 'gzip' if blob.startswith(b'\x1f\x8b') else 'zlib', value
        except zlib.error: pass
    if blob.startswith(b'\xfd7zXZ\x00'):
        try:
            decoder = lzma.LZMADecompressor(memlimit=32*1024*1024)
            value = decoder.decompress(blob, max_length=MAX_BLOB+1)
            if decoder.eof and not decoder.unused_data and len(value) <= MAX_BLOB: yield 'xz', value
        except lzma.LZMAError: pass


@dataclass
class Analysis:
    output: bytes | None
    report: dict
    artifacts: list[tuple[str, bytes]]


def analyze(raw: bytes) -> Analysis:
    if len(raw) > MAX_INPUT: raise StaticLimit('input size limit')
    try: source = raw.decode('utf-8-sig')
    except UnicodeError as exc: raise StaticLimit('input must be UTF-8 Lua source') from exc
    report = {'schema': 1, 'engine': 'generic-static', 'input_sha256': sha(raw),
              'payload_executed': False, 'complete_devirtualization': False,
              'vm_remaining': 'unknown', 'source_offset_unit': 'Unicode code points in UTF-8-sig-decoded input',
              'normalized_literals': 0,
              'literal_loader_stages': 0, 'artifacts': [], 'warnings': [],
              'limits': {'input_bytes': MAX_INPUT, 'blob_bytes': MAX_BLOB,
                         'artifact_bytes': MAX_TOTAL, 'artifacts': MAX_ARTIFACTS, 'depth': MAX_DEPTH}}
    artifacts = []; inventory = []; queue = []; seen = set(); used = 0
    def add(blob, codec, parent, depth, role='unverified-candidate', extension=None):
        nonlocal used
        digest = sha(blob)
        if not blob or digest in seen: return
        if len(blob) > MAX_BLOB or used + len(blob) > MAX_TOTAL or len(artifacts) >= MAX_ARTIFACTS:
            if 'artifact budget reached' not in report['warnings']: report['warnings'].append('artifact budget reached')
            return
        seen.add(digest); used += len(blob)
        ext = extension or ('lua' if looks_like_source(blob) else 'bin')
        name = f'candidate_{len(artifacts)+1:03d}.{ext}'
        artifacts.append((name, blob))
        report['artifacts'].append({'name': name, 'bytes': len(blob), 'sha256': digest,
                                    'codec': codec, 'parent': parent, 'depth': depth, 'role': role})
        if extension != 'json': queue.append((blob, name, depth))
    try: tokens = tokenize(source)
    except (ValueError, RecursionError) as exc:
        report['warnings'].append('unsupported or malformed lexical syntax; source retained without rewriting')
        return Analysis(None, report, [])
    edits = []
    def scan(ts, parent, depth, include_inventory=False):
        loader = literal_loader(ts)
        if loader is not None and depth < MAX_DEPTH:
            report['literal_loader_stages'] += 1
            add(loader, 'literal-loader-input', parent, depth+1, 'loader-input-not-executed')
        for index, t in enumerate(ts):
            if t.kind != 'string': continue
            value = t.value
            if include_inventory:
                inventory.append({'offset': t.start, 'end': t.end, 'bytes': len(value),
                                  'sha256': sha(value), 'base64': base64.b64encode(value).decode('ascii')})
            if len(value) >= 24 and depth < MAX_DEPTH:
                for codec, decoded in decoded_forms(value): add(decoded, codec, f'{parent}:literal@{t.start}', depth+1)
            # Literal numeric char calls are extracted only, never rewritten:
            # string/char can be replaced or shadowed by the uploaded program.
        for i in range(len(ts)-4):
            if [t.text for t in ts[i:i+4]] != ['string', '.', 'char', '(']: continue
            vals=[]; j=i+4; want_number=True
            while j < len(ts) and len(vals) <= 4096:
                t=ts[j]
                if want_number and t.kind=='number':
                    try:
                        v=int(t.text, 16) if t.text.lower().startswith('0x') else int(t.text, 10)
                    except ValueError: break
                    if not 0 <= v <= 255: break
                    vals.append(v); want_number=False
                elif not want_number and t.text==',': want_number=True
                elif not want_number and t.text==')':
                    if vals and depth < MAX_DEPTH: add(bytes(vals),'literal-char-arguments',f'{parent}:call@{ts[i].start}',depth+1)
                    break
                else: break
                j+=1
    # Data-only family plugin: decrypt literal containers, not the source VM.
    from .chacha import extract as extract_chacha
    from .vmcontainer import parse as parse_vm_container
    for blob, provenance in extract_chacha(source, tokens):
        parent = 'input:literal@'+str(provenance['literal_offset'])
        add(blob, 'custom64-chacha20', parent, 1, 'integrity-checked-container')
        report.setdefault('container_provenance', []).append(provenance)
        try:
            parsed = parse_vm_container(blob)
        except ValueError:
            report['warnings'].append('ChaCha container found but VM data layout did not validate')
        else:
            add(json.dumps(parsed, ensure_ascii=True, indent=2).encode(), 'partial-vm-data', sha(blob),
                2, 'raw-instructions-not-devirtualized', 'json')
            report['vm_remaining'] = True
            report.setdefault('vm_containers', []).append({k:parsed[k] for k in
                ('prototype_count','instruction_words','constant_count','unparsed_code_bytes','container_trailing_bytes')})
    scan(tokens, 'input', 0, True)
    for t in tokens:
        if t.kind == 'string' and t.text[:1] in ('"', "'") and '\\' in t.text:
            canonical=quote(t.value)
            if canonical != t.text:
                # Reparse to verify the exact byte value before editing.
                check=tokenize(canonical)
                if len(check)==1 and check[0].value==t.value: edits.append((t.start,t.end,canonical))
    report['normalized_literals']=len(edits)
    normalized=source
    for start,end,replacement in reversed(edits): normalized=normalized[:start]+replacement+normalized[end:]
    cursor=0
    while cursor<len(queue):
        blob,parent,depth=queue[cursor];cursor+=1
        if depth>=MAX_DEPTH: continue
        for codec,decoded in decoded_forms(blob): add(decoded,codec,parent,depth+1)
        if looks_like_source(blob):
            try: scan(tokenize(blob.decode('utf-8')),parent,depth)
            except (ValueError, RecursionError): pass
    # Main output is the original chunk with byte-equivalent string spelling.
    # Candidate stage inputs remain separate to avoid losing wrapper semantics.
    output=brand_lua(normalized.encode('utf-8')) if edits else None
    report.update(literal_count=len(inventory), token_count=len(tokens), artifact_bytes=used,
                  output_role='lexically-normalized-input' if output else None,
                  output_sha256=sha(output) if output else None)
    inv=json.dumps({'schema':1,'strings':inventory},ensure_ascii=True,separators=(',',':')).encode()
    if used + len(inv)<=MAX_TOTAL: artifacts.insert(0,('static_strings.json',inv))
    else: report['warnings'].append('string inventory exceeded budget and was omitted')
    return Analysis(output, report, artifacts)
