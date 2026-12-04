"""CatLog configuration, loaded once from the environment.

Nothing here comes from user input: every value is a constant or an env var
read at boot. The bot refuses to start when a required value is missing or
malformed rather than running half-configured.
"""
from __future__ import annotations

import os
from dataclasses import dataclass, field
from catlog.channel_policy import channel_ids


def _int(name: str, default: int, low: int = 1, high: int = 10 ** 6) -> int:
    raw = os.environ.get(name, "").strip()
    if not raw:
        return default
    try:
        value = int(raw)
    except ValueError:
        raise SystemExit(f"{name} must be an integer, got {raw!r}")
    if not low <= value <= high:
        raise SystemExit(f"{name} must be between {low} and {high}, got {value}")
    return value


_MIB = 1024 * 1024


def _csv(name: str) -> tuple[str, ...]:
    raw = os.environ.get(name, "")
    return tuple(p.strip() for p in raw.split(",") if p.strip())


def _ids(name: str, default: tuple[int, ...] = ()) -> frozenset[int]:
    """Discord user ids from a comma-separated env var, plus a fixed default set.

    Invalid entries are skipped rather than fatal: a typo in an env var must
    not take the whole bot down.
    """
    raw = os.environ.get(name, "")
    ids = set(default)
    for part in raw.split(","):
        part = part.strip()
        if not part:
            continue
        try:
            ids.add(int(part))
        except ValueError:
            raise SystemExit(f"{name} entries must be Discord user ids, got {part!r}")
    return frozenset(ids)


@dataclass(frozen=True)
class Config:
    token: str
    guild_id: int | None
    support_server: str
    website: str
    source_repo: str
    docs_url: str
    max_input_bytes: int
    max_output_bytes: int
    job_timeout: int
    concurrency: int
    cooldown_seconds: int
    log_level: str
    extra_links: tuple[str, ...] = field(default_factory=tuple)
    # Users listed here skip the cooldown and the one-job-at-a-time guard
    # (they still share the global concurrency cap). Read from
    # BOT_NO_RATELIMIT (comma-separated Discord user ids); the repository
    # owner is always included so the bot can never lock them out of it.
    no_ratelimit_ids: frozenset[int] = field(default_factory=frozenset)
    channel_ids: frozenset[int] = field(default_factory=frozenset)

    @classmethod
    def from_env(cls) -> "Config":
        token = os.environ.get("DISCORD_TOKEN", "").strip()
        if not token:
            raise SystemExit(
                "DISCORD_TOKEN is not set. Put it in .env (see .env.example) or the environment."
            )
        guild = os.environ.get("GUILD_ID", "").strip()
        try:
            allowed_channels = channel_ids(os.environ.get("CHANNEL_ID", ""),
                                           os.environ.get("CHANNEL_IDS", ""))
        except ValueError as exc:
            raise SystemExit(str(exc)) from exc
        return cls(
            token=token,
            guild_id=_int("GUILD_ID", 0, 0, 10 ** 20) or None if guild else None,
            support_server=os.environ.get("SUPPORT_SERVER", "").strip() or "https://discord.gg/2aDSEyhcq",
            website=os.environ.get("WEBSITE", "").strip(),
            source_repo=os.environ.get("SOURCE_REPO", "").strip(),
            docs_url=os.environ.get("DOCS_URL", "").strip(),
            # Byte limits accept MiB-scale values (Discord attachments are up to
            # 25 MB); each has its own range so the defaults themselves validate.
            max_input_bytes=_int("MAX_INPUT_BYTES", 4 * _MIB, 1024, 64 * _MIB),
            max_output_bytes=_int("MAX_OUTPUT_BYTES", 8 * _MIB, 1024, 64 * _MIB),
            job_timeout=_int("JOB_TIMEOUT", 180, 10, 1800),
            concurrency=_int("CONCURRENCY", 2, 1, 16),
            cooldown_seconds=_int("COOLDOWN_SECONDS", 20, 0, 3600),
            log_level=os.environ.get("LOG_LEVEL", "INFO").upper(),
            extra_links=_csv("EXTRA_LINKS"),
            no_ratelimit_ids=_ids("BOT_NO_RATELIMIT", default=(209741563213905920,)),
            channel_ids=allowed_channels,
        )

    def links(self) -> dict[str, str]:
        """Every public link the bot may show. Empty values are dropped."""
        named = {
            "Support server": self.support_server,
            "Website": self.website,
            "Source code": self.source_repo,
            "Documentation": self.docs_url,
        }
        named.update({f"Link {i}": url for i, url in enumerate(self.extra_links, 1)})
        return {label: url for label, url in named.items() if url}
