"""Shared engine selection. Recognized Orvyn must never fall into the tracer."""

import re


def detect(source: str) -> str:
    head = source[:20000]
    if re.search(r"(?im)^\s*--[^\n]*\borvyn\b", head) or (
        "65521" in head
        and "4294967296" in head
        and "h[110]" in head
        and "h[105]" in head
    ):
        return "orvyn"
    wrapper = re.search(r"return\s*\(\s*function\s*\(\s*\.\.\.\s*\)", head, re.I)
    if wrapper and wrapper.start() <= 2000:
        score = 1
        score += bool(re.search(r'local\s+\w+\s*=\s*\{\s*["\'`\\]', head, re.I))
        score += 2 * bool(
            re.search(r"for\s+\w+\s*,\s*\w+\s+in\s+ipairs\s*\(\s*\{\s*\{", head, re.I)
        )
        score += 2 * bool(re.search(r"_WATERMARK\s*=", head, re.I))
        if score >= 2:
            return "prom"
    return "envlog"
