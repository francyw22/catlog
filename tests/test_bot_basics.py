import os
import unittest
from unittest.mock import AsyncMock, patch
from types import SimpleNamespace

from bot.config import Config
from bot.detector import best
from bot.main import CatLogBot, register


class BotBasicsTests(unittest.TestCase):
    def test_prefix_commands_registered(self):
        with patch.dict(os.environ, {"DISCORD_TOKEN": "test"}):
            bot = CatLogBot(Config.from_env())
        register(bot)
        self.assertEqual({command.name for command in bot.commands},
                         {"l", "detect", "help", "links", "support", "ticket", "get", "daylimit"})

    def test_detector_keeps_other_families(self):
        hit, _ = best("-- AztupBrew (Fork of IronBrew2)\nprint('hello')")
        self.assertIsNotNone(hit)
        self.assertEqual(hit.obfuscator, "aztupbrew")


class HelpFormatTests(unittest.IsolatedAsyncioTestCase):
    async def test_help_only_support_has_description(self):
        with patch.dict(os.environ, {"DISCORD_TOKEN": "test"}):
            bot = CatLogBot(Config.from_env())
        register(bot)
        ctx = SimpleNamespace(reply=AsyncMock())
        await bot.get_command("help").callback(ctx)
        embed = ctx.reply.await_args.kwargs["embed"]
        self.assertEqual(embed.description, "`.l`\n`.get`\n`.detect`\n`.links`\n`.ticket`\n`.help`")
        self.assertEqual([(f.name, f.value) for f in embed.fields],
                         [(".support", "Get the Catmio server invite.")])
        await bot.close()
