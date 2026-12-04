"""Delivery must not silently alter loader source or contents of strings."""
import asyncio
import os
import unittest
from unittest.mock import patch

from catlog.output import BANNER, failure_message, prepare_output
from catlog.redact import clean_output, strip_comments
from bot.main import _delivery_payload
from bot.runner import JobResult, run_job


class DeliveryPreservationTests(unittest.TestCase):
    def test_multiline_literals_preserve_spaces_and_empty_lines(self):
        source = 'local s = [=[first  \n\n\nlast  ]=]\r\nprint(s) -- tracer\r\n'
        result = clean_output(source, verify=False)
        self.assertIn('[=[first  \n\n\nlast  ]=]', result)
        self.assertIn('print(s) ', result)
        self.assertNotIn('-- tracer', result)
        self.assertIn('\r\n', result)

    def test_block_comment_still_separates_tokens(self):
        self.assertEqual(strip_comments('local a=1--[[x]]..2\n'), 'local a=1 ..2\n')

    def test_interpolated_string_with_nested_expression_is_not_truncated(self):
        text = 'local a = `value -- x {(`nested -- {1}`)} end` -- diagnostic\nprint(a)\n'
        cleaned = clean_output(text, verify=False)
        self.assertIn('`value -- x {(`nested -- {1}`)} end`', cleaned)
        self.assertNotIn('-- diagnostic', cleaned)
        self.assertIn('print(a)', cleaned)

    def test_malformed_template_is_not_modified(self):
        data = b'local a = `hello -- x\nprint(1)\n'
        self.assertEqual(prepare_output(data), BANNER.encode() + b'\n' + data)

    def test_invalid_utf8_is_preserved_byte_for_byte(self):
        data = b'print("\xff")\n'
        self.assertEqual(prepare_output(data), BANNER.encode() + b'\n' + data)

    def test_failure_text_is_honest_and_does_not_echo_input(self):
        self.assertIn('unverified', failure_message('Packed source: trace completeness could not be verified.'))
        self.assertIn('not verified', failure_message('secret @everyone'))
        self.assertNotIn('secret', failure_message('secret @everyone'))
        self.assertIn('Static loader', failure_message('Static loader recovered; something'))

    def test_oversized_parts_preserve_all_bytes_and_are_ordered(self):
        from bot.main import _result_files
        payload = ("Á漢😀" * 20).encode() + b"\xff\x00"
        with patch('bot.main.PART_LIMIT', 31):
            files = _result_files(payload)
        parts = [f.fp.read() for f in files]
        self.assertTrue(all(len(part) <= 31 for part in parts))
        self.assertEqual(b"".join(parts), payload)
        self.assertTrue(files[0].filename.endswith('.part01'))
        self.assertTrue(files[-1].filename.endswith(f'.part{len(files):02d}'))

    def test_too_many_parts_are_rejected_not_silently_dropped(self):
        from bot.main import _result_files
        with patch('bot.main.PART_LIMIT', 5):
            with self.assertRaises(ValueError):
                _result_files(b'x' * 51)

    def test_cleaner_recursion_falls_back_to_original(self):
        data = b'print("preserved")'
        with patch('catlog.redact.clean_output', side_effect=RecursionError):
            self.assertEqual(prepare_output(data), BANNER.encode() + b'\n' + data)

    def test_archive_scan_limit_is_reported(self):
        import io
        import zipfile
        from bot.archive import read_zip, MAX_FILES
        buf = io.BytesIO()
        with zipfile.ZipFile(buf, 'w') as z:
            for i in range(MAX_FILES * 4):
                z.writestr(f'dir{i}/', b'')
            z.writestr('later.lua', b'print(1)')
        archive = read_zip(buf.getvalue())
        self.assertFalse(archive.entries)
        self.assertTrue(any('scan limit' in s for s in archive.skipped))

    def test_none_status_is_safe(self):
        self.assertIn(b'print(1)', prepare_output(b'print(1)', None))

    def test_delivery_removes_tracer_comments_not_code(self):
        data = (BANNER + '\nprint("--not a comment") -- tracer\nprint("again")\n').encode()
        result = JobResult(False, 'incomplete', data, 'result.lua', [], 0)
        result_bytes = _delivery_payload(result)
        self.assertIn(b'print("--not a comment")', result_bytes)
        self.assertIn(b'print("again")', result_bytes)
        self.assertNotIn(b'-- tracer', result_bytes)


class DeliveryLiveTest(unittest.IsolatedAsyncioTestCase):
    async def test_offline_loader_removes_comments_preserves_literals(self):
        source = (b'-- original loader comment\nlocal msg = [[  x  \n\n\ny  ]]\n'
                  b'local note = `loader--{1}`\n'
                  b'loadstring(game:HttpGet("https://example.invalid/code"))()\n')
        with patch.dict(os.environ, {'CATLOG_HTTP': 'off'}):
            result = await run_job(source, timeout=20)
        self.assertFalse(result.ok)
        self.assertTrue(result.status.startswith('static loader recovered;'))
        self.assertEqual(_delivery_payload(result), BANNER.encode() + b'\n' + strip_comments(source.decode()).encode())

    async def test_discord_command_reports_unverified_on_actual_attachment_path(self):
        from types import SimpleNamespace
        from unittest.mock import AsyncMock
        from bot.config import Config
        from bot.main import CatLogBot, register

        with patch.dict(os.environ, {'DISCORD_TOKEN': 'test', 'CATLOG_HTTP': 'off'}):
            bot = CatLogBot(Config.from_env())
            register(bot)
            waiting = SimpleNamespace(delete=AsyncMock(), edit=AsyncMock())
            ctx = SimpleNamespace(
                message=SimpleNamespace(content='.l ```lua\n-- This script was protected by Orvyn [ test ]\nprint("alpha")\n```', attachments=[], reference=None),
                author=SimpleNamespace(id=987654321),
                reply=AsyncMock(side_effect=[waiting, None]),
            )
            await bot.get_command('l').callback(ctx)
            embed = waiting.edit.await_args.kwargs['embed']
            self.assertIn('unsupported', str(embed.to_dict()))
            self.assertEqual(ctx.reply.await_count, 1)
            await bot.close()

    async def test_cleaned_known_script_matches_native_execution(self):
        import subprocess
        import tempfile
        from pathlib import Path
        lune = Path(__file__).resolve().parents[1] / 'lune'
        if not lune.is_file():
            self.skipTest('Lune not installed')
        source = '''local s = [=[first  \n\n\nlast  ]=]
local t = `x -- {(`nested -- {1}`)} done` -- tracer
print(#s, s, t)
'''
        cleaned = clean_output(source, verify=False)
        with tempfile.TemporaryDirectory() as tmp:
            original, output = Path(tmp) / 'original.luau', Path(tmp) / 'cleaned.luau'
            original.write_text(source)
            output.write_text(cleaned)
            before = subprocess.run([str(lune), 'run', str(original)], capture_output=True, timeout=20)
            after = subprocess.run([str(lune), 'run', str(output)], capture_output=True, timeout=20)
        self.assertEqual(before.returncode, 0, before.stderr)
        self.assertEqual(after.returncode, 0, after.stderr)
        self.assertEqual(before.stdout, after.stdout)

    async def test_legacy_worker_stages_invalid_utf8_without_loss(self):
        import importlib.util
        from types import SimpleNamespace
        from unittest.mock import AsyncMock
        from pathlib import Path
        root = Path(__file__).resolve().parents[1]
        spec = importlib.util.spec_from_file_location('legacy_byte_worker', root/'bot.py')
        legacy = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(legacy)
        source = b'print("\xff")\n'
        msg = SimpleNamespace(author=SimpleNamespace(mention='<@1>'))
        att = SimpleNamespace(read=AsyncMock(return_value=source))
        job = {'message': msg, 'name': 'x.lua', 'att': att, 'url': None, 'engine': 'envlog'}
        q = asyncio.Queue()
        await q.put(job)
        seen = []
        async def ready(): pass
        async def capture(*args, **kwargs): pass
        def dump(inp, out, engine):
            seen.append(inp.read_bytes())
            out.write_bytes(b'print(1)')
            return True, None, 0.1, engine
        with patch.object(legacy, 'queue', q), patch.object(legacy.bot, 'wait_until_ready', ready), \
             patch.object(legacy, 'react', AsyncMock()), patch.object(legacy, 'unreact', AsyncMock()), \
             patch.object(legacy, 'safe_reply', capture), patch.object(legacy, '_dump_blocking', dump):
            task = asyncio.create_task(legacy.worker())
            await asyncio.wait_for(q.join(), 10)
            task.cancel()
            with self.assertRaises(asyncio.CancelledError):
                await task
        self.assertEqual(seen, [source])

    async def test_zip_main_and_extra_preserve_original_bytes(self):
        import io
        import zipfile
        from bot.archive import read_zip
        original = b'print("\xff")\n'
        extra = b'print("\xfe")\n'
        buf = io.BytesIO()
        with zipfile.ZipFile(buf, 'w') as z:
            z.writestr('main.lua', original)
            z.writestr('other.lua', extra)
        archive = read_zip(buf.getvalue())
        main = archive.pick_main()
        self.assertEqual(main.text.encode('utf-8', 'surrogateescape'), original)
        self.assertEqual(archive.extras(main), [('other.lua', extra)])

    async def test_zip_command_passes_exact_bytes_to_runner(self):
        import io
        import zipfile
        from types import SimpleNamespace
        from unittest.mock import AsyncMock
        from bot.config import Config
        from bot.main import CatLogBot, register
        from bot.runner import JobResult
        original = b'print("\xff")\n'
        buf = io.BytesIO()
        with zipfile.ZipFile(buf, 'w') as z:
            z.writestr('main.lua', original)
        attachment = SimpleNamespace(filename='samples.zip', size=len(buf.getvalue()),
                                     read=AsyncMock(return_value=buf.getvalue()))
        with patch.dict(os.environ, {'DISCORD_TOKEN': 'test'}):
            bot = CatLogBot(Config.from_env())
        register(bot)
        waiting = SimpleNamespace(delete=AsyncMock(), edit=AsyncMock())
        ctx = SimpleNamespace(message=SimpleNamespace(content='.l', attachments=[attachment], reference=None),
                              author=SimpleNamespace(id=76543), reply=AsyncMock(side_effect=[waiting, None]))
        fake = AsyncMock(return_value=JobResult(True, 'finished', b'print(1)', 'result.lua', [], 0))
        with patch('bot.main.engine_problem', return_value=None), patch('bot.main.run_job', fake):
            await bot.get_command('l').callback(ctx)
        self.assertEqual(fake.await_args.args[0], original)
        await bot.close()

    async def test_zip_extras_are_batched_without_dropping_any(self):
        import io
        import zipfile
        from types import SimpleNamespace
        from unittest.mock import AsyncMock
        from bot.config import Config
        from bot.main import CatLogBot, register
        from bot.runner import JobResult
        buf = io.BytesIO()
        expected = {f'print({i})'.encode() for i in range(23)}
        with zipfile.ZipFile(buf, 'w') as z:
            z.writestr('main.lua', b'print("main")')
            for i in range(23):
                z.writestr(f'extra{i}.lua', f'print({i})'.encode())
        attachment = SimpleNamespace(filename='samples.zip', size=len(buf.getvalue()),
                                     read=AsyncMock(return_value=buf.getvalue()))
        with patch.dict(os.environ, {'DISCORD_TOKEN': 'test'}):
            bot = CatLogBot(Config.from_env())
        register(bot)
        waiting = SimpleNamespace(delete=AsyncMock(), edit=AsyncMock())
        ctx = SimpleNamespace(message=SimpleNamespace(content='.l', attachments=[attachment], reference=None),
                              author=SimpleNamespace(id=76544), reply=AsyncMock(return_value=None))
        ctx.reply.side_effect = [waiting, None, None, None]
        fake = AsyncMock(return_value=JobResult(True, 'finished', b'print("done")', 'result.lua', [], 0))
        with patch('bot.main.engine_problem', return_value=None), patch('bot.main.run_job', fake):
            await bot.get_command('l').callback(ctx)
        calls = ctx.reply.await_args_list[1:]
        self.assertEqual(len(calls), 3)
        self.assertTrue(all(len(c.kwargs['files']) <= 10 for c in calls))
        sent = [f.fp.read() for c in calls for f in c.kwargs['files']]
        self.assertEqual(len(sent), 24)
        self.assertEqual(set(sent[1:]), expected)
        self.assertIn('Additional archive files follow', calls[0].kwargs['content'])
        await bot.close()
