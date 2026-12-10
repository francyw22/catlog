"""Child process policy shared by both Discord entrypoints and the CLI."""

import os


def child_environment(timeout, *, stellar_post=None, lute_bin=None):
    env = {
        "PATH": os.environ.get("PATH", "/usr/bin:/bin"),
        "LUNE_LUAU_JIT": "0",
        # Hosting containers may expose the host CPU count but have a small
        # thread/process budget. Tokio's default pool can then fail at startup.
        # Set these in the allowlisted CHILD environment, not just the bot env.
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
