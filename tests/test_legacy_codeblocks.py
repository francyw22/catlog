import importlib.util
from pathlib import Path
import tempfile
from types import SimpleNamespace
import unittest

from bot.main import _source_of, _strip_code
from unittest.mock import AsyncMock, patch

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('legacy_catlog_bot', ROOT / 'bot.py')
legacy = importlib.util.module_from_spec(spec)
spec.loader.exec_module(legacy)


def message(content, *, attachments=(), replied=None):
    return SimpleNamespace(content=content, attachments=list(attachments),
                           reference=SimpleNamespace(resolved=replied) if replied else None,
                           author=SimpleNamespace(bot=False),
                           channel=SimpleNamespace(id=123))


class CodeblockTests(unittest.IsolatedAsyncioTestCase):
    async def test_language_tag_and_url_inside_code(self):
        body = 'local url = "https://example.com/x.lua"\nprint(url)'
        jobs = await legacy.gather_jobs(message('.l ```luau\n' + body + '\n```'))
        self.assertEqual(len(jobs), 1)
        self.assertEqual(jobs[0]['name'], 'pasted.lua')
        self.assertEqual(await legacy.fetch_source(jobs[0]), body)

    async def test_unlabelled_same_line_codeblock(self):
        jobs = await legacy.gather_jobs(message('.l ```print("hi")```'))
        self.assertEqual(len(jobs), 1)
        self.assertEqual(await legacy.fetch_source(jobs[0]), 'print("hi")')

    async def test_replied_codeblock_is_accepted(self):
        original = message('```lua\nprint("reply")\n```')
        jobs = await legacy.gather_jobs(message('.l', replied=original))
        self.assertEqual(len(jobs), 1)
        self.assertEqual(await legacy.fetch_source(jobs[0]), 'print("reply")')

    async def test_luau_attachment_and_regular_link_still_work(self):
        att = SimpleNamespace(filename='example.luau', id=42)
        jobs = await legacy.gather_jobs(message('.l https://example.com/file.lua', attachments=[att]))
        self.assertEqual(len(jobs), 2)
        self.assertEqual(jobs[0]['att'], att)
        self.assertEqual(jobs[1]['url'], 'https://example.com/file.lua')

    async def test_l_command_queues_codeblock_for_envlog(self):
        send = AsyncMock()
        with patch.object(legacy, 'CHANNEL_ID', 123), patch.object(legacy, 'enqueue', send):
            await legacy.on_message(message('.l ```lua\nprint("hello")\n```'))
        send.assert_awaited_once()
        msg, jobs, engine = send.await_args.args
        self.assertEqual(engine, 'envlog')
        self.assertEqual(await legacy.fetch_source(jobs[0]), 'print("hello")')

    async def test_alternate_bot_accepts_replied_codeblock(self):
        original = message('```luau\nprint("reply")\n```')
        ctx = SimpleNamespace(message=message('.l', replied=original))
        data, name, error = await _source_of(ctx)
        self.assertEqual((data, name, error), (b'print("reply")', 'pasted.lua', ''))

    async def test_alternate_bot_strips_all_code_before_url_search(self):
        text = '.l ```lua\nprint("https://inside.test/x")\n``` https://outside.test/file.lua'
        stripped = _strip_code(text)
        self.assertNotIn('inside.test', stripped)
        self.assertIn('https://outside.test/file.lua', stripped)

    async def test_rendering_probe_in_codeblock_runs_through_legacy_envlog(self):
        src = (ROOT / "tests" / "fixtures" / "rendering-probe.luau").read_text()
        jobs = await legacy.gather_jobs(message('.l ```lua\n' + src + '\n```'))
        self.assertEqual(len(jobs), 1)
        code = await legacy.fetch_source(jobs[0])
        with tempfile.TemporaryDirectory() as tmp:
            inp, out = Path(tmp) / 'script.lua', Path(tmp) / 'trace.lua'
            inp.write_text(code)
            ok, why, _, _ = legacy._dump_blocking(inp, out, 'envlog')
            self.assertTrue(ok, why)
            trace = out.read_text()
            self.assertIn('print("ud", "")', trace)
            self.assertNotIn('print("dtc"', trace)

    async def test_offline_loader_attached_with_honest_status(self):
        source = (ROOT / 'tests' / 'fixtures' / 'offline-loader.luau').read_text()
        jobs = await legacy.gather_jobs(message('.l ```lua\n' + source + '\n```'))
        code = await legacy.fetch_source(jobs[0])
        with tempfile.TemporaryDirectory() as tmp:
            inp, out = Path(tmp) / 'source.lua', Path(tmp) / 'trace.lua'
            inp.write_text(code)
            ok, reason, _, _ = legacy._dump_blocking(inp, out, 'envlog')
            self.assertFalse(ok)
            self.assertEqual(reason, legacy.router.STATIC_LOADER_ONLY)
            data = out.read_text()
            self.assertIn('local address = "https"', data)
            self.assertIn('Headers={Key="source-value"}', data)
            self.assertNotIn('loadstring("{}")', data)

    async def test_xor_loader_returned_with_incomplete_status(self):
        source = (ROOT / 'tests' / 'fixtures' / 'offline-xor-loader.luau').read_text()
        jobs = await legacy.gather_jobs(message('.l ```lua\n' + source + '\n```'))
        code = await legacy.fetch_source(jobs[0])
        with tempfile.TemporaryDirectory() as tmp:
            inp, out = Path(tmp) / 'source.lua', Path(tmp) / 'trace.lua'
            inp.write_text(code)
            ok, reason, _, _ = legacy._dump_blocking(inp, out, 'envlog')
            self.assertFalse(ok)
            self.assertEqual(reason, legacy.router.STATIC_LOADER_ONLY)
            data = out.read_text()
            self.assertIn('local url="https://example.invalid/main.lua";', data)
            self.assertNotIn('loadstring("{}")', data)

    async def test_reported_global_probe_through_l_command(self):
        src = (ROOT / 'tests' / 'fixtures' / 'user-global-check.luau').read_text()
        jobs = await legacy.gather_jobs(message('.l ```\n' + src + '\n```'))
        self.assertEqual(len(jobs), 1)
        code = await legacy.fetch_source(jobs[0])
        with tempfile.TemporaryDirectory() as tmp:
            inp, out = Path(tmp) / 'script.lua', Path(tmp) / 'trace.lua'
            inp.write_text(code)
            ok, why, _, _ = legacy._dump_blocking(inp, out, 'envlog')
            self.assertTrue(ok, why)
            self.assertIn('print("ud")', out.read_text())
            self.assertNotIn('dtc', out.read_text())

    async def test_pasted_hook_probe_produces_observed_trace(self):
        src = '''local function isHooked()
  local ok, info = pcall(debug.getinfo, getfenv, "S")
  if ok and info and info.what ~= "C" then return true end
  local ok2, res = pcall(getfenv, 9999)
  if ok2 and type(res) == "table" then return true end
  return false
end
if isHooked() then print("dtc") else print("ud") end'''
        jobs = await legacy.gather_jobs(message('.l ```lua\n' + src + '\n```'))
        code = await legacy.fetch_source(jobs[0])
        with tempfile.TemporaryDirectory() as tmp:
            inp, out = Path(tmp) / 'script.lua', Path(tmp) / 'trace.lua'
            inp.write_text(code)
            ok, why, _, _ = legacy._dump_blocking(inp, out, 'envlog')
            self.assertTrue(ok, why)
            trace = out.read_text()
            self.assertIn('print("ud")', trace)
            self.assertNotIn('print("dtc")', trace)
            self.assertNotEqual(trace, code)
