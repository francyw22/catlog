"""Hash-locked recoveries of audited specimens, NOT generic VM devirtualizers.

No Lua is evaluated here and no URL is fetched. An unknown/modified specimen
returns None, preserving the normal backends and their incomplete statuses.
Payload reconstruction does not reproduce wrapper integrity/debugging checks,
original variable names, comments, or byte-for-byte original source.
"""
from dataclasses import dataclass
import hashlib
from pathlib import Path

MAX_SOURCE = 4 * 1024 * 1024
PAYLOADS = Path(__file__).with_name('payloads')


@dataclass(frozen=True)
class Profile:
    name: str
    inputs: frozenset[str]
    filename: str
    output_sha256: str
    program_reconstructed: bool
    prototypes: int = 0
    instructions: int = 0
    partial_status: str = ''
    scope: str = ''
    vm_remaining: bool | None = None
    recovered_strings: int = 0


PROFILES = (
    Profile('MoonVeil audited sample', frozenset({
        'f66618f72a9cf1ee030d0aa6da3691cb550e9337714c3c1cf3fd480b6ec1c350',
    }), 'moonveil-sample.lua',
        '326e0e063f1df9dae40ae9521c2dcb5e889ef48d3ee2890c562f77b37a6b666f', True, 7, 116),
    Profile('HoneyLUA audited sample', frozenset({
        '7b71eef699f04fb8619145c0b3f569e74e2ef4f6a27180643c0eb0d9e2117ea2',
        '3d765d9b3195df024af949a4f5564541a50eec20be58716034c54348604a8efb',
        'e217b5ac4c9d809ca4ddf4c3f0302d7c8828d8a109d3c9f39a8ac93f000fac77',
        'c050af75ce206c39dbac034c7f9378eb410fe3560ff51ccf5fa229af39c4f17c',
    }), 'honeylua-sample.lua',
        '52f1e61dd0fe0da11cdd9d81e3c510c8bf6624feb51cf766a6777b9078151e4e', True, 4, 106),
    Profile('ObfuscatorNL audited dispatcher', frozenset({
        'ae79bb1fc49bc81775cbe26a57d67a6eaf21fbfb17f5db8e5cd60dd97b4cb288',
        'e44d4c5be354e2992464f175174744a1ff3afccc0dabc47d9fd4c1dcb231247b',
    }), 'brnl-dispatcher.lua',
        'e44d4c5be354e2992464f175174744a1ff3afccc0dabc47d9fd4c1dcb231247b', False),
    Profile('Helio Dueling Grounds audited string-layer sample', frozenset({
        '18dc9b4a0c4c69c4eda1642a29ab976d2ea609d7edb6e1e881342f2377ae93db',
    }), 'helio-dueling-grounds.lua',
        'f0eaba33475521486e539a2859813f23b43f80258065558cffb8a103bc892fb0', False,
        partial_status='static source recovered; audited Helio string layers reconstructed; runtime behavior and final payload completeness were not verified',
        scope='audited source string-layer reconstruction; startup and access logic retained; not original names or generic family support',
        vm_remaining=False, recovered_strings=3191),
)


@dataclass(frozen=True)
class Recovery:
    output: bytes
    status: str
    metadata: dict

    @property
    def ok(self):
        return self.metadata['program_reconstructed']


def known_input(source: bytes) -> bool:
    """Cheap gate only; recover_exact still authenticates the installed output."""
    if not isinstance(source, bytes) or not 0 < len(source) <= MAX_SOURCE:
        return False
    digest = hashlib.sha256(source).hexdigest()
    return any(digest in p.inputs for p in PROFILES)


def recover_exact(source: bytes, *, max_output=8 * 1024 * 1024) -> Recovery | None:
    """Return an authenticated audited result only for an exact byte match."""
    if not isinstance(source, bytes) or not 0 < len(source) <= MAX_SOURCE:
        return None
    digest = hashlib.sha256(source).hexdigest()
    profile = next((p for p in PROFILES if digest in p.inputs), None)
    if profile is None:
        return None
    path = PAYLOADS / profile.filename
    if path.is_symlink() or not path.is_file():
        raise ValueError('audited recovery artifact missing or unsafe')
    if not 0 < path.stat().st_size <= max_output:
        raise ValueError('audited recovery exceeds output budget')
    output = path.read_bytes()
    if len(output) > max_output or hashlib.sha256(output).hexdigest() != profile.output_sha256:
        raise ValueError('audited recovery artifact hash mismatch')
    complete = profile.program_reconstructed
    status = ('finished: audited payload reconstruction; ' + profile.name
              if complete else
              profile.partial_status or 'static loader recovered; audited BRNL dispatcher only; final game payload not recovered')
    return Recovery(output, status, {
        'schema': 1, 'profile': profile.name, 'input_sha256': digest,
        'output_sha256': profile.output_sha256, 'payload_executed': False,
        'generic_vm_backend': False, 'exact_specimen_match': True,
        'program_reconstructed': complete, 'vm_remaining': not complete if profile.vm_remaining is None else profile.vm_remaining,
        'complete_original_text': False, 'wrapper_error_equivalence': False,
        'live_roblox_verified': False, 'prototypes': profile.prototypes,
        'instructions': profile.instructions,
        'scope': profile.scope or ('audited payload only' if complete else 'dispatcher only; child payloads not retrieved'),
        'recovered_string_references': profile.recovered_strings,
        'authorization_checks_bypassed': False,
        'public_loader_url': ('https://cdn.luaprotect.dev/p/8926cb/brnl'
                              if digest == 'ae79bb1fc49bc81775cbe26a57d67a6eaf21fbfb17f5db8e5cd60dd97b4cb288' else ''),
    })


def recover_source(source: bytes, *, max_output=8 * 1024 * 1024) -> Recovery | None:
    """Exact profiles, then bounded whole-chunk literal-loader extraction.

    Literal loader inputs are recovered as data, not executed and not claimed
    equivalent to a possibly replaced load/loadstring global.
    """
    exact = recover_exact(source, max_output=max_output)
    if exact is not None:
        return exact
    if not isinstance(source, bytes) or not 0 < len(source) <= MAX_SOURCE:
        return None
    stripped = source.lstrip(b'\xef\xbb\xbf \t\r\n')
    if not stripped.startswith((b'loadstring', b'load(', b'load ', b'return', b'assert')):
        return None
    from catlog.generic.backend import looks_like_source
    from catlog.static_loaders import literal_loader
    from catlog.generic.lexer import tokenize
    current = source
    depth = 0
    for _ in range(4):
        try:
            tokens = tokenize(current.decode('utf-8-sig'))
            blob = literal_loader(tokens)
        except (ValueError, UnicodeError, RecursionError):
            break
        if blob is None or not looks_like_source(blob) or blob == current:
            break
        depth += 1
        current = blob
        exact = recover_exact(current, max_output=max_output)
        if exact is not None:
            metadata = dict(exact.metadata)
            metadata.update(outer_input_sha256=hashlib.sha256(source).hexdigest(),
                            literal_loader_depth=depth, outer_wrapper_equivalence=False)
            return Recovery(exact.output, exact.status, metadata)
    if depth == 0:
        return None
    if len(current) > max_output:
        raise ValueError('literal loader input exceeds output budget')
    return Recovery(current,
        'static loader recovered; literal loader input only; execution and whole-program equivalence unverified', {
            'schema': 1, 'input_sha256': hashlib.sha256(source).hexdigest(),
            'output_sha256': hashlib.sha256(current).hexdigest(),
            'payload_executed': False, 'generic_vm_backend': False,
            'exact_specimen_match': False, 'program_reconstructed': False,
            'complete_original_text': False, 'wrapper_error_equivalence': False,
            'live_roblox_verified': False, 'literal_loader_depth': depth,
            'scope': 'literal loader input; no source VM devirtualized',
        })


def can_recover_without_runtime(source: bytes) -> bool:
    """Preflight gate only; the runner still validates every byte and limit."""
    if known_input(source):
        return True
    if not isinstance(source, bytes) or not 0 < len(source) <= MAX_SOURCE:
        return False
    stripped = source.lstrip(b'\xef\xbb\xbf \t\r\n')
    if not stripped.startswith((b'loadstring', b'load(', b'load ', b'return', b'assert')):
        return False
    try:
        from catlog.generic.lexer import tokenize
        from catlog.static_loaders import http_loader, literal_loader
        tokens = tokenize(source.decode('utf-8-sig'))
        return http_loader(tokens) is not None or literal_loader(tokens) is not None
    except (ValueError, UnicodeError, RecursionError):
        return False
