"""Reported .l failures: source intake, ContentId, and honest offline loaders.

No live URL is required; network responses are deterministic fixtures.
"""
import importlib.util
import os
from pathlib import Path
import subprocess
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import AsyncMock, patch

from bot.fetch import FetchResult, find_url, find_urls, script_body_error
from bot.main import _source_of
from bot.runner import run_job
from catlog.output import BANNER, prepare_output

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('reported_legacy_bot', ROOT/'bot.py')
legacy = importlib.util.module_from_spec(spec)
spec.loader.exec_module(legacy)


def message(content):
    return SimpleNamespace(content=content, attachments=[], reference=None)


class LinkTests(unittest.TestCase):
    def test_markdown_uses_destination_not_url_label(self):
        self.assertEqual(find_urls('[https://a.test/label](https://b.test/raw)'), ['https://b.test/raw'])

    def test_markdown_trailing_digit_is_not_appended(self):
        self.assertEqual(find_urls('[https://a.test/V](https://a.test/V)2'), ['https://a.test/V'])

    def test_markdown_v2_and_title(self):
        self.assertEqual(find_url('[raw](https://a.test/V2 "Lua source")'), 'https://a.test/V2')

    def test_bare_and_angle_urls_keep_query(self):
        self.assertEqual(find_urls('<https://a.test/raw?id=n0y7tmw4> https://b.test/V2.'),
                         ['https://a.test/raw?id=n0y7tmw4', 'https://b.test/V2'])

    def test_ipv6_is_not_rewritten_before_ssrf_validation(self):
        self.assertEqual(find_url('http://[::1]/x'), 'http://[::1]/x')

    def test_html_is_not_a_script(self):
        for value in (b'<!doctype html><html>landing</html>', b'\xef\xbb\xbf \n<HTML>landing',
                      b'<head><title>Landing</title>', b'<body>Landing'):
            with self.subTest(value=value):
                self.assertIn('HTML', script_body_error(value))

    def test_lua_html_literals_and_comments_remain_script(self):
        for value in (b'print("<html>ok</html>")', b'-- <html>\nprint(1)',
                      b'local html = [[<!DOCTYPE html>]]', b'--[[<html>]] return 1'):
            with self.subTest(value=value):
                self.assertEqual(script_body_error(value), '')


class IntakeTests(unittest.IsolatedAsyncioTestCase):
    async def test_legacy_markdown_not_duplicate_jobs(self):
        jobs = await legacy.gather_jobs(message('.l [https://a.test/V](https://a.test/V)2'))
        self.assertEqual([j['url'] for j in jobs], ['https://a.test/V'])

    async def test_alternate_markdown_uses_target(self):
        fetch = AsyncMock(return_value=FetchResult(True, b'print(1)', 'https://b.test/raw'))
        with patch('bot.main.fetch', fetch):
            data, name, error = await _source_of(SimpleNamespace(message=message(
                '.l [https://a.test/label](https://b.test/raw)')))
        self.assertEqual(data, b'print(1)')
        self.assertEqual(error, '')
        self.assertEqual(fetch.await_args.args[0], 'https://b.test/raw')

    async def test_alternate_html_not_sent_to_runner(self):
        response = FetchResult(True, b'<!DOCTYPE html><html>landing</html>', 'https://a.test/raw')
        with patch('bot.main.fetch', AsyncMock(return_value=response)):
            data, _, error = await _source_of(SimpleNamespace(message=message('.l https://a.test/raw')))
        self.assertIsNone(data)
        self.assertIn('HTML', error)

    async def test_legacy_same_html_error(self):
        response = FetchResult(True, b'\xef\xbb\xbf <html>landing</html>', 'https://a.test/raw')
        with patch.object(legacy, 'safe_fetch', AsyncMock(return_value=response)):
            with self.assertRaisesRegex(ValueError, 'raw Lua script.*HTML'):
                await legacy.fetch_source({'url': 'https://a.test/raw', 'att': None})

    async def test_missing_prom_dependency_has_actionable_fixed_status(self):
        proc = SimpleNamespace(returncode=1)
        with patch('bot.runner.shutil.which', return_value='/usr/bin/node'), \
             patch('bot.runner.asyncio.create_subprocess_exec', AsyncMock(return_value=proc)), \
             patch('bot.runner._communicate_bounded', AsyncMock(return_value=(
                 b'', b"Error [ERR_MODULE_NOT_FOUND]: Cannot find package 'luau-web'"))):
            result = await run_job(b'print(1)', engine='prom', timeout=10)
        self.assertFalse(result.ok)
        self.assertIsNone(result.output)
        self.assertIn('npm ci --omit=dev --prefix v1sexy', result.status)

    async def test_empty_offline_load_is_partial_even_if_chunk_returns_normally(self):
        source = b'''local r=request({Url="https://example.invalid/loader",Method="GET"})
loadstring(r.Body)()
print("loader returned")'''
        with patch.dict(os.environ, {'CATLOG_HTTP': 'off'}):
            result = await run_job(source, engine='envlog', timeout=15)
        self.assertFalse(result.ok)
        self.assertTrue(result.status.startswith('static loader recovered;'), result.status)
        self.assertIn(b'loadstring(r.Body)', result.output)
        self.assertNotIn(b'loadstring("")', result.output)
        delivered = prepare_output(result.output, result.status).decode()
        self.assertTrue(delivered.startswith(BANNER))
        self.assertEqual(sum(line.startswith('--') for line in delivered.splitlines()), 1)


class WorkerLifecycleTests(unittest.TestCase):
    def test_standalone_worker_exits_after_saving_with_idle_native_timer(self):
        # A pending Lune timer used to outlive the finalized trace and turn
        # a completed dump into a wall-clock timeout. Inject only trusted
        # host setup; submitted source still goes through the usual sandbox.
        with tempfile.TemporaryDirectory(dir=ROOT, prefix='lifecycle_') as td:
            directory=Path(td)
            (directory/'core').symlink_to(ROOT/'core', target_is_directory=True)
            engine=directory/'main.luau'
            engine.write_text('require("@lune/task").delay(120, function() end)\n'
                              +(ROOT/'main.luau').read_text())
            inp,out=directory/'input.lua',directory/'output.lua'
            inp.write_text('print("CLI_FINALIZED")')
            proc=subprocess.run([str(ROOT/'lune'),'run',str(engine),str(inp),str(out)],
                cwd=ROOT,env={**os.environ,'CATLOG_HTTP':'off'},
                capture_output=True,text=True,timeout=10)
            self.assertEqual(proc.returncode,0,proc.stdout+proc.stderr)
            self.assertIn('saved to ',proc.stdout)
            self.assertIn('CLI_FINALIZED',out.read_text())

    def test_runtime_error_remains_failure_after_clean_cli_exit(self):
        async def probe():
            return await run_job(b'local n=nil; n()',engine='envlog',timeout=10)
        import asyncio
        result=asyncio.run(probe())
        self.assertFalse(result.ok)
        self.assertNotEqual(result.status,'finished')


class ContentIdTests(unittest.TestCase):
    def probe(self, source):
        with tempfile.TemporaryDirectory() as td:
            inp, out = Path(td)/'input.lua', Path(td)/'output.lua'
            inp.write_text(source+'\nprint("CONTENTID_OK")')
            proc = subprocess.run([str(ROOT/'lune'), 'run', str(ROOT/'main.luau'), str(inp), str(out)],
                                  cwd=ROOT, env={**os.environ, 'CATLOG_HTTP': 'off'},
                                  capture_output=True, text=True, timeout=20)
            log = proc.stdout+proc.stderr
            self.assertEqual(proc.returncode, 0, log)
            self.assertNotIn('COROUTINE ERROR:', log)
            self.assertIn('CONTENTID_OK', log)
            return out.read_text()

    def test_surface_all_map_defaults_are_empty_strings(self):
        self.probe('''local s=Instance.new("SurfaceAppearance")
for _,key in ipairs({"ColorMap","NormalMap","RoughnessMap","MetalnessMap","TexturePack"}) do
 assert(typeof(s[key])=="string", key.." type")
 assert(s[key]=="",key.." default")
end''')

    def test_surface_assignment_and_instance_isolation(self):
        self.probe('''local s=Instance.new("SurfaceAppearance")
s.ColorMap="rbxassetid://123"
assert(s.ColorMap=="rbxassetid://123")
assert(Instance.new("SurfaceAppearance").ColorMap=="")
s.ColorMap="";assert(s.ColorMap=="")''')

    def test_surface_rejects_non_string_contentid(self):
        self.probe('''local s=Instance.new("SurfaceAppearance")
for _,value in ipairs({123,true,{},Instance.new("Folder")}) do
 local ok=pcall(function() s.ColorMap=value end)
 assert(not ok)
 assert(s.ColorMap=="")
end
assert(not pcall(function() s.NormalMap=nil end))''')

    def test_inherited_contentids_are_not_instance_proxies(self):
        self.probe('''local mesh=Instance.new("MeshPart")
assert(typeof(mesh.MeshId)=="string" and mesh.MeshId=="")
local decal=Instance.new("Decal")
assert(typeof(decal.Texture)=="string" and decal.Texture=="")''')
