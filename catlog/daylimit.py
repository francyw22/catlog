"""Persistent, atomic per-user daily job limits shared by both bot entrypoints."""
from __future__ import annotations

import os
import sqlite3
from contextlib import closing
from datetime import datetime, timezone
from pathlib import Path
from zoneinfo import ZoneInfo

OWNER_ID = 209741563213905920
LIMIT = 3
MADRID = ZoneInfo("Europe/Madrid")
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
    return f"Daily limit {mode}: " + ("3 jobs per user, resetting at midnight in Madrid." if mode == "on" else "unlimited jobs.")


def reserve(user_id: int, jobs: int = 1, *, now: datetime | None = None) -> bool:
    """Atomically reserve all jobs or none. Off-mode jobs are not counted.

    Reservations count attempts at admission, including later failures. The day
    is computed inside the write transaction, avoiding midnight lock races.
    """
    if jobs < 1:
        raise ValueError("jobs must be positive")
    with closing(_connect()) as db:
        db.execute("BEGIN IMMEDIATE")
        enabled = db.execute("SELECT value FROM settings WHERE key='enabled'").fetchone()
        if not enabled or enabled[0] == "off":
            db.execute("COMMIT")
            return True
        if enabled[0] != "on":
            raise sqlite3.DatabaseError("invalid daily limit setting")
        instant = now if now is not None else datetime.now(timezone.utc)
        if instant.tzinfo is None:
            raise ValueError("now must be timezone-aware")
        day = instant.astimezone(MADRID).date().isoformat()
        row = db.execute("SELECT count FROM usage WHERE day=? AND user_id=?", (day, str(user_id))).fetchone()
        used = row[0] if row else 0
        if used + jobs > LIMIT:
            db.execute("COMMIT")
            return False
        db.execute("INSERT INTO usage(day, user_id, count) VALUES(?, ?, ?) ON CONFLICT(day, user_id) DO UPDATE SET count=excluded.count", (day, str(user_id), used + jobs))
        db.execute("COMMIT")
        return True


LIMIT_MESSAGE = "Daily limit reached: 3 jobs per user. Resets at midnight in Madrid (Europe/Madrid). If you sent multiple scripts, try fewer."
ERROR_MESSAGE = "Daily limit storage is unavailable; no job was started. Please contact the bot owner."
