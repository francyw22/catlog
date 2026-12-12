"""Static LuaProtect loader recovery: literal URL extraction, no Lua evaluated.

A LuaProtect dispatcher is readable Lua that maps PlaceId/UniverseId tables to
literal ``https://cdn.luaprotect.dev/u/<script>/<slug>`` URLs. A LuaProtect
runner stub downloads ``api/runner-body/<hash>`` while declaring the expected
length and sha256 next to the URL. Both are extracted as *data* here:

* only bounded literal-string scans — nothing is compiled or run;
* the runner body must match its declared sha256, or it is refused;
* the terminal stage is usually a third-party VM (Centurion and friends);
  it is returned as an unrecovered payload, never claimed as source.
"""
from __future__ import annotations

import hashlib
import re

LP_U_URL = re.compile(rb'https://cdn\.luaprotect\.dev/u/[A-Za-z0-9_-]{4,64}/[A-Za-z0-9_-]{4,64}')
LP_DISPATCH_HINT = re.compile(rb'cdn\.luaprotect\.dev/u/')
LP_RUNNER_HINT = re.compile(rb'api/runner-body/')
LP_RUNNER_HASH = re.compile(
    rb'local\s+_h\s*,\s*_n\s*=\s*"([0-9a-f]{24})"\s*,\s*(\d{3,9})')
LP_RUNNER_SHA = re.compile(rb'local\s+_H\s*=\s*"([0-9a-f]{64})"')
LP_RUNNER_PREFIX = 'https://cdn.luaprotect.dev/api/runner-body/'

MAX_BRANCHES = 4
MAX_STAGE = 2 * 1024 * 1024


def dispatcher_urls(source: bytes) -> list[bytes]:
    """Literal per-game URLs from a LuaProtect dispatcher, de-duplicated."""
    if not isinstance(source, bytes) or b'\x00' in source or len(source) > MAX_STAGE:
        return []
    if not LP_DISPATCH_HINT.search(source):
        return []
    seen, ordered = set(), []
    for match in LP_U_URL.finditer(source):
        url = match.group(0)
        if url not in seen:
            seen.add(url)
            ordered.append(url)
    return ordered[:MAX_BRANCHES]


def runner_body_spec(source: bytes) -> dict | None:
    """{url, size, sha256} declared inside a LuaProtect runner stub, or None.

    The stub builds its download URL by concatenating a literal prefix with
    the ``_h`` hash variable; both halves are extracted as data.
    """
    if not isinstance(source, bytes) or b'\x00' in source or len(source) > MAX_STAGE:
        return None
    if not LP_RUNNER_HINT.search(source):
        return None
    hash_match = LP_RUNNER_HASH.search(source)
    sha_match = LP_RUNNER_SHA.search(source)
    if not hash_match or not sha_match:
        return None
    return {
        'url': LP_RUNNER_PREFIX + hash_match.group(1).decode('ascii'),
        'size': int(hash_match.group(2)),
        'sha256': sha_match.group(1).decode('ascii'),
    }


def slug_of(url: bytes | str) -> str:
    """A stable, harmless filename stem for one /u/ or runner-body URL."""
    text = url.decode('ascii') if isinstance(url, bytes) else url
    tail = text.rstrip('/').rsplit('/', 1)[-1]
    return re.sub(r'[^A-Za-z0-9._-]+', '_', tail)[:48] or 'stage'


def verify_runner_body(spec: dict, body: bytes) -> bool:
    """The declared length and sha256 must both hold, or the body is refused."""
    if not isinstance(body, bytes) or not body:
        return False
    if spec.get('size') is not None and len(body) != spec['size']:
        return False
    expected = spec.get('sha256')
    if isinstance(expected, str) and len(expected) == 64:
        digest = hashlib.sha256(body).hexdigest()
        return digest == expected.lower()
    return False
