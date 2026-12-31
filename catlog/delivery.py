"""One Lua output: clean original source only, a safe failure comment last.

The attached result is never an obfuscated stage, a packed buffer, a loader
stub or a VM-decode trace: catlog.clean_source gates every payload with a
recoverable body. Never echo arbitrary exceptions, input snippets, keys, or
host paths in the footer. This is presentation, not a claim of whole-program
devirtualization.
"""
from __future__ import annotations
import re

from .output import BANNER, brand_lua, format_trace, is_engine_dump, payload_has_code, prepare_output
from .clean_source import delivery_gate

FOOTER = '-- catmio couldnt dump it fully by reason: '
_PACKED_MAGIC = (b'ANTI!!', b'SOTR>', b'SOTR?', b'LPH!')
_TYPES = r'(?:nil|number|string|table|boolean|function|thread|userdata|buffer|vector)'
_RUNTIME_ERRORS = (
    rf'attempt to compare {_TYPES} (?:<|<=|with) {_TYPES}',
    rf'attempt to (?:index|call|perform arithmetic on|concatenate|get length of) (?:a )?{_TYPES} value',
    rf'attempt to (?:add|subtract|multiply|divide|compare|concatenate) {_TYPES} and {_TYPES}',
)


def failure_reason(status: str = '', raw: bytes = b'', *, bootstrap_only=False) -> str:
    """Publish a recognized runtime shape or a fixed reason, never raw status."""
    status = (status or '')[:2048].lower()
    for pattern in _RUNTIME_ERRORS:
        match = re.search(pattern, status)
        if match:
            return match.group(0)
     
    tail = raw[-512:].splitlines()
    timeout_line = tail[-1].strip() if tail else b''
    match = re.fullmatch(rb'-- timed out after ([0-9]{1,6})s', timeout_line)
    if match:
        return 'execution time limit reached (' + match[1].decode('ascii') + 's)'
    if any(word in status for word in ('timeout', 'timed out', 'ran out of time', 'time budget', 'time limit')):
        return 'execution time limit reached'
    if 'key verification' in status:
        return 'the next stage requires key verification; game-specific source was not recovered'
    if 'loader chain cycle' in status:
        return 'a repeated loader stage was detected; recovery stopped to prevent a loop'
    if 'loader chain depth' in status:
        return 'the loader chain depth limit was reached'
    if 'public https stage' in status:
        return 'the next public HTTPS stage could not be downloaded'
    if 'could not be decoded safely' in status:
        return 'the downloaded stage could not be decoded safely'
    if 'http response was not lua' in status:
        return 'the server returned non-Lua content instead of the next script'
    if 'static source recovered;' in status:
        return 'static source was recovered but runtime behavior and final payload completeness were not verified'
    if 'invalid job resource budget' in status:
        return 'the configured job resource budget is invalid'
    if 'input exceeds' in status:
        return 'the input is empty, unsafe, or exceeds the configured size limit'
    if 'compilation failed' in status or 'syntax error' in status:
        return 'script compilation failed'
    if 'dispatcher' in status:
        return 'only the dispatcher was recovered; the final game payload was not recovered'
    if 'http' in status and any(word in status for word in ('not executed', 'disabled', 'off', 'blocked')):
        return 'an HTTP request was not executed; the next stage was not recovered'
    if 'generic static partial:' in status or 'voltfuscator partial:' in status:
        return 'static data was extracted but the source VM was not devirtualized'
    if any(word in status for word in ('not installed', 'not executable', 'runtime preflight', 'unable to start', 'engine is missing', 'architecture', 'runtime files')):
        return 'the required runtime is unavailable or incompatible'
    if 'job workspace could not be written' in status:
        return 'the hosting job workspace could not be written'
    if 'job processing failed before' in status:
        return 'job processing failed before an engine result was available'
    if 'job output could not be read' in status:
        return 'the generated job output could not be read'
    if 'result preparation failed' in status:
        return 'the generated result could not be prepared for delivery'
    if 'input could not be read' in status or 'download failed' in status:
        return 'the input could not be read or downloaded'
    if 'larger than' in status or 'output budget' in status or 'output exceeds' in status:
        return 'the output exceeded the configured size limit'
    if 'step limit' in status or 'statement limit' in status or 'tracing limit' in status:
        return 'the tracing limit was reached'
    if 'task limit' in status:
        return 'the task limit was reached'
    if 'anti-tamper' in status:
        return 'the script anti-tamper check stopped execution'
    if 'spawned task failed' in status:
        return 'a spawned task failed; its exact error is unavailable'
    if 'event callback failed' in status:
        return 'an event callback failed; its exact error is unavailable'
    if 'unimplemented' in status or 'unsupported' in status:
        return 'an operation required by the script is unsupported by the tracing environment'
    if 'function body was not observed' in status:
        return 'a function body was not observed'
    if 'simulation' in status:
        return 'a required service used local simulation; complete recovery was not verified'
    if bootstrap_only:
        return 'only encrypted bootstrap data was observed; source recovery did not complete'
    if 'still obfuscated' in status:
        return 'the remaining payload is still obfuscated; source recovery did not complete'
    if 'script raised an error' in status:
        return 'the script raised an error; its exact details are unavailable or unsafe to display'
    if 'packed source:' in status or 'completeness could not be verified' in status:
        return 'trace completeness could not be verified'
    if any(word in status for word in ('no output', 'no executable', 'no dump', 'no recoverable source')):
        return 'no recoverable source was observed'
    if 'error' in status or 'exited' in status:
        return 'execution stopped with an error; its exact details are unavailable or unsafe to display'
    return 'execution stopped before complete source recovery; the exact reason is unavailable'


def _statement_end(tokens, end: int, source: str) -> bool:
    if end == len(tokens):
        return True
    if tokens[end].text == ';':
        return True
     
     
    gap = source[tokens[end - 1].end:tokens[end].start]
    return ('\n' in gap and tokens[end].kind == 'name'
            and tokens[end].text not in {'and', 'or'})


def strip_unused_packed_prefix(raw: bytes) -> tuple[bytes, bool, bool]:
    """Remove only proven-unused, leading packed-buffer trace declarations.

    Parse string boundaries rather than applying regex to code/string data.
    If a buffer identifier is used anywhere else, retain the declaration.
    Return (remaining trace, prefix removed, remaining code exists).
    """
     
     
     
    if b'buffer' not in raw or b'fromstring' not in raw:
        return raw, False, payload_has_code(raw)
    try:
        from catlog.generic.lexer import tokenize
        source = raw.decode('utf-8')
        tokens = tokenize(source)
    except (UnicodeError, ValueError, RecursionError):
        return raw, False, payload_has_code(raw)
    if not tokens:
        return raw, False, False
    edits = []
    removed_tokens = set()
    cursor = 0
    for _ in range(8):
        group = tokens[cursor:cursor + 9]
        if len(group) != 9:
            break
        texts = [t.text for t in group]
        if (texts[0] != 'local' or group[1].kind != 'name'
                or texts[2:7] != ['=', 'buffer', '.', 'fromstring', '(']
                or group[7].kind != 'string' or texts[8] != ')'
                or len(group[7].value or b'') < 128
                or not group[7].value.startswith(_PACKED_MAGIC)):
            break
        end = cursor + 9
        if not _statement_end(tokens, end, source):
            break
        name = group[1].text
        if any(t.kind == 'name' and t.text == name for i, t in enumerate(tokens)
               if not cursor <= i < end):
            break
        if end < len(tokens) and tokens[end].text == ';':
            end += 1
        edits.append((group[0].start, tokens[end - 1].end))
        removed_tokens.update(range(cursor, end))
        cursor = end
         
         
        debug = tokens[cursor:cursor + 5]
        if ([t.text for t in debug] == ['debug', '.', 'traceback', '(', ')']
                and _statement_end(tokens, cursor + 5, source)):
            end = cursor + 5
            if end < len(tokens) and tokens[end].text == ';':
                end += 1
            edits.append((tokens[cursor].start, tokens[end - 1].end))
            removed_tokens.update(range(cursor, end))
            cursor = end
    if not edits:
        return raw, False, True
    cleaned = source
    for start, end in reversed(edits):
        cleaned = cleaned[:start] + cleaned[end:]
    has_code = any(i not in removed_tokens and t.text != ';' for i, t in enumerate(tokens))
    return cleaned.encode('utf-8'), True, has_code


def _remaining_packed_source(raw: bytes, status: str) -> bool:
    if (status or '').lower().startswith(('generic static partial:', 'voltfuscator partial:')):
        return True
    head = raw[:2048].decode('utf-8', 'ignore')
    protected_header = re.search(
        r'(?im)^\s*--[^\n]*(?:protected using AntiLua|generated using MoonVeil|HoneyLUA Obfuscator|Luraph Obfuscator)', head)
    return bool(protected_header and re.search(r'\breturn\s*\(?\s*function\b', head))


def prepare_delivery(raw: bytes | None, status: str = '', *, ok=True, engine='envlog') -> bytes:
    """Return the primary Lua bytes, including a last-line failure comment.

    The result carries the script's clean original source, or nothing but a
    banner and the incompleteness reason. Obfuscated stages, packed buffers
    and decode traces are deliberately dropped at this boundary: only the
    original source or a fixed explanation is ever delivered.

    The returned footer must not pass through brand_lua/prepare_output again:
    those helpers intentionally remove comments from normal recovered code.
    """
    if ok and is_engine_dump(raw):
        # the delivered file is the original source and the banner only; the
        # engine's annotations (branches, errors, urls, unexplored paths,
        # unused strings) are comments and never reach the user
        cleaned = prepare_output(raw)
        # comment stripping keeps line numbers; drop the blank runs it leaves
        return re.sub(rb'\n{3,}', b'\n\n', cleaned.rstrip(b'\n')) + b'\n'
    original = raw or b''
    body = original
    removed = False
    if engine == 'envlog':
        body, removed, has_code = strip_unused_packed_prefix(body)
    else:
        has_code = payload_has_code(body)
    remaining_packed = not ok and _remaining_packed_source(body, status)
    compilation_failed = 'compilation failed' in (status or '').lower()
    if remaining_packed or compilation_failed:
        body, has_code = b'', False
    # The gate judges real content only: an empty body keeps its run-status
    # reason, which is more specific than any content verdict could be.
    deliver, gate_reason = delivery_gate(status, body) if body else (True, None)
    if not deliver:
        body, has_code = b'', False
        if gate_reason and not (remaining_packed or compilation_failed):
            # the gate rejected real content; its fixed reason is the truth
            return (BANNER.encode('utf-8') + b'\n\n'
                    + (FOOTER + gate_reason).encode('utf-8') + b'\n')
    incomplete = not ok or not has_code
    if has_code:
        rendered = (prepare_output(body, status if not ok else '') if engine == 'envlog'
                    else brand_lua(format_trace(body)))
    else:
        rendered = BANNER.encode('utf-8') + b'\n'
    if incomplete:
        reason_status = status
        if remaining_packed and (not status or status.lower().startswith('static loader recovered;')):
            reason_status = 'remaining payload is still obfuscated'
        if not has_code and not removed and ok:
            reason_status = 'no recoverable source was observed'
        reason = failure_reason(reason_status, original, bootstrap_only=removed and not has_code)
        return rendered.rstrip() + b'\n\n' + (FOOTER + reason).encode('utf-8') + b'\n'
    return rendered
