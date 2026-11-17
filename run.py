#!/usr/bin/env python3
"""Start the CatLog bot.

    python run.py

Configuration comes from the environment (see .env.example). Nothing is read
from the command line, so a shell history never contains a secret.
"""
from __future__ import annotations

import asyncio
import logging
import os
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

from bot.config import Config          # noqa: E402
from bot import main as botmain        # noqa: E402


def load_dotenv() -> None:
    """Minimal .env reader: KEY=VALUE, no expansion, no code execution."""
    path = HERE / ".env"
    if not path.is_file():
        return
    for raw in path.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, _, value = line.partition("=")
        key, value = key.strip(), value.strip().strip('"').strip("'")
        os.environ.setdefault(key, value)


def main() -> None:
    load_dotenv()
    cfg = Config.from_env()
    logging.basicConfig(
        level=getattr(logging, cfg.log_level, logging.INFO),
        format="%(asctime)s %(levelname)s %(name)s: %(message)s")
    try:
        asyncio.run(botmain.start(cfg))
    except KeyboardInterrupt:
        print("stopped")


if __name__ == "__main__":
    main()
