"""Persistent, atomic rolling 24-hour job limits shared by both bot entrypoints."""
from __future__ import annotations

import os
import sqlite3
from contextlib import closing
from datetime import datetime, timedelta, timezone
from pathlib import Path

OWNER_ID = 209741563213905920
LIMIT = 3
WINDOW_SECONDS = 24 * 60 * 60
DEFAULT_DB = Path(__file__).resolve().parents[1] / "bot_tmp" / "daylimit.sqlite3"


def database_path() -> Path:
    return Path(os.environ.get("CATLOG_DAYLIMIT_DB", "").strip() or DEFAULT_DB).expanduser()


def _connect() -> sqlite3.Connection:
    path = database_path()
    path.parent.mkdir(parents=True, exist_ok=True)
    db = sqlite3.connect(str(path), timeout=10, isolation_level=None)
    try:
        db.execute("CREATE TABLE IF NOT EXISTS settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)")
        db.execute("CREATE TABLE IF NOT EXISTS usage (day TEXT NOT NULL, user_id TEXT NOT NULL, count INTEGER NOT NULL, PRIMARY KEY (day, user_id))")
        db.execute("CREATE TABLE IF NOT EXISTS usage_24h (user_id TEXT NOT NULL, timestamp REAL NOT NULL, count INTEGER NOT NULL)")
        db.execute("CREATE INDEX IF NOT EXISTS usage_24h_user_time ON usage_24h (user_id, timestamp)")
        return db
    except Exception:
        db.close()
        raise


def set_enabled(user_id: int, argument: str) -> str:
    """Authorize and change mode; invalid or unauthorized requests never mutate it."""
    if user_id != OWNER_ID:
        return "Only the bot owner can change the daily limit."
    mode = argument.strip().lower()
    if mode not in ("on", "off"):
        return "Usage: `.daylimit on` or `.daylimit off`."
    with closing(_connect()) as db:
        db.execute("INSERT INTO settings(key, value) VALUES('enabled', ?) ON CONFLICT(key) DO UPDATE SET value=excluded.value", (mode,))
    return f"Daily limit {mode}: " + ("3 jobs per user in any 24-hour period." if mode == "on" else "unlimited jobs.")


def _migrate_legacy_usage(db: sqlite3.Connection, instant: datetime) -> None:
    """Migrate the old date-only counts conservatively, once, within the lock.

    Exact job times were not stored. Counts for recent Madrid calendar dates
    might still be within 24 hours, so give them a temporary 24-hour lifetime
    from migration. This can block a user for longer, but cannot give extra jobs.
    """
    if db.execute("SELECT 1 FROM settings WHERE key='rolling_24h_migrated'").fetchone():
        return
    earliest = (instant.astimezone(timezone.utc).date() - timedelta(days=1)).isoformat()
    for user_id, count in db.execute(
        "SELECT user_id, SUM(count) FROM usage WHERE day >= ? GROUP BY user_id", (earliest,)
    ).fetchall():
        if count > 0:
            db.execute("INSERT INTO usage_24h(user_id, timestamp, count) VALUES(?, ?, ?)",
                       (user_id, instant.timestamp(), min(count, LIMIT)))
    db.execute("INSERT INTO settings(key, value) VALUES('rolling_24h_migrated', '1')")


def reserve(user_id: int, jobs: int = 1, *, now: datetime | None = None) -> bool:
    """Atomically reserve all jobs or none. Off-mode jobs are not counted.

    The window is rolling: each reservation expires 24 hours after admission,
    including attempts that later fail. No local time zone is needed.
    """
    if jobs < 1:
        raise ValueError("jobs must be positive")
    with closing(_connect()) as db:
        db.execute("BEGIN IMMEDIATE")
        instant = now if now is not None else datetime.now(timezone.utc)
        if instant.tzinfo is None or instant.utcoffset() is None:
            raise ValueError("now must be timezone-aware")
        _migrate_legacy_usage(db, instant)
        enabled = db.execute("SELECT value FROM settings WHERE key='enabled'").fetchone()
        if not enabled or enabled[0] == "off":
            db.execute("COMMIT")
            return True
        if enabled[0] != "on":
            raise sqlite3.DatabaseError("invalid daily limit setting")
        timestamp = instant.timestamp()
        cutoff = timestamp - WINDOW_SECONDS
        db.execute("DELETE FROM usage_24h WHERE timestamp <= ?", (cutoff,))
        used = db.execute("SELECT COALESCE(SUM(count), 0) FROM usage_24h WHERE user_id=? AND timestamp > ?", (str(user_id), cutoff)).fetchone()[0]
        if used + jobs > LIMIT:
            db.execute("COMMIT")
            return False
        db.execute("INSERT INTO usage_24h(user_id, timestamp, count) VALUES(?, ?, ?)", (str(user_id), timestamp, jobs))
        db.execute("COMMIT")
        return True


LIMIT_MESSAGE = "Daily limit reached: 3 jobs per user in 24 hours. Each job frees a slot 24 hours after it was accepted. If you sent multiple scripts, try fewer."
ERROR_MESSAGE = "Daily limit storage is unavailable; no job was started. Please contact the bot owner."
