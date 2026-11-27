"""Best-effort exact filename policy, not filesystem isolation."""
from urllib.parse import unquote, urlsplit

PROTECTED_NAMES = frozenset({'.env', '.main.luau'})


def protected_name(name: str) -> bool:
    parts = unquote(name).replace('\\', '/').split('/')
    return any(part.lower() in PROTECTED_NAMES for part in parts)


def protected_url(url: str) -> bool:
    try:
        return protected_name(urlsplit(url).path)
    except ValueError:
        return True
