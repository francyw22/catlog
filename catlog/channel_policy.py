"""Parse explicit Discord channel allowlists without changing message content."""
from __future__ import annotations


def channel_ids(single: str = "", multiple: str = "") -> frozenset[int]:
    """Combine legacy CHANNEL_ID and comma-separated CHANNEL_IDS.

    An empty value or legacy zero means no configured channel. Invalid entries
    fail closed rather than accidentally allowing every channel.
    """
    result = set()
    for name, raw in (("CHANNEL_ID", single), ("CHANNEL_IDS", multiple)):
        if raw.strip() and not any(part.strip() for part in raw.split(",")):
            raise ValueError(f"{name} must contain numeric Discord channel IDs separated by commas")
        for part in raw.split(","):
            value = part.strip()
            if not value:
                continue
            if not value.isascii() or not value.isdecimal() or len(value) > 20:
                raise ValueError(f"{name} must contain numeric Discord channel IDs separated by commas")
            number = int(value)
            if number == 0 and name == "CHANNEL_ID":
                continue
            if number <= 0:
                raise ValueError(f"{name} must contain positive Discord channel IDs")
            result.add(number)
    return frozenset(result)
