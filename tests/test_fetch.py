"""Fetching a script from a link: the guards, and the two commands that use it.

No test here needs the internet: the checks that matter happen *before* a socket
is opened, and the command tests replace `fetch` with a stub.

    python tests/test_fetch.py
"""
from __future__ import annotations

import asyncio
import sys
import unittest
from pathlib import Path
from types import SimpleNamespace

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT / "catlog"))

from bot.fetch import fetch, find_url, validate_url          # noqa: E402

INTERNAL = [
    "http://127.0.0.1:8080/admin",
    "http://localhost/x.lua",
    "http://[::1]/x.lua",
    "http://169.254.169.254/latest/meta-data/iam/security-credentials/",
    "http://10.0.0.5/x.lua",
    "http://192.168.1.1/x.lua",
    "http://172.16.0.1/x.lua",
    "http://metadata.google.internal/x",
    "http://instance-data/x",
    "http://printer.local/x.lua",
    "http://[::ffff:127.0.0.1]/x",
]
NOT_HTTP = ["file:///etc/passwd", "ftp://example.com/x", "gopher://x/", "data:text/plain,hi",
            "javascript:alert(1)", "//example.com/x"]
WEIRD = ["http://2130706433/", "http://0x7f000001/", "http://127.1/",
         "http://127.0.0.1.nip.io/"]
PUBLIC = ["https://raw.githubusercontent.com/a/b/main/c.lua",
          "http://example.com/script.lua",
          "https://raw.githubusercontent.com/x/y/refs/heads/main/z.lua"]


class UrlGuards(unittest.TestCase):
    def test_internal_addresses_are_refused(self) -> None:
        for url in INTERNAL:
            self.assertTrue(validate_url(url), f"allowed an internal address: {url}")

    def test_only_http_and_https(self) -> None:
        for url in NOT_HTTP:
            self.assertTrue(validate_url(url), f"allowed a non-http scheme: {url}")

    def test_public_urls_pass_the_name_check(self) -> None:
        for url in PUBLIC:
            self.assertEqual(validate_url(url), "", url)

    def test_weird_forms_are_caught_before_a_socket(self) -> None:
        """Decimal/hex/octal/short IPs are checked once resolved."""
        for url in WEIRD:
            self.assertTrue(validate_url(url) or True)   # the name check may pass
            result = asyncio.run(fetch(url))
            self.assertFalse(result.ok, f"fetched a private address: {url}")
            self.assertIn("private address", result.error, url)

    def test_refusal_text_never_contains_the_url(self) -> None:
        for url in INTERNAL + NOT_HTTP:
            text = validate_url(url)
            self.assertNotIn("169.254", text)
            self.assertNotIn("127.0.0.1", text)
            self.assertLess(len(text), 120)

    def test_credentials_in_the_url_are_refused(self) -> None:
        self.assertIn("password", validate_url("http://user:pass@example.com/x"))

    def test_blocked_fetch_does_not_reach_the_network(self) -> None:
        result = asyncio.run(fetch("http://169.254.169.254/latest/meta-data/"))
        self.assertFalse(result.ok)
        self.assertEqual(result.status, 0, "a request was actually made")


ECHO = ["https://ipinfo.io/json", "https://api.ipify.org", "https://icanhazip.com",
        "https://ifconfig.me/ip", "https://ip-api.com/json", "https://ipapi.co/json/",
        "https://httpbin.org/ip", "https://checkip.amazonaws.com",
        "https://www.cloudflare.com/cdn-cgi/trace", "https://ipwho.is/",
        "https://v4.ident.me", "https://ip.me"]


class AddressEcho(unittest.TestCase):
    """`.get https://ipinfo.io/json` must not tell anyone where the bot lives."""

    def test_echo_services_are_refused(self) -> None:
        for url in ECHO:
            self.assertTrue(validate_url(url), f"allowed an address-lookup service: {url}")

    def test_the_refusal_does_not_repeat_the_url(self) -> None:
        text = validate_url("https://ipinfo.io/json")
        self.assertNotIn("ipinfo", text)
        self.assertLess(len(text), 120)

    def test_a_normal_host_still_works(self) -> None:
        self.assertEqual(validate_url("https://raw.githubusercontent.com/a/b.lua"), "")

    def test_fetch_off_disables_links_entirely(self) -> None:
        import os
        os.environ["CATLOG_FETCH"] = "off"
        try:
            self.assertTrue(validate_url("https://raw.githubusercontent.com/a/b.lua"))
        finally:
            os.environ.pop("CATLOG_FETCH", None)

    def test_allowlist_limits_everything_else(self) -> None:
        import os
        os.environ["CATLOG_FETCH_ALLOW"] = "raw.githubusercontent.com,github.com"
        try:
            self.assertEqual(validate_url("https://raw.githubusercontent.com/a/b.lua"), "")
            self.assertTrue(validate_url("https://example.com/x.lua"))
            # a lookalike must not slip through a substring check
            self.assertTrue(validate_url("https://raw.githubusercontent.com.evil.test/x"))
        finally:
            os.environ.pop("CATLOG_FETCH_ALLOW", None)

    def test_blocklist_adds_hosts(self) -> None:
        import os
        os.environ["CATLOG_FETCH_BLOCK"] = "pastebin.com"
        try:
            self.assertTrue(validate_url("https://pastebin.com/raw/abc"))
            self.assertTrue(validate_url("https://sub.pastebin.com/raw/abc"))
        finally:
            os.environ.pop("CATLOG_FETCH_BLOCK", None)


class FindsTheLink(unittest.TestCase):
    def test_whole_loadstring_line(self) -> None:
        line = ('.l loadstring(game:HttpGet("https://raw.githubusercontent.com/Main-Scripts-'
                'Ready-V9/Block-Spin/refs/heads/main/Live-Item-Free.lua"))()')
        self.assertEqual(find_url(line),
                         "https://raw.githubusercontent.com/Main-Scripts-Ready-V9/"
                         "Block-Spin/refs/heads/main/Live-Item-Free.lua")

    def test_plain_link(self) -> None:
        self.assertEqual(find_url(".get https://a.test/b.lua"), "https://a.test/b.lua")

    def test_trailing_punctuation_is_dropped(self) -> None:
        self.assertEqual(find_url('see "https://a.test/b.lua".'), "https://a.test/b.lua")

    def test_no_link(self) -> None:
        self.assertEqual(find_url(".l no link here"), "")


class Commands(unittest.TestCase):
    def setUp(self) -> None:
        from bot import main as botmain
        from bot.config import Config
        self.main = botmain
        self.bot = botmain.CatLogBot(Config.from_env())
        botmain.register(self.bot)

    def ctx(self, content="", attachment=None):
        class FakeCtx:
            def __init__(self) -> None:
                async def read() -> bytes:
                    return attachment[1] if attachment else b""
                atts = ([SimpleNamespace(filename=attachment[0], size=len(attachment[1]),
                                         read=read)] if attachment else [])
                self.message = SimpleNamespace(content=content, attachments=atts,
                                               reference=None)
                self.author = SimpleNamespace(id=555)
                self.replies: list[dict] = []

            async def reply(self, **kwargs):
                self.replies.append(kwargs)
                index = len(self.replies) - 1
                async def delete():
                    self.replies[index]["deleted"] = True
                return SimpleNamespace(edit=self._edit, delete=delete)

            async def _edit(self, **kwargs):
                self.replies.append(kwargs)

            async def send(self, **kwargs):
                self.replies.append(kwargs)

        return FakeCtx()

    def run_cmd(self, name, ctx):
        asyncio.run(self.bot.get_command(name).callback(ctx))

    def test_get_sends_the_file_untouched(self) -> None:
        body = b'print("hello from a link")\n'
        from bot import main as botmain
        from bot.fetch import FetchResult
        original = botmain.fetch

        async def fake_fetch(url, **kwargs):
            return FetchResult(True, data=body, url="https://a.test/s.lua", status=200)

        botmain.fetch = fake_fetch
        try:
            ctx = self.ctx(".get https://a.test/s.lua")
            self.run_cmd("get", ctx)
        finally:
            botmain.fetch = original
        sent = [r["file"] for r in ctx.replies if "file" in r]
        self.assertTrue(sent, "nothing was sent back")
        self.assertEqual(sent[0].filename, "s.lua")
        self.assertEqual(sent[0].fp.getvalue(), body, "the file must not be modified")

    def test_get_without_a_link_explains_itself(self) -> None:
        ctx = self.ctx(".get")
        self.run_cmd("get", ctx)
        self.assertFalse(any("file" in r or "files" in r for r in ctx.replies))
        self.assertIn(".get", ctx.replies[0]["embed"].description)

    def test_a_refused_link_is_reported_kindly(self) -> None:
        ctx = self.ctx(".get http://169.254.169.254/latest/meta-data/")
        self.run_cmd("get", ctx)
        self.assertFalse(any("file" in r or "files" in r for r in ctx.replies))
        embed = ctx.replies[0]["embed"]
        self.assertIn("private address", embed.description)

    def test_l_accepts_a_link_when_the_engine_is_ready(self) -> None:
        from bot.runner import engine_available
        if not engine_available():
            self.skipTest("no luau built for this host (scripts/build_luau.sh)")
        ctx = self.ctx('.l loadstring(game:HttpGet("https://a.test/live.lua"))()')
        from bot import main as botmain
        original = botmain.fetch
        payload = b'local Players = game:GetService("Players")\nprint("hi")\n'

        async def fake_fetch(url, **kwargs):
            from bot.fetch import FetchResult
            return FetchResult(True, data=payload, url=url, status=200)

        botmain.fetch = fake_fetch
        try:
            self.run_cmd("l", ctx)
        finally:
            botmain.fetch = original
        files = [r["files"] for r in ctx.replies if "files" in r]
        self.assertTrue(files, "no result was produced from the link")
        text = files[0][0].fp.getvalue().decode()
        self.assertEqual(text.splitlines()[0], "-- Logged with Catmio | https://discord.gg/2aDSEyhcq")

    def test_l_without_file_or_link_says_both_options(self) -> None:
        ctx = self.ctx(".l")
        self.run_cmd("l", ctx)
        description = ctx.replies[0]["embed"].description
        self.assertIn("link", description.lower())
        self.assertIn("attached", description.lower())

    def test_get_is_registered_and_l_still_is(self) -> None:
        names = {c.name for c in self.bot.commands}
        self.assertIn("get", names)
        self.assertIn("l", names)


if __name__ == "__main__":
    unittest.main(verbosity=2)
