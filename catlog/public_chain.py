"""Static, linear public-HTTPS loader recovery. Never evaluates downloaded Lua.

Only whole-chunk literal HttpGet loaders are followed. Branches, auth/key flows,
POSTs, WebSockets, arbitrary headers and runner/session requests are not followed.
Network policy and SSRF protection come from the existing per-job HTTPS broker.
"""
from __future__ import annotations
import asyncio
import hashlib
import re
import time
from dataclasses import dataclass

from catlog.generic.lexer import tokenize
from catlog.static_loaders import http_loader, literal_loader
from catlog.recovery import recover_source
from bot.fetch import script_body_error

MAX_INPUT = 4 * 1024 * 1024
MAX_DEPTH = 4


@dataclass
class ChainResult:
    ok: bool
    status: str
    output: bytes | None
    metadata: dict


def _hash(data):
    return hashlib.sha256(data).hexdigest()


def _unwrap(raw):
    current = raw
    for _ in range(MAX_DEPTH):
        tokens = tokenize(current.decode('utf-8-sig'))
        url = http_loader(tokens)
        if url is not None:
            return current, url
        decoded = literal_loader(tokens)
        if decoded is None or decoded == current:
            break
        current = decoded
    return current, None


def request_url(source):
    """Inspect a bounded whole-chunk loader without performing any request."""
    if not isinstance(source, bytes) or not 0 < len(source) <= MAX_INPUT:
        return None
    if not source.lstrip(b'\xef\xbb\xbf \t\r\n').startswith(
            (b'loadstring', b'load(', b'load ', b'return', b'assert')):
        return None
    try:
        return _unwrap(source)[1]
    except (ValueError, UnicodeError, RecursionError):
        return None


def key_gate(raw):
    # Recognize a concrete public runner stub, not a comment mentioning keys.
    text = raw[:32768].decode('utf-8', 'ignore')
    return bool(re.search(r'\blocal\s+_LP_CONFIG\s*=\s*\{', text)
                and re.search(r'\bSCRIPT_ID\s*=', text)
                and (re.search(r'\bRUNNER_KEY_PROMPT\s*=\s*["\']?1', text)
                     or re.search(r'\bKEY_FLOW_URL\s*=\s*["\']https://', text)))


def _source_candidate(raw):
    if not raw or b'\x00' in raw or script_body_error(raw):
        return False
    text = raw.decode('utf-8-sig')
    if re.search(r'(?i)(?:protected using AntiLua|Luraph Obfuscator|ObfuscatorNL|generated using MoonVeil)', text[:2048]):
        return False
    if len(raw) > 16384 and text.count('\n') < 5 and re.search(r'return\s*\(?\s*function', text[:2048]):
        return False
    tokens = tokenize(text)
    return bool(tokens and tokens[0].kind == 'name'
                and tokens[0].text in {'local','return','function','if','for','while','repeat',
                                       'do','print','warn','game','workspace','getgenv','loadstring','load'})


async def resolve(source: bytes, *, timeout: float, max_output: int,
                  http_enabled: bool, public_url: str = '', fallback: bytes | None = None):
    """Return None unless input is an explicitly recognized linear loader.

    A public_url is allowed only for a caller-authenticated audited profile.
    Incomplete results retain the last meaningful source, never an auth stub.
    """
    if not isinstance(source, bytes) or not 0 < len(source) <= MAX_INPUT:
        return None
    if not public_url and not source.lstrip(b'\xef\xbb\xbf \t\r\n').startswith(
            (b'loadstring', b'load(', b'load ', b'return', b'assert')):
        return None
    try:
        _, url = _unwrap(source) if not public_url else (source, public_url)
    except (ValueError, UnicodeError, RecursionError):
        return None
    if not url:
        return None
    metadata = {'schema':1, 'engine':'public-static-chain', 'input_sha256':_hash(source),
                'payload_executed':False, 'complete_original_text':False,
                'wrapper_error_equivalence':False, 'live_roblox_verified':False,
                'requests':0, 'stages':[], 'max_depth':MAX_DEPTH}
    kept = fallback if fallback and len(fallback) <= max_output else None
    def finish(status, output=None, ok=False):
        data = output if output is not None else kept
        metadata['output_sha256'] = _hash(data) if data else None
        return ChainResult(ok, status, data, metadata)
    if not http_enabled:
        return finish('HTTP disabled; the next stage was not recovered')
    from catlog.script_http import ScriptHTTPBroker
    broker = ScriptHTTPBroker(max(1, timeout))
    deadline = time.monotonic() + max(0, timeout)
    seen_urls, seen_bodies = set(), {_hash(source)}
    for _ in range(MAX_DEPTH):
        if url in seen_urls:
            return finish('loader chain cycle detected; source recovery stopped')
        if time.monotonic() >= deadline:
            return finish('execution time limit reached during static loader recovery')
        seen_urls.add(url)
        try:
            response = await broker.perform({'Url':url, 'Method':'GET'})
        except (OSError, ValueError, asyncio.TimeoutError):
            return finish('public HTTPS stage could not be downloaded; source recovery stopped')
        metadata['requests'] += 1
        if not response.get('Success'):
            return finish('public HTTPS stage could not be downloaded; source recovery stopped')
        raw = response['Body'].encode('utf-8')
        if len(raw) > max_output:
            return finish('output exceeds the configured size limit')
        digest = _hash(raw)
        if digest in seen_bodies:
            return finish('loader chain cycle detected; source recovery stopped')
        seen_bodies.add(digest)
        metadata['stages'].append({'bytes':len(raw),'sha256':digest})
        if key_gate(raw):
            return finish('key verification is required by the next stage; game source was not recovered')
        if script_body_error(raw):
            return finish('the HTTP response was not Lua source; source recovery stopped')
        try:
            recovery = recover_source(raw, max_output=max_output)
            if recovery is not None:
                if recovery.ok:
                    return finish(recovery.status, recovery.output, ok=True)
                refresh = recovery.metadata.get('public_loader_url', '')
                if refresh:
                    if kept is None:
                        kept = recovery.output
                    url = refresh
                    continue
                current = recovery.output
            else:
                current = raw
            current, next_url = _unwrap(current)
            if key_gate(current):
                return finish('key verification is required by the next stage; game source was not recovered')
            if next_url:
                url = next_url
                continue
            if not _source_candidate(current):
                return finish('the remaining stage is still obfuscated or unsupported; source recovery stopped')
            return finish('static source recovered; runtime behavior and final payload completeness were not verified', current)
        except (ValueError, UnicodeError, RecursionError, OSError):
            return finish('the downloaded stage could not be decoded safely; source recovery stopped')
    return finish('loader chain depth limit reached; source recovery stopped')
