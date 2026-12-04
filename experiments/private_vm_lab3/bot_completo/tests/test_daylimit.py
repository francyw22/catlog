import asyncio
import importlib.util
import os
import sqlite3
import tempfile
import unittest
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta, timezone
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import AsyncMock, patch

from catlog import daylimit
from bot.config import Config
from bot.main import CatLogBot, register

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('legacy_daylimit', ROOT / 'bot.py')
legacy = importlib.util.module_from_spec(spec)
spec.loader.exec_module(legacy)
OWNER = daylimit.OWNER_ID


class StoreTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.env = patch.dict(os.environ, {'CATLOG_DAYLIMIT_DB': str(Path(self.tmp.name) / 'db.sqlite3')})
        self.env.start()

    def tearDown(self):
        self.env.stop()
        self.tmp.cleanup()

    def test_owner_only_invalid_inputs_and_persistence(self):
        self.assertTrue(daylimit.reserve(1, 10))  # off by default
        self.assertIn('Only', daylimit.set_enabled(1, 'on'))
        self.assertIn('Usage', daylimit.set_enabled(OWNER, 'on extra'))
        self.assertTrue(daylimit.reserve(1, 10))
        self.assertIn('on', daylimit.set_enabled(OWNER, 'ON'))
        self.assertTrue(daylimit.reserve(1, 2))
        self.assertFalse(daylimit.reserve(1, 2))  # all or nothing
        self.assertTrue(daylimit.reserve(1))
        self.assertFalse(daylimit.reserve(1))
        self.assertTrue(daylimit.reserve(2, 3))
        self.assertIn('off', daylimit.set_enabled(OWNER, 'off'))
        self.assertTrue(daylimit.reserve(1, 25))
        daylimit.set_enabled(OWNER, 'on')
        self.assertFalse(daylimit.reserve(1))  # off didn't reset or increment
        with self.assertRaises(ValueError):
            daylimit.reserve(1, 0)

    def test_rolling_window_releases_slots_individually(self):
        daylimit.set_enabled(OWNER, 'on')
        start = datetime(2026, 3, 29, 23, 30, tzinfo=timezone.utc)
        self.assertTrue(daylimit.reserve(7, now=start))
        self.assertTrue(daylimit.reserve(7, now=start + timedelta(hours=1)))
        self.assertTrue(daylimit.reserve(7, now=start + timedelta(hours=2)))
        self.assertFalse(daylimit.reserve(7, now=start + timedelta(hours=23, minutes=59)))
        # At exactly 24 hours, only the first reservation has expired.
        self.assertFalse(daylimit.reserve(7, 2, now=start + timedelta(hours=24)))
        self.assertTrue(daylimit.reserve(7, now=start + timedelta(hours=24)))
        self.assertFalse(daylimit.reserve(7, now=start + timedelta(hours=24, minutes=59)))
        self.assertTrue(daylimit.reserve(7, now=start + timedelta(hours=25)))

    def test_migrate_old_date_counts_once_without_resetting_owner_setting(self):
        daylimit.set_enabled(OWNER, 'on')
        start = datetime(2026, 11, 24, 12, tzinfo=timezone.utc)
        with sqlite3.connect(str(daylimit.database_path())) as db:
            db.executemany('INSERT INTO usage(day, user_id, count) VALUES (?, ?, ?)', [
                ('2026-11-23', '42', 2), ('2026-11-24', '42', 1),
                ('2026-11-22', '43', 3), ('2026-11-24', '44', 1),
            ])
        self.assertFalse(daylimit.reserve(42, now=start))
        self.assertTrue(daylimit.reserve(43, 3, now=start))
        self.assertTrue(daylimit.reserve(44, 2, now=start))
        self.assertFalse(daylimit.reserve(44, now=start))
        # Legacy entries are not imported again when the new entries expire.
        self.assertTrue(daylimit.reserve(42, 3, now=start + timedelta(hours=24)))

    def test_migration_is_atomic_under_concurrency(self):
        daylimit.set_enabled(OWNER, 'on')
        today = datetime.now(timezone.utc).date().isoformat()
        with sqlite3.connect(str(daylimit.database_path())) as db:
            db.execute('INSERT INTO usage(day, user_id, count) VALUES (?, ?, ?)', (today, '77', 2))
        with ThreadPoolExecutor(max_workers=12) as pool:
            results = list(pool.map(lambda _: daylimit.reserve(77), range(20)))
        self.assertEqual(sum(results), 1)

    def test_concurrent_reservations_never_exceed_three(self):
        daylimit.set_enabled(OWNER, 'on')
        with ThreadPoolExecutor(max_workers=16) as pool:
            results = list(pool.map(lambda _: daylimit.reserve(77), range(40)))
        self.assertEqual(sum(results), 3)


class IntegrationTests(unittest.IsolatedAsyncioTestCase):
    async def asyncSetUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.env = patch.dict(os.environ, {'CATLOG_DAYLIMIT_DB': str(Path(self.tmp.name) / 'db.sqlite3'), 'DISCORD_TOKEN': 'test'})
        self.env.start()
        self.b = CatLogBot(Config.from_env())
        register(self.b)

    async def asyncTearDown(self):
        await self.b.close()
        self.env.stop()
        self.tmp.cleanup()

    def message(self, content, uid=42):
        return SimpleNamespace(content=content, author=SimpleNamespace(id=uid, bot=False), channel=SimpleNamespace(id=123), attachments=[], reference=None)

    async def test_legacy_on_off_owner_and_multiple_jobs(self):
        with patch.object(legacy, 'CHANNEL_ID', 123), patch.object(legacy, 'safe_reply', AsyncMock()) as reply, patch.object(legacy, 'react', AsyncMock()), patch.object(legacy, 'queue', asyncio.Queue()) as queue:
            await legacy.on_message(self.message('.daylimit on', 42))
            self.assertIn('Only', reply.await_args.args[1])
            await legacy.on_message(self.message('.daylimit on please', OWNER))
            self.assertIn('Usage', reply.await_args.args[1])
            await legacy.on_message(self.message('.daylimit on', OWNER))
            await legacy.on_message(self.message('.l https://a.test/1.lua https://a.test/2.lua'))
            self.assertEqual(queue.qsize(), 2)
            await legacy.on_message(self.message('.l https://a.test/3.lua https://a.test/4.lua'))
            self.assertEqual(queue.qsize(), 2)
            self.assertIn('Daily limit reached', reply.await_args.args[1])
            await legacy.on_message(self.message('.l https://a.test/3.lua'))
            self.assertEqual(queue.qsize(), 3)
            await legacy.on_message(self.message('.daylimit off', OWNER))
            await legacy.on_message(self.message('.l https://a.test/4.lua'))
            self.assertEqual(queue.qsize(), 4)

    async def test_picker_checks_limit_at_selection_not_at_menu(self):
        daylimit.set_enabled(OWNER, 'on')
        msg = self.message('.d')
        interaction = SimpleNamespace(response=SimpleNamespace(edit_message=AsyncMock()))
        with patch.object(legacy, 'queue', asyncio.Queue()) as queue, patch.object(legacy, 'safe_reply', AsyncMock()) as reply, patch.object(legacy, 'react', AsyncMock()):
            picker = legacy.EnginePicker(msg, [{'name': 'a.lua'}])
            self.assertTrue(daylimit.reserve(42, 3))
            await picker._pick(interaction, 'envlog')
            self.assertEqual(queue.qsize(), 0)
            self.assertIn('Daily limit reached', reply.await_args.args[1])

    async def test_modular_commands_enforce_limit_and_help_is_free(self):
        ctx = SimpleNamespace(author=SimpleNamespace(id=42), message=self.message('.get https://x.test/a.lua'), reply=AsyncMock())
        owner = SimpleNamespace(author=SimpleNamespace(id=OWNER), reply=AsyncMock())
        await self.b.get_command('daylimit').callback(owner, argument='on')
        with patch('bot.main.fetch', AsyncMock(return_value=SimpleNamespace(ok=False, data=None, error='failed'))) as fetch:
            for _ in range(3):
                # failed work counts; bypass cooldown to isolate daily quota
                self.b.cooldown.clear()
                await self.b.get_command('get').callback(ctx)
            self.b.cooldown.clear()
            await self.b.get_command('get').callback(ctx)
            self.assertEqual(fetch.await_count, 3)
            self.assertIn('Daily limit reached', ctx.reply.await_args.args[0])
        ctx.message.content = '.detect ```lua\nprint(1)\n```'
        await self.b.get_command('detect').callback(ctx)
        self.assertIn('Daily limit reached', ctx.reply.await_args.args[0])
        ctx.message.content = '.l ```lua\nprint(1)\n```'
        with patch('bot.main.engine_problem', return_value=None):
            await self.b.get_command('l').callback(ctx)
        self.assertIn('Daily limit reached', ctx.reply.await_args.args[0])
        await self.b.get_command('help').callback(ctx)
        self.assertIn('embed', ctx.reply.await_args.kwargs)
        await self.b.get_command('daylimit').callback(ctx, argument='off')
        self.assertIn('Only', ctx.reply.await_args.args[0])

    async def test_storage_failure_fails_closed(self):
        ctx = SimpleNamespace(author=SimpleNamespace(id=42), message=self.message('.get https://x.test/a.lua'), reply=AsyncMock())
        with patch('catlog.daylimit.reserve', side_effect=sqlite3.OperationalError('broken')), patch('bot.main.fetch', AsyncMock()) as fetch:
            await self.b.get_command('get').callback(ctx)
        fetch.assert_not_awaited()
        self.assertEqual(ctx.reply.await_args.args[0], daylimit.ERROR_MESSAGE)
