"""Nothing the bot publishes may describe the host it runs on.

The rule is blunt on purpose: a Discord user gets a result, a status word and a
fixed sentence. No absolute paths, no tracebacks, no errno, no mention of the
files or the variables that configure the deployment.

    python tests/test_leaks.py
"""
from __future__ import annotations

import asyncio
import re
import sys
import unittest
from pathlib import Path
from types import SimpleNamespace

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT / "catlog"))

# paths, tracebacks, errno, and the names of the things that live on the host
FORBIDDEN = re.compile(
    r"(/home/|/usr/|/tmp/|/root/|/etc/|Traceback|File \"|<module>|"
    r"ENVLOG|environment logger|envlog|"
    r"SUPPORT_SERVER|WEBSITE|SOURCE_REPO|DOCS_URL|"
    r"LUAU_BIN|\.env\b|binpath|harness\.py|deob\.py)", re.I)


def collect_strings(embed) -> str:
    """Every piece of text a user would actually read in an embed."""
    parts = [embed.title or "", embed.description or "", embed.footer.text if embed.footer else ""]
    for field in embed.fields:
        parts += [field.name or "", field.value or ""]
    return "\n".join(parts)


def fresh_bot():
    from bot import main as botmain
    from bot.config import Config
    bot = botmain.CatLogBot(Config.from_env())
    botmain.register(bot)
    return bot


class FakeCtx:
    def __init__(self, filename="x.lua", data=b'print("hi")', content=".l") -> None:
        async def read() -> bytes:
            return data

        self.message = SimpleNamespace(
            content=content, attachments=[], reference=None)
        if filename:
            self.message.attachments.append(
                SimpleNamespace(filename=filename, size=len(data), read=read))
        self.author = SimpleNamespace(id=1)
        self.replies: list[dict] = []

    async def reply(self, **kwargs):
        self.replies.append(kwargs)
        return SimpleNamespace(edit=self._edit)

    async def _edit(self, **kwargs):
        self.replies.append(kwargs)

    async def send(self, **kwargs):
        self.replies.append(kwargs)


def run_cmd(bot, name, ctx):
    asyncio.run(bot.get_command(name).callback(ctx))


def check_ctx(ctx, label: str) -> None:
    for reply in ctx.replies:
        embed = reply.get("embed")
        if embed is None:
            continue
        text = collect_strings(embed)
        hit = FORBIDDEN.search(text)
        if hit:
            raise AssertionError(f"{label}: leaks {hit.group(0)!r} in:\n{text}")
        if "family" in text.lower():
            raise AssertionError(f"{label}: says 'family' instead of 'obfuscator'")


class TextsAreClean(unittest.TestCase):
    def test_help_pages_leak_nothing(self) -> None:
        from bot import views
        view = views.HelpView(prefix_hint=".", links={"Support server": "https://example.test"})
        for page in (0, 1):
            view.page = page
            check_ctx(SimpleNamespace(replies=[{"embed": view.page_embed()}]), f"help p{page}")

    def test_support_and_ticket_leak_nothing(self) -> None:
        from bot import views
        embed = views.support_embed({"Support server": "https://example.test"})
        check_ctx(SimpleNamespace(replies=[{"embed": embed}]), "support")

    def test_links_command_is_just_links(self) -> None:
        bot = fresh_bot()
        ctx = FakeCtx()
        run_cmd(bot, "links", ctx)
        check_ctx(ctx, "links")

    def test_result_embed_does_not_explain_the_method(self) -> None:
        """No 'this is not the original source' hints in the reply."""
        bot = fresh_bot()
        ctx = FakeCtx()
        run_cmd(bot, "l", ctx)
        text = "\n".join(collect_strings(r["embed"]) for r in ctx.replies if "embed" in r)
        for phrase in ("not the original source", "paths that executed",
                       "no comments** apart from the banner", "run trace"):
            self.assertTrue(phrase not in text.lower(), f"still revealing: {phrase!r}")
        check_ctx(ctx, "l")

    def test_no_attachment_reply_is_clean(self) -> None:
        bot = fresh_bot()
        ctx = FakeCtx(filename="", content=".l")
        run_cmd(bot, "l", ctx)
        check_ctx(ctx, "no attachment")

    def test_detect_says_obfuscator(self) -> None:
        bot = fresh_bot()
        ctx = FakeCtx(data=b'--[[ v1.0.0 https://wearedevs.net/obfuscator ]] return(function(...) end)()')
        run_cmd(bot, "detect", ctx)
        embed = ctx.replies[0]["embed"]
        self.assertEqual([f.name for f in embed.fields][:2], ["Obfuscator", "Confidence"])
        check_ctx(ctx, "detect")


class StatusIsClean(unittest.TestCase):
    def test_status_redaction(self) -> None:
        from bot.runner import redact
        dirty = [
            "Traceback (most recent call last):",
            '  File "/home/userland/catlog/catlog/bin/luau", line 3, in <module>',
            "FileNotFoundError: [Errno 2] No such file or directory: '/home/userland/catlog/catlog/bin/luau'",
            "PermissionError: [Errno 13] Permission denied: '/home/x'",
            "/usr/lib/python3.10/subprocess.py",
        ]
        for line in dirty:
            self.assertTrue(redact(line) == "", f"published a host detail: {line!r}")
        self.assertEqual(redact("[*] finished"), "finished")
        self.assertTrue(redact("script error: attempt to index nil") == "script error: attempt to index nil")

    def test_a_missing_binary_is_reported_without_paths(self) -> None:
        """The exact failure from the user's log, without any path in the answer."""
        import os
        import binpath
        from bot.runner import engine_problem
        saved_bin, saved_local = binpath.BIN, binpath.LOCAL
        saved_env = os.environ.get("LUAU_BIN")
        binpath.BIN = binpath.LOCAL = "/nonexistent-catlog-bin"
        os.environ["LUAU_BIN"] = "/nonexistent-catlog-bin"
        try:
            problem = engine_problem()
        finally:
            binpath.BIN, binpath.LOCAL = saved_bin, saved_local
            if saved_env is None:
                os.environ.pop("LUAU_BIN", None)
            else:
                os.environ["LUAU_BIN"] = saved_env
        self.assertTrue(problem, "a missing binary must be reported")
        self.assertNotIn("/nonexistent", problem)
        self.assertFalse(FORBIDDEN.search(problem), problem)

    def test_log_lines_have_no_absolute_paths(self) -> None:
        from bot.runner import _redact_for_log
        line = "FileNotFoundError: [Errno 2] No such file or directory: '/home/userland/catlog/bin/luau'"
        cleaned = _redact_for_log(line)
        self.assertTrue("/home/userland" not in cleaned, cleaned)
        self.assertTrue("<path>" in cleaned, cleaned)


class EngineOutputIsClean(unittest.TestCase):
    def test_result_header_is_short_and_nameless(self) -> None:
        """The engine's own header must not describe the harness or the host."""
        from bot.runner import engine_available, run_job
        if not engine_available():
            self.skipTest("no luau built for this host (scripts/build_luau.sh)")
        result = asyncio.run(run_job(b'local x = 1 print(x)', timeout=90))
        self.assertTrue(result.ok, result.status)
        text = (result.output or b"").decode()
        for phrase in ("environment logger", "ENVLOG", "catlog.luau", "harness"):
            self.assertTrue(phrase not in text, f"engine header still mentions {phrase!r}")
        from catlog.redact import clean_output
        shown = clean_output(text)
        self.assertEqual(shown.splitlines()[0], "-- Logged with Catmio | https://discord.gg/2aDSEyhcq")


if __name__ == "__main__":
    unittest.main(verbosity=2)
