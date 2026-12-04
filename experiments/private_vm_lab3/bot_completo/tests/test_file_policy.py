import asyncio
import io
import os
from pathlib import Path
import subprocess
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import AsyncMock, patch
import zipfile

from catlog.file_policy import protected_name, protected_url
from bot.archive import read_zip
from bot.config import Config
from bot.main import CatLogBot, register
from bot.runner import JobResult

ROOT = Path(__file__).resolve().parents[1]

class FilePolicyTests(unittest.TestCase):
    def test_only_selected_names(self):
        for s in ('.env', 'path/.env', 'path\\.main.luau', '.ENV'):
            self.assertTrue(protected_name(s), s)
        for s in ('main.luau', 'environment.lua', '.env.local', 'token.lua'):
            self.assertFalse(protected_name(s), s)
        self.assertTrue(protected_url('https://example.test/%2eenv?x=1'))
        self.assertFalse(protected_url('https://example.test/main.luau'))

    def test_zip_never_returns_protected_entry(self):
        buf = io.BytesIO()
        with zipfile.ZipFile(buf, 'w') as z:
            z.writestr('main.luau', 'print("token")')
            z.writestr('nested/.main.luau', 'secret')
            z.writestr('.env', 'secret')
        archive = read_zip(buf.getvalue())
        self.assertEqual([e.name for e in archive.entries], ['main.luau'])
        self.assertEqual(archive.entries[0].text, 'print("token")')

    def test_checkpoint_inside_metamethod_does_not_yield_across_c_boundary(self):
        lune = ROOT / 'lune'
        if not lune.exists(): self.skipTest('no Lune')
        code = "local x=setmetatable({}, {__index=function() print('metamethod'); return 3 end}); assert(x.a==3); print('METAMETHOD_OK')"
        with tempfile.TemporaryDirectory() as td:
            inp, out = Path(td)/'test.luau', Path(td)/'out.luau'
            inp.write_text(code)
            p = subprocess.run([str(lune), 'run', 'main.luau', str(inp), str(out)],
                cwd=ROOT, capture_output=True, text=True, timeout=30)
            self.assertEqual(p.returncode, 0, p.stdout+p.stderr)
            self.assertNotIn('COROUTINE ERROR', p.stdout)
            self.assertIn('METAMETHOD_OK', p.stdout)

    def test_virtual_filesystem_rejects_exact_names(self):
        lune = ROOT / 'lune'
        if not lune.exists(): self.skipTest('no Lune')
        code = '''assert(not pcall(writefile, ".env", "test"))
assert(not pcall(writefile, "x/.main.luau", "test"))
writefile("main.luau", "hello")
assert(readfile("main.luau") == "hello")
print("FILE_POLICY_OK")'''
        with tempfile.TemporaryDirectory() as td:
            inp, out = Path(td)/'test.luau', Path(td)/'out.luau'
            inp.write_text(code)
            p = subprocess.run([str(lune), 'run', 'main.luau', str(inp), str(out)],
                cwd=ROOT, capture_output=True, text=True, timeout=30)
            self.assertEqual(p.returncode, 0, p.stdout+p.stderr)
            self.assertNotIn('COROUTINE ERROR', p.stdout)
            self.assertIn('FILE_POLICY_OK', p.stdout)

class DiscordOutputTests(unittest.IsolatedAsyncioTestCase):
    async def asyncSetUp(self):
        with patch.dict(os.environ, {'DISCORD_TOKEN':'abcdefghijkl'}):
            self.bot = CatLogBot(Config.from_env())
        register(self.bot)
        self.thinking = SimpleNamespace(delete=AsyncMock(),edit=AsyncMock())
        self.ctx = SimpleNamespace(author=SimpleNamespace(id=123),
            message=SimpleNamespace(content='.l ```print(1)```',attachments=[],reference=None),
            reply=AsyncMock(return_value=self.thinking))

    async def asyncTearDown(self): await self.bot.close()

    async def test_result_keeps_keywords_and_exact_token(self):
        payload=b'print("token, webhook, getenv, abcdefghijkl")\n'
        res=JobResult(True,'finished',payload,'result.lua',[],0.2)
        with patch('bot.main.engine_problem',return_value=''),patch('bot.main.run_job',AsyncMock(return_value=res)):
            await self.bot.get_command('l').callback(self.ctx)
        content=self.ctx.reply.await_args.kwargs['files'][0].fp.read()
        self.assertIn(payload,content)

    async def test_get_keeps_original_content(self):
        self.ctx.message.content='.get https://example.org/test.lua'
        payload=b'print("token webhook abcdefghijkl")\n'
        fetched=SimpleNamespace(ok=True,data=payload,url='https://example.org/test.lua')
        with patch('bot.main.fetch',AsyncMock(return_value=fetched)):
            await self.bot.get_command('get').callback(self.ctx)
        self.assertEqual(self.ctx.reply.await_args.kwargs['file'].fp.read(),payload)

    async def test_get_refuses_protected_name(self):
        self.ctx.message.content='.get https://example.org/.main.luau'
        fetch=AsyncMock()
        with patch('bot.main.fetch',fetch): await self.bot.get_command('get').callback(self.ctx)
        fetch.assert_not_awaited()
        self.assertIn('protected',self.ctx.reply.await_args.kwargs['embed'].description)
