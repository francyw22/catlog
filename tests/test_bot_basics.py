import os
import unittest
from unittest.mock import patch

from bot.config import Config
from bot.detector import best
from bot.main import CatLogBot, register


class BotBasicsTests(unittest.TestCase):
    def test_prefix_commands_registered(self):
        with patch.dict(os.environ, {"DISCORD_TOKEN": "test"}):
            bot = CatLogBot(Config.from_env())
        register(bot)
        self.assertEqual({command.name for command in bot.commands},
                         {"l", "detect", "help", "links", "support", "ticket", "get"})

    def test_detector_keeps_other_families(self):
        hit, _ = best("-- AztupBrew (Fork of IronBrew2)\nprint('hello')")
        self.assertIsNotNone(hit)
        self.assertEqual(hit.obfuscator, "aztupbrew")
