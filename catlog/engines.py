"""Shared engine selection. Recognized Orvyn must never fall into the tracer."""

import re


def detect(source: str) -> str:
    head = source[:20000]
    # our own .obf output first: a verified marker/skeleton routes it to the
    # tracer, where the loader executes stage by stage and the exact static
    # unpack in the runner hook is the byte-exact recovery of record
    from catlog.obfuscator import looks_like_catmio_obf
    if looks_like_catmio_obf(source.encode('utf-8', 'replace')[:65536]):
        return 'envlog'
    if (re.search(r"(?i)^\s*\(\s*\[\[File protected by Voltfuscator\s+v8\.1", head)
            or re.search(r"function\s*\(\s*v\s*\)\s*__voltfuscator_[A-Za-z0-9_]+\s*=", head[:2000])):
        return 'volt'
    if re.search(r"(?im)^\s*--[^\n]*\borvyn\b", head) or (
        "65521" in head
        and "4294967296" in head
        and "h[110]" in head
        and "h[105]" in head
    ):
        return "orvyn"
     
    if (all(str(v) in source for v in (1634760805, 857760878, 2036477234, 1797285236))
            and 'b64dec' in source and '69621' in source and '2246822519' in source):
        return 'generic'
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
