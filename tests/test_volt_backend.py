"""Voltfuscator stage boundaries must never be confused with full recovery."""
from pathlib import Path
import os
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import router
from bot.runner import run_job
from bot.main import _delivery_payload
from catlog.engines import detect
from catlog.output import BANNER, failure_message
from catlog.redact import strip_comments
from catlog.volt.backend import unpack, identify, outer_strings, UnsupportedVolt, InvalidVolt
from catlog.orvyn.lexer import tokenize

ROOT = Path(__file__).resolve().parents[1]
SAMPLE = ROOT/'tests/fixtures/volt-8.1.lua'


class VoltTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.source = SAMPLE.read_text()
        cls.output, cls.metadata = unpack(cls.source)

    def test_stage_is_explicitly_partial(self):
        self.assertEqual(self.metadata['outer_strings'], 93)
        self.assertEqual(self.metadata['inner_lookups'], 97)
        self.assertTrue(self.metadata['vm_remaining'])
        self.assertFalse(self.metadata['complete_devirtualization'])
        self.assertFalse(self.metadata['payload_executed'])

    def test_only_banner_and_no_remaining_string_decoder_calls(self):
        self.assertEqual(self.output.splitlines()[0], BANNER)
        body = self.output.split('\n', 1)[1]
        self.assertEqual(strip_comments(body), body)
        tokens = tokenize(body)
        for i, token in enumerate(tokens[:-1]):
            self.assertFalse(token.text in ('Bh', 'db', 'Mc') and tokens[i+1].text == '(')
        self.assertNotIn('local aZ =', body)
        self.assertNotIn('ef = function', body)
        self.assertIn('while true do', body)  # VM is retained, never hidden in status.

    def test_equivalent_quotes_and_comments_match(self):
        tokens = tokenize(self.source)
        chosen = next(t for t in tokens if t.kind == 'string' and t.value == b'Voltfuscator: C052')
        source = self.source[:chosen.start] + "'Voltfuscator: C052'" + self.source[chosen.end:]
        self.assertEqual(identify('-- extra comment\n'+source)[0]['id'], self.metadata['profile'])

    def test_executable_changes_are_unsupported(self):
        with self.assertRaises(UnsupportedVolt):
            unpack(self.source+'; os.execute("never-run")')

    def test_control_literal_changes_are_unsupported(self):
        with self.assertRaises(UnsupportedVolt):
            unpack(self.source.replace('Voltfuscator: C052','Voltfuscator: changed',1))

    def test_bad_outer_authentication_is_rejected(self):
        tokens = [t for t in tokenize(self.source) if t.kind == 'string']
        token = tokens[29]
        text = token.text.replace('g<@Z1', 'h<@Z1', 1)
        self.assertNotEqual(text, token.text)
        source = self.source[:token.start]+text+self.source[token.end:]
        with self.assertRaises(InvalidVolt):
            unpack(source)

    def test_authenticated_outer_names_cannot_redirect_host_calls(self):
        _, literals = identify(self.source)
        outer = outer_strings(literals)
        outer[576048840] = b'loadstring'
        with patch('catlog.volt.backend.outer_strings', return_value=outer):
            with self.assertRaises(UnsupportedVolt):
                unpack(self.source)

    def test_outer_strings_match_independent_lua_reference(self):
        from lupa.lua51 import LuaRuntime
        _, literals = identify(self.source)
        decoded = outer_strings(literals)
        for key, expected in decoded.items():
            for seed in (0, 0xdb60**2):
                lua = LuaRuntime(encoding=None, unpack_returned_tuples=True, max_memory=16*1024*1024)
                lua.execute(b'os=nil;io=nil;require=nil;package=nil;python=nil')
                lua.globals()[b'__reference_literals'] = lua.table_from(literals)
                decoder, setter = lua.execute((ROOT/'tests/fixtures/volt-string-reference.lua').read_bytes())
                setter(seed)
                try:
                    actual = decoder(key)
                except Exception:
                    continue
                self.assertEqual(actual, expected)
                break
            else:
                self.fail('Reference could not authenticate an outer string')

    def test_compile_without_invoking_payload(self):
        compiler = os.environ.get('LUAU_COMPILE_BIN')
        if not compiler:
            self.skipTest('set LUAU_COMPILE_BIN for official Luau compilation')
        with tempfile.TemporaryDirectory() as td:
            p = Path(td)/'unpacked.luau'
            p.write_text(self.output)
            result = subprocess.run([compiler, str(p)], capture_output=True, timeout=30)
            self.assertEqual(result.returncode, 0, result.stdout+result.stderr)

    def test_bootstrap_metadata_preserved_without_vm_entry(self):
        from lupa.lua51 import LuaRuntime
        # This hook is restricted to the reviewed fixture's output. Return the
        # data-loader before bq, never invoking any VM handler or payload entry.
        original = 'return bq(bd, bQ, nil, {}, 0, 0X30, true, bp);'
        self.assertEqual(self.output.count(original), 1)
        source = self.output.replace(original, 'return {entry=bd,lookup=bQ,key=by};')
        lua = LuaRuntime(encoding=None, unpack_returned_tuples=True, register_eval=False,
                         register_builtins=False, max_memory=384*1024*1024)
        lua.execute(b'os=nil;io=nil;require=nil;package=nil;dofile=nil;loadfile=nil;python=nil')
        result = lua.execute(source.encode())
        proto = result[b'lookup'](result[b'entry'],lua.eval(b'function()end'),True,result[b'key'])
        # Independently extracted from the audited pre-unpacking data initializer.
        self.assertEqual((proto[3],proto[4],proto[5],proto[6],proto[9]),(0,48,True,3449,1056))

    def test_false_positive_string_is_not_selected(self):
        self.assertEqual(detect('print("File protected by Voltfuscator v8.1")'),'envlog')
        self.assertEqual(detect(self.source),'volt')


class VoltIntegrationTests(unittest.IsolatedAsyncioTestCase):
    async def test_worker_delivers_partial_not_success(self):
        # A different byte sequence must not inherit exact-specimen recovery.
        result = await run_job(b'-- whitespace-only variant\n'+SAMPLE.read_bytes(), timeout=30)
        self.assertFalse(result.ok)
        self.assertTrue(result.status.startswith('Voltfuscator partial:'))
        self.assertIn('VM remains',failure_message(result.status))
        self.assertIsNotNone(result.output)
        self.assertEqual(_delivery_payload(result),result.output)

    async def test_unknown_build_cannot_fall_back_to_tracer(self):
        source = SAMPLE.read_bytes()+b'\nprint("not-executed")'
        with patch('bot.runner._engine_cmd',side_effect=AssertionError('tracer must not run')):
            result = await run_job(source,engine='envlog',timeout=10)
        self.assertFalse(result.ok)
        self.assertIsNone(result.output)
        self.assertIn('unsupported',result.status)

    async def test_real_router_forced_envlog_still_selects_volt(self):
        import asyncio
        with tempfile.TemporaryDirectory() as td:
            output = Path(td)/'out.lua'
            ok,status,_,engine = await asyncio.to_thread(router.run,SAMPLE,output,engine='envlog',timeout=30)
            self.assertTrue(ok)
            self.assertEqual(engine,'volt')
            self.assertIsNone(status)
            self.assertTrue(output.is_file())
            from catlog.volt.recovered import OUTPUT_SHA256
            import hashlib
            self.assertEqual(hashlib.sha256(output.read_bytes()).hexdigest(), OUTPUT_SHA256)
