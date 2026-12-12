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
from dataclasses import dataclass, field

from catlog.generic.lexer import tokenize
from catlog.static_loaders import http_loader, literal_loader
from catlog.recovery import recover_source
from catlog.luaprotect import (dispatcher_urls, runner_body_spec, slug_of,
                               verify_runner_body)
from bot.fetch import script_body_error

MAX_INPUT = 4 * 1024 * 1024
MAX_DEPTH = 4
MAX_PASTED = 8 * 1024

# A whole literal loader statement pasted inside a small chunk, e.g. after a
# getgenv().script_key assignment. The URL stays a literal: nothing is executed.
_PASTED_LOADER = re.compile(
    rb'loadstring\s*\(\s*game\s*[.:]\s*HttpGet(?:Async)?\s*\(\s*["\']'
    rb'(https://[A-Za-z0-9._~:/?#\[\]@!$&\'()*+,;=%-]{8,4096})["\']\s*\)\s*\)\s*\(\s*\)')


@dataclass
class ChainResult:
    ok: bool
    status: str
    output: bytes | None
    metadata: dict
    extras: list = field(default_factory=list)


def _hash(data):
    return hashlib.sha256(data).hexdigest()


def _unwrap(raw):
    current = raw
    for _ in range(MAX_DEPTH):



        if re.match(rb'\s*(?:local|function|if|for|while|repeat|do|print|warn|game|workspace|getgenv)\b', current):
            break
        tokens = tokenize(current.decode('utf-8-sig'))
        url = http_loader(tokens)
        if url is not None:
            return current, url
        decoded = literal_loader(tokens)
        if decoded is None or decoded == current:
            break
        current = decoded
    return current, None


def _pasted_loader_url(source):
    """The literal HttpGet URL inside a small pasted loader statement, or None."""
    if not isinstance(source, bytes) or not 0 < len(source) <= MAX_PASTED:
        return None
    match = _PASTED_LOADER.search(source)
    if not match:
        return None
    return match.group(1).decode('ascii')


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


async def _download(broker, url, deadline):
    """One bounded GET through the per-job broker; (bytes | None)."""
    if time.monotonic() >= deadline:
        return None
    try:
        response = await broker.perform({'Url': url, 'Method': 'GET'})
    except (OSError, ValueError, asyncio.TimeoutError):
        return None
    if not response.get('Success'):
        return None
    try:
        return response['Body'].encode('utf-8')
    except (KeyError, UnicodeError):
        return None


async def _follow_luaprotect(broker, stage, deadline, metadata):
    """Literal LuaProtect dispatcher branches and runner bodies, as extras.

    Nothing is evaluated: dispatcher /u/ URLs and runner-body URLs plus their
    declared sha256 are data declarations inside readable Lua. A terminal body
    from a third-party VM stays an unrecovered payload.
    """
    extras = []
    branches = dispatcher_urls(stage)
    fetched_bodies = {}
    for url in branches:
        raw = await _download(broker, url.decode('ascii'), deadline)
        if not raw or script_body_error(raw):
            continue
        metadata.setdefault('luaprotect_branches', []).append({
            'url': url.decode('ascii'), 'bytes': len(raw),
            'sha256': _hash(raw)})
        extras.append((f"luaprotect_{slug_of(url)}.lua", raw))
        spec = runner_body_spec(raw)
        if spec is None:

            continue
        if spec['url'] in fetched_bodies:

            continue
        body = await _download(broker, spec['url'], deadline)
        if not body or not verify_runner_body(spec, body):
            continue
        fetched_bodies[spec['url']] = True
        metadata.setdefault('luaprotect_runner_bodies', []).append({
            'url': spec['url'], 'bytes': len(body),
            'sha256': spec['sha256'], 'verified': True})
        extras.append((f"runner_body_{slug_of(spec['url'])}.lua", body))
    return extras


async def resolve(source: bytes, *, timeout: float, max_output: int,
                  http_enabled: bool, public_url: str = '', fallback: bytes | None = None):
    """Return None unless input is an explicitly recognized linear loader.

    A public_url is allowed only for a caller-authenticated audited profile.
    Incomplete results retain readable source without product-specific filters.
    """
    if not isinstance(source, bytes) or not 0 < len(source) <= MAX_INPUT:
        return None
    url = ''
    if public_url:
        url = public_url
    elif source.lstrip(b'\xef\xbb\xbf \t\r\n').startswith(
            (b'loadstring', b'load(', b'load ', b'return', b'assert')):
        try:
            url = _unwrap(source)[1] or ''
        except (ValueError, UnicodeError, RecursionError):
            url = ''
    if not url:
        url = _pasted_loader_url(source) or ''
    if not url:
        return None
    metadata = {'schema':1, 'engine':'public-static-chain', 'input_sha256':_hash(source),
                'payload_executed':False, 'complete_original_text':False,
                'wrapper_error_equivalence':False, 'live_roblox_verified':False,
                'requests':0, 'stages':[], 'max_depth':MAX_DEPTH}
    kept = fallback if fallback and len(fallback) <= max_output else None
    def finish(status, output=None, ok=False, extras=None):
        data = output if output is not None else kept
        metadata['output_sha256'] = _hash(data) if data else None
        return ChainResult(ok, status, data, metadata, extras or [])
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
                if recovery.metadata.get('exact_specimen_match'):
                    extras = await _follow_luaprotect(broker, recovery.output, deadline, metadata)
                    status = recovery.status
                    if metadata.get('luaprotect_runner_bodies'):
                        status = ('static loader recovered; audited dispatcher and LuaProtect '
                                  'runner stages; terminal payload remains a VM and was not devirtualized')
                    room = max_output - len(recovery.output or b'')
                    extras = [(n, b) for n, b in extras if len(b) <= room][:8]
                    return finish(status, recovery.output, extras=extras)
                current = recovery.output
            else:
                current = raw
            current, next_url = _unwrap(current)
            if next_url:
                url = next_url
                continue
            if dispatcher_urls(current):
                extras = await _follow_luaprotect(broker, current, deadline, metadata)
                room = max_output - len(current)
                extras = [(n, b) for n, b in extras if len(b) <= room][:8]
                if kept is None:
                    kept = current
                return finish('static source recovered; LuaProtect dispatcher stages followed; '
                               'terminal payloads remain VM-obfuscated', extras=extras)
            if not _source_candidate(current):
                return finish('the remaining stage is still obfuscated or unsupported; source recovery stopped')
            status = recovery.status if recovery is not None else 'static source recovered; runtime behavior and final payload completeness were not verified'
            return finish(status, current)
        except (ValueError, UnicodeError, RecursionError, OSError):
            return finish('the downloaded stage could not be decoded safely; source recovery stopped')
    return finish('loader chain depth limit reached; source recovery stopped')
