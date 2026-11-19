"""Never label a trace or an unlifted VM block as recovered source."""
import contextlib
import io
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from types import SimpleNamespace
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'catlog'))
import engine
from bot.detector import best


def banner(version):
    return f'-- This file was protected using Luraph Obfuscator v{version} [https://lura.ph/]\nreturn 1'


class SourceClaimsTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.output = str(Path(self.tmp.name) / 'result.lua')
        self.args = SimpleNamespace(timeout=30, budget=20, input_text=None, executor=None)

    def call(self, source, code, stderr=''):
        commands = []
        def fake_run(cmd, **kwargs):
            commands.append(cmd)
            Path(cmd[cmd.index('-o') + 1]).write_text(code)
            return subprocess.CompletedProcess(cmd, 0, '', stderr)
        with patch.object(engine.shutil, 'which', return_value='/node'), \
             patch.object(engine.subprocess, 'run', side_effect=fake_run), \
             patch.object(engine, '_parses_luau', return_value=True), \
             contextlib.redirect_stderr(io.StringIO()), contextlib.redirect_stdout(io.StringIO()):
            result = engine.luraph_source(source, 'unused.lua', self.output, self.args)
        return result, commands

    def test_v15_2_never_goes_to_source_lifter(self):
        with patch.object(engine.subprocess, 'run') as run:
            path, reason = engine.luraph_source(banner('15.2'), 'unused.lua', self.output, self.args)
        self.assertIsNone(path)
        self.assertIn('not supported', reason)
        run.assert_not_called()
        self.assertFalse(Path(self.output).exists())

    def test_unknown_version_is_not_assumed_v15(self):
        source = 'return setmetatable({[1]=bit32.band},{}):run()'
        with patch.object(engine.subprocess, 'run') as run:
            path, reason = engine.luraph_source(source, 'unused.lua', self.output, self.args)
        self.assertIsNone(path)
        self.assertIn('version is unknown', reason)
        run.assert_not_called()

    def test_supported_lift_uses_validated_route(self):
        (path, reason), calls = self.call(banner('15.1'), 'print("hello")\n')
        self.assertEqual((path, reason), (self.output, None))
        self.assertEqual(calls[0][calls[0].index('--plugin') + 1], 'luraph_v15')
        self.assertEqual(Path(path).read_text(), 'print("hello")\n')

    def test_fallback_trace_is_not_presented_as_source(self):
        (path, reason), _ = self.call(banner('15.1'), 'print("trace")',
                                      '[!] devirtualization produced no output; writing behaviour trace')
        self.assertIsNone(path)
        self.assertIn('behavior trace', reason)
        self.assertFalse(Path(self.output).exists())

    def test_incomplete_lifts_are_not_presented_as_source(self):
        for code in ['error("devirt: unlifted block")',
                     'error("Luraph runtime function, not devirtualized")']:
            with self.subTest(code=code):
                (path, reason), _ = self.call(banner('15.1'), code)
                self.assertIsNone(path)
                self.assertIn('unlifted blocks', reason)
                self.assertFalse(Path(self.output).exists())

    def test_aztupbrew_identified_separately_from_ironbrew(self):
        src = '--[[ AztupBrew(Fork of IronBrew2): obfuscation; Version 2.7.2 ]]'
        hit, _ = best(src)
        self.assertEqual(hit.obfuscator, 'aztupbrew')
        self.assertIn('not currently supported', hit.output)


if __name__ == '__main__':
    unittest.main()
