"""The two bot entrypoints must honour the configured channel list."""
import importlib.util
import os
from pathlib import Path
from types import SimpleNamespace
from unittest import IsolatedAsyncioTestCase, TestCase
from unittest.mock import AsyncMock, patch

from catlog.channel_policy import channel_ids
from bot.config import Config
from bot.main import CatLogBot

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('channel_legacy_bot', ROOT / 'bot.py')
legacy = importlib.util.module_from_spec(spec)
spec.loader.exec_module(legacy)
NEW_CHANNEL = 1570100656994521150


class ChannelParsingTests(TestCase):
    def test_combines_single_and_list_and_deduplicates(self):
        self.assertEqual(channel_ids('123', f'{NEW_CHANNEL}, 456, 123'),
                         frozenset({123, 456, NEW_CHANNEL}))

    def test_blank_and_zero_legacy_are_empty(self):
        self.assertEqual(channel_ids('0', ''), frozenset())

    def test_invalid_entries_fail_closed(self):
        for value in ('123,nope', '-1', '0', '１', '1' * 21, ', ,'):
            with self.subTest(value=value), self.assertRaises(ValueError):
                channel_ids('', value)

    def test_alternate_config_reports_malformed_id(self):
        with patch.dict(os.environ, {'DISCORD_TOKEN': 'test', 'CHANNEL_IDS': '123,invalid'}, clear=True):
            with self.assertRaisesRegex(SystemExit, 'CHANNEL_IDS'):
                Config.from_env()


class ChannelDispatchTests(IsolatedAsyncioTestCase):
    @staticmethod
    def message(channel, content='.help', bot=False):
        return SimpleNamespace(content=content, author=SimpleNamespace(bot=bot),
                               channel=SimpleNamespace(id=channel), attachments=[], reference=None)

    async def test_legacy_accepts_old_and_additional_and_rejects_other(self):
        reply = AsyncMock()
        with patch.object(legacy, 'CHANNEL_ID', 123), \
             patch.object(legacy, 'CHANNEL_IDS', frozenset({NEW_CHANNEL, 456})), \
             patch.object(legacy, 'safe_reply', reply):
            for channel in (123, NEW_CHANNEL, 456, 789):
                await legacy.on_message(self.message(channel))
        self.assertEqual(reply.await_count, 3)
        self.assertEqual([c.args[0].channel.id for c in reply.await_args_list], [123, NEW_CHANNEL, 456])

    async def test_alternate_respects_allowlist_and_ignores_bot_messages(self):
        with patch.dict(os.environ, {'DISCORD_TOKEN': 'test', 'CHANNEL_ID':'123',
                                    'CHANNEL_IDS': f'{NEW_CHANNEL},456'}, clear=True):
            bot = CatLogBot(Config.from_env())
        with patch.object(bot, 'process_commands', new_callable=AsyncMock) as process:
            for channel in (123, NEW_CHANNEL, 456, 789):
                await bot.on_message(self.message(channel))
            await bot.on_message(self.message(123, bot=True))
            self.assertEqual([c.args[0].channel.id for c in process.await_args_list], [123, NEW_CHANNEL, 456])
        await bot.close()

    async def test_alternate_unconfigured_retains_existing_unrestricted_behavior(self):
        with patch.dict(os.environ, {'DISCORD_TOKEN': 'test'}, clear=True):
            bot = CatLogBot(Config.from_env())
        with patch.object(bot, 'process_commands', new_callable=AsyncMock) as process:
            await bot.on_message(self.message(789))
            process.assert_awaited_once()
        await bot.close()
