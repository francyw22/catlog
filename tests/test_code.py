"""Pasted code: ```fenced``` blocks and `inline` spans.

    python tests/test_code.py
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

from bot.code import extract_code, has_code      # noqa: E402


class Extraction(unittest.TestCase):
    def test_fence_with_language(self) -> None:
        self.assertEqual(extract_code('.l ```lua\nlocal x = 1\nprint(x)\n```'), 'local x = 1\nprint(x)')

    def test_fence_without_language(self) -> None:
        self.assertEqual(extract_code('.l ```\nprint("hi")\n```'), 'print("hi")')

    def test_fence_on_one_line(self) -> None:
        self.assertEqual(extract_code('.l ```lua print(1) ```').strip(), "print(1)")

    def test_unclosed_fence_takes_the_rest(self) -> None:
        self.assertEqual(extract_code('.l ```lua\nlocal t = {}\nreturn t'), "local t = {}\nreturn t")

    def test_inline_code(self) -> None:
        self.assertEqual(extract_code('.l `local x = 1 print(x)`'), "local x = 1 print(x)")

    def test_text_around_the_block_is_not_part_of_the_script(self) -> None:
        code = extract_code('mira .l ```lua\nprint("a")\n``` gracias')
        self.assertEqual(code, 'print("a")')

    def test_the_command_word_never_leaks_into_the_script(self) -> None:
        for content in ('.l ```lua\nprint(1)\n```', '.l `print(1)`', '.l print(1)'):
            self.assertNotIn(".l", extract_code(content))

    def test_prose_without_code(self) -> None:
        self.assertEqual(extract_code(".l este script no va"), "")

    def test_inline_that_is_not_lua_is_ignored(self) -> None:
        self.assertEqual(extract_code(".l `mira esto`"), "")

    def test_biggest_block_wins(self) -> None:
        content = ".l ```lua\nprint(1)\n```\n```lua\nlocal a=1\nlocal b=2\nprint(a+b)\n```"
        self.assertEqual(extract_code(content), "local a=1\nlocal b=2\nprint(a+b)")

    def test_empty_message(self) -> None:
        self.assertEqual(extract_code(""), "")
        self.assertEqual(extract_code(".l"), "")

    def test_has_code(self) -> None:
        self.assertTrue(has_code(".l ```\nprint(1)\n```"))
        self.assertFalse(has_code(".l"))


class Commands(unittest.TestCase):
    def setUp(self) -> None:
        from bot import main as botmain
        from bot.config import Config
        self.main = botmain
        self.bot = botmain.CatLogBot(Config.from_env())
        botmain.register(self.bot)
        self._ids = iter(range(900, 999))

    def ctx(self, content: str):
        class FakeCtx:
            def __init__(self) -> None:
                self.message = SimpleNamespace(content=content, attachments=[], reference=None)
                self.author = SimpleNamespace(id=next(self_outer._ids))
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

        self_outer = self
        return FakeCtx()

    def run_cmd(self, name, ctx):
        asyncio.run(self.bot.get_command(name).callback(ctx))

    def test_l_dumps_pasted_code(self) -> None:
        from bot.runner import engine_available
        if not engine_available():
            self.skipTest("no luau built for this host (scripts/build_luau.sh)")
        ctx = self.ctx('.l ```lua\nlocal Players = game:GetService("Players")\nprint(Players)\n```')
        self.run_cmd("l", ctx)
        files = [r["files"] for r in ctx.replies if "files" in r]
        self.assertTrue(files, "pasted code produced no result")
        text = files[0][0].fp.getvalue().decode()
        self.assertEqual(text.splitlines()[0], "-- Logged with Catmio | https://discord.gg/2aDSEyhcq")

    def test_detect_works_on_pasted_code(self) -> None:
        ctx = self.ctx(".detect ```lua\n--[[ v1.0.0 https://wearedevs.net/obfuscator ]] "
                       "return(function(...) end)()\n```")
        self.run_cmd("detect", ctx)
        fields = ctx.replies[0]["embed"].fields
        self.assertEqual(fields[0].name, "Obfuscator")
        self.assertIn("WeAreDevs", fields[0].value)

    def test_l_explains_all_three_ways_when_given_nothing(self) -> None:
        ctx = self.ctx(".l")
        self.run_cmd("l", ctx)
        description = ctx.replies[0]["embed"].description.lower()
        for word in ("attached", "code block", "link"):
            self.assertIn(word, description)

    def test_help_mentions_pasting_code(self) -> None:
        from bot import views
        view = views.HelpView(prefix_hint=".", links={})
        text = "\n".join(f.value for f in view.page_embed().fields)
        self.assertIn("code block", text)


if __name__ == "__main__":
    unittest.main(verbosity=2)
