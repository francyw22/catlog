import importlib.util
from pathlib import Path
from types import SimpleNamespace
import unittest
from unittest.mock import AsyncMock, patch

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('legacy_catmio_bot_commands', ROOT / 'bot.py')
legacy = importlib.util.module_from_spec(spec)
spec.loader.exec_module(legacy)


def message(content):
    return SimpleNamespace(content=content, attachments=[], reference=None,
                           author=SimpleNamespace(bot=False),
                           channel=SimpleNamespace(id=123))


class CommandsTests(unittest.IsolatedAsyncioTestCase):
    async def test_help_brand_and_hidden_commands(self):
        reply = AsyncMock()
        with patch.object(legacy, 'CHANNEL_ID', 123), patch.object(legacy, 'safe_reply', reply):
            await legacy.on_message(message('.help'))
        embed = reply.await_args.kwargs['embed']
        rendered = str(embed.to_dict()).lower()
        self.assertIn('catmio', rendered)
        self.assertIn('.support', rendered)
        self.assertEqual(embed.description, f"`{legacy.PREFIX}`\n`.d`\n`.prom`\n`.help`")
        self.assertEqual([(f.name, f.value) for f in embed.fields],
                         [('.support', 'Get the Catmio server invite.')])
        for word in ('.cfg', '.envlog', 'crock', 'ky6r', '6vf0'):
            self.assertNotIn(word, rendered)

    async def test_support_sends_invite(self):
        reply = AsyncMock()
        with patch.object(legacy, 'CHANNEL_ID', 123), patch.object(legacy, 'SUPPORT_URL', 'https://discord.gg/2aDSEyhcq'), patch.object(legacy, 'safe_reply', reply):
            await legacy.on_message(message('.support'))
        self.assertIn('https://discord.gg/2aDSEyhcq', reply.await_args.args[1])

    async def test_cfg_remains_available_without_listing(self):
        reply = AsyncMock()
        with patch.object(legacy, 'CHANNEL_ID', 123), patch.object(legacy, 'safe_reply', reply):
            await legacy.on_message(message('.cfg'))
        self.assertEqual(reply.await_count, 1)
        self.assertEqual(reply.await_args.kwargs['embed'].footer.text, 'Catmio')

    async def test_envlog_command_is_disabled(self):
        enqueue, reply = AsyncMock(), AsyncMock()
        with patch.object(legacy, 'CHANNEL_ID', 123), patch.object(legacy, 'safe_reply', reply), patch.object(legacy, 'enqueue', enqueue):
            await legacy.on_message(message('.envlog ```lua\nprint(1)\n```'))
        enqueue.assert_not_awaited()
        reply.assert_not_awaited()
