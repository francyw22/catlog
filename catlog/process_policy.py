"""Child process policy shared by both Discord entrypoints and the CLI."""


import os


def child_environment(timeout, *, stellar_post=None, lute_bin=None):
    env = {
        "PATH": os.environ.get("PATH", "/usr/bin:/bin"),
        "LUNE_LUAU_JIT": "0",
         
         
        "TOKIO_WORKER_THREADS": "1",
        "RAYON_NUM_THREADS": "1",
        "CATMIO_ENGINE_TIMEOUT": str(max(1, int(timeout) - 3)),
        "CATLOG_HTTP": "on" if os.environ.get("CATLOG_HTTP") == "on" else "off",
    }
    enabled = (
        os.environ.get("CATMIO_STELLAR_POST") == "1"
        if stellar_post is None
        else bool(stellar_post)
    )
    repeat = os.environ.get("CATMIO_REPEAT_LIMIT", "")
    if repeat.isascii() and repeat.isdigit() and 1 <= int(repeat) <= 100000:
        env["CATMIO_REPEAT_LIMIT"] = repeat
    place = os.environ.get("CATMIO_PLACEID", "")
    if place.isascii() and place.isdigit() and 1 <= int(place) <= 10**15:
        env["CATMIO_PLACEID"] = place
    for key, cap in (("CATMIO_EXECUTOR", 32), ("CATMIO_EXECUTOR_VERSION", 32)):
        value = os.environ.get(key, "")
        if value and len(value) <= cap and all(ch.isalnum() or ch in "-_. " for ch in value):
            env[key] = value
    if enabled:
        env["CATMIO_STELLAR_POST"] = "1"
    if lute_bin:
        env["HOOKOP_BIN"] = str(lute_bin)
    for key in ('CATLOG_FETCH', 'CATLOG_FETCH_ALLOW', 'CATLOG_FETCH_BLOCK'):
        if key in os.environ:
            env[key] = os.environ[key]
    if os.environ.get("LD_LIBRARY_PATH"):
        env["LD_LIBRARY_PATH"] = os.environ["LD_LIBRARY_PATH"]
    return env


def validate_engine_args(args):
    """Only non-path scalar engine settings may cross a worker boundary."""
    import re

    allowed = {
        "debug",
        "prod",
        "hookOp",
        "explore_funcs",
        "minifier",
        "inf_loops",
        "discord",
        "constants",
        "type_annotations",
        "while_limit",
    }
    result = []
    for arg in args:
        key, separator, value = str(arg).partition("=")
        if key not in allowed or (
            separator and not re.fullmatch(r"(?:true|false|[0-9]{1,9})", value)
        ):
            raise ValueError("unsupported engine setting")
        result.append(str(arg))
    return result
