"""Roblox-like grapheme checks; not a claim of exact Studio equivalence."""
import asyncio
import importlib.util
from pathlib import Path
import subprocess
import tempfile
from types import SimpleNamespace
import unittest

from bot.runner import engine_problem, run_job

ROOT = Path(__file__).resolve().parents[1]
LUNE = ROOT / 'lune'
spec = importlib.util.spec_from_file_location('catmio_grapheme_worker', ROOT / 'bot.py')
legacy = importlib.util.module_from_spec(spec)
spec.loader.exec_module(legacy)


class GraphemeConformanceTests(unittest.TestCase):
    def require_lune(self):
        if not LUNE.is_file():
            self.skipTest('Lune unavailable')

    def test_official_unicode_15_1_grapheme_break_cases(self):
        self.require_lune()
        run = subprocess.run([str(LUNE), 'run', 'tests/grapheme-conformance.luau'],
                             cwd=ROOT, capture_output=True, text=True, timeout=60)
        self.assertEqual(run.returncode, 0, run.stdout + run.stderr)
        self.assertIn('1187 cases; 0 failed', run.stdout)

    def test_compound_and_extra_checks_through_sandbox(self):
        self.require_lune()
        with tempfile.TemporaryDirectory() as tmp:
            result = Path(tmp) / 'result.lua'
            proc = subprocess.run([str(LUNE), 'run', 'main.luau',
                                   'tests/fixtures/grapheme-regression.luau', str(result)],
                                  cwd=ROOT, capture_output=True, text=True, timeout=30)
            self.assertEqual(proc.returncode, 0, proc.stdout + proc.stderr)
            self.assertNotIn('COROUTINE ERROR', proc.stdout)
            self.assertIn('print("graphemes and compound checks passed")', result.read_text())


class BotGraphemeTests(unittest.IsolatedAsyncioTestCase):
    async def test_user_probe_via_l_codeblock(self):
        source = (ROOT / 'tests/fixtures/compound-user-probe.luau').read_text()
        message = SimpleNamespace(content='.l ```\n' + source + '\n```',
                                  attachments=[], reference=None,
                                  author=SimpleNamespace(bot=False),
                                  channel=SimpleNamespace(id=123))
        jobs = await legacy.gather_jobs(message)
        self.assertEqual(len(jobs), 1)
        code = await legacy.fetch_source(jobs[0])
        with tempfile.TemporaryDirectory() as tmp:
            inp, out = Path(tmp)/'input.lua', Path(tmp)/'out.lua'
            inp.write_text(code)
            ok, why, _, _ = await asyncio.to_thread(legacy._dump_blocking, inp, out, 'envlog')
            self.assertTrue(ok, why)
            self.assertIn('print("pass")', out.read_text())
            self.assertNotIn('print("dtc")', out.read_text())

    async def test_isolated_runner_stages_unicode_module(self):
        if engine_problem():
            self.skipTest('engine unavailable')
        source = (ROOT / 'tests/fixtures/compound-user-probe.luau').read_bytes()
        result = await run_job(source, timeout=30)
        self.assertTrue(result.ok, result.status)
        self.assertIn(b'print("pass")', result.output)
        self.assertNotIn(b'print("dtc")', result.output)
