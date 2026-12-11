"""Footer and packed-bootstrap regressions; never execute submitted Lua."""
import ast
import json
from pathlib import Path
import tempfile
import types
import unittest
from unittest.mock import patch

from catlog.delivery import FOOTER, failure_reason, prepare_delivery, strip_unused_packed_prefix
from catlog.output import BANNER
from bot import runner
import router

ROOT = Path(__file__).resolve().parents[1]
PACKED = b'ANTI!!' + b'x' * 200
BOOT = b'local buf = buffer.fromstring("' + PACKED + b'")\ndebug.traceback()\n'
NIL = 'script error: attempt to call a nil value'


class FooterTests(unittest.TestCase):
    def setUp(self):
        self.clean = patch('catlog.delivery.prepare_output', side_effect=lambda data, status:data)
        self.clean.start()
        self.addCleanup(self.clean.stop)

    def test_partial_code_first_actual_error_last(self):
        code = b'local x = 1\nprint(x)\n'
        result = prepare_delivery(code, NIL, ok=False)
        self.assertTrue(result.startswith(code))
        self.assertEqual(result.splitlines()[-1], (FOOTER + 'attempt to call a nil value').encode())
        self.assertEqual(result.count(FOOTER.encode()), 1)

    def test_complete_source_has_no_footer(self):
        code = b'print("complete")\n'
        self.assertEqual(prepare_delivery(code, 'finished', ok=True), code)

    def test_no_source_still_produces_valid_lua_comments(self):
        result = prepare_delivery(None, NIL, ok=False)
        self.assertTrue(result.startswith(BANNER.encode()))
        self.assertTrue(all(not line.strip() or line.startswith(b'--') for line in result.splitlines()))
        self.assertTrue(result.rstrip().endswith((FOOTER + 'attempt to call a nil value').encode()))

    def test_comment_only_no_success_claim(self):
        result = prepare_delivery(b'-- header only\n', 'finished', ok=True)
        self.assertIn(FOOTER.encode(), result)
        self.assertIn(b'no recoverable source was observed', result)

    def test_clouthub_style_bootstrap_becomes_timeout_footer_only(self):
        raw = BANNER.encode() + b'\n' + BOOT + b'-- timed out after 20s\n'
        result = prepare_delivery(raw, 'execution stopped; the trace is incomplete', ok=False)
        self.assertNotIn(PACKED, result)
        self.assertNotIn(b'buffer.fromstring', result)
        self.assertNotIn(b'debug.traceback', result)
        self.assertEqual(result.splitlines()[-1], (FOOTER + 'execution time limit reached (20s)').encode())

    def test_dead_packed_prefix_removed_but_recovered_code_preserved(self):
        raw = BOOT + b'print("real recovered statement")\n'
        result = prepare_delivery(raw, NIL, ok=False)
        self.assertNotIn(PACKED, result)
        self.assertIn(b'print("real recovered statement")', result)
        self.assertEqual(result.splitlines()[-1], (FOOTER + 'attempt to call a nil value').encode())

    def test_complete_source_after_dead_prefix_has_no_failure_footer(self):
        result = prepare_delivery(BOOT + b'print("complete")\n', 'finished', ok=True)
        self.assertNotIn(PACKED, result)
        self.assertIn(b'print("complete")', result)
        self.assertNotIn(FOOTER.encode(), result)

    def test_bootstrap_only_never_marked_complete_by_exit_zero(self):
        result = prepare_delivery(BOOT, 'finished', ok=True)
        self.assertIn(b'only encrypted bootstrap data was observed', result)
        self.assertNotIn(PACKED, result)

    def test_live_buffer_reference_is_not_deleted(self):
        raw = BOOT + b'remote:FireServer(buf)\n'
        remaining, removed, has_code = strip_unused_packed_prefix(raw)
        self.assertFalse(removed)
        self.assertTrue(has_code)
        self.assertEqual(remaining, raw)

    def test_string_containing_loader_syntax_is_preserved(self):
        raw = b'print("local buf = buffer.fromstring(ANTI!!)")\n'
        result = prepare_delivery(raw, NIL, ok=False)
        self.assertTrue(result.startswith(raw))
        self.assertIn(b'buffer.fromstring(ANTI!!)', result)

    def test_plain_buffer_is_not_removed(self):
        raw = b'local buf = buffer.fromstring("plain data")\n'
        self.assertEqual(strip_unused_packed_prefix(raw), (raw, False, True))

    def test_continued_expressions_are_not_rewritten(self):
        for suffix in (b' + unknown()', b'\n and unknown()', b'\n(unknown)()', b'\n:method()'):
            raw = BOOT.split(b'\ndebug.traceback()')[0] + suffix
            with self.subTest(suffix=suffix):
                self.assertEqual(strip_unused_packed_prefix(raw), (raw, False, True))

    def test_multiple_dead_packed_buffers_removed(self):
        raw = BOOT.replace(b'buf', b'buf1', 1) + BOOT.replace(b'buf', b'buf2', 1) + b'print(1)\n'
        result = prepare_delivery(raw, NIL, ok=False)
        self.assertNotIn(PACKED, result)
        self.assertIn(b'print(1)', result)

    def test_unsafe_raw_status_is_not_echoed(self):
        secret = 'DUMMY_PRIVATE_VALUE'
        result = prepare_delivery(b'print(1)\n', '/home/private/' + secret + '\nprint("injection")', ok=False)
        self.assertNotIn(secret.encode(), result)
        self.assertNotIn(b'/home/', result)
        self.assertNotIn(b'injection', result)
        self.assertIn(FOOTER.encode(), result)

    def test_nil_reason_is_not_replaced_by_timeout_or_generic_text(self):
        reason = failure_reason('/tmp/hidden.lua:21: attempt to call a nil value')
        self.assertEqual(reason, 'attempt to call a nil value')

    def test_never_invents_nil_error_for_unknown_failure(self):
        result = prepare_delivery(None, 'unrecognized private exception', ok=False)
        self.assertNotIn(b'attempt to call a nil value', result)
        self.assertIn(b'exact reason is unavailable', result)

    def test_generic_normalized_vm_is_not_presented_as_recovered_source(self):
        result = prepare_delivery(b'return(function() local OBFUSCATED_VM_MARKER=1 end)()',
                                  'Generic static partial: VM recovery not verified', ok=False)
        self.assertNotIn(b'OBFUSCATED_VM_MARKER', result)
        self.assertIn(b'source VM was not devirtualized', result)

    def test_original_protected_loader_not_delivered_as_recovered_source(self):
        raw = b'-- This file was protected using AntiLua Obfuscator v13.9\nreturn(function() local OBFUSCATED_VM_MARKER=1 end)()'
        result = prepare_delivery(raw, 'static loader recovered; literal loader input only', ok=False)
        self.assertNotIn(b'OBFUSCATED_VM_MARKER', result)
        self.assertIn(b'remaining payload is still obfuscated', result)

    def test_real_error_retained_even_when_payload_is_still_obfuscated(self):
        raw = b'-- This file was protected using AntiLua Obfuscator v13.9\nreturn(function()end)()'
        result = prepare_delivery(raw, NIL, ok=False)
        self.assertTrue(result.rstrip().endswith((FOOTER + 'attempt to call a nil value').encode()))

    def test_compilation_failure_has_no_invalid_source(self):
        result = prepare_delivery(b'CRASH IN LOADSTR: INVALID_SCRIPT_FRAGMENT', 'script compilation failed', ok=False)
        self.assertNotIn(b'INVALID_SCRIPT_FRAGMENT', result)
        self.assertIn(b'script compilation failed', result)

    def test_error_message_is_an_inert_comment_not_executed_error_call(self):
        result = prepare_delivery(None, NIL, ok=False)
        self.assertNotIn(b'error(', result)
        self.assertTrue(result.splitlines()[-1].startswith(b'-- '))

    def test_source_engine_also_gets_last_line_failure(self):
        result = prepare_delivery(b'print(1)', NIL, ok=False, engine='prom')
        self.assertIn(b'print(1)', result)
        self.assertTrue(result.rstrip().endswith((FOOTER + 'attempt to call a nil value').encode()))

    def test_known_timeout_and_runtime_unavailable_reasons(self):
        self.assertEqual(failure_reason('the engine ran out of time'), 'execution time limit reached')
        self.assertEqual(failure_reason('Lune is not installed or executable'), 'the required runtime is unavailable or incompatible')
        self.assertNotIn('nil value', failure_reason('an event callback failed'))


class RoutingReasonTests(unittest.TestCase):
    def test_main_task_and_callback_errors_keep_safe_real_reason(self):
        for tag in ('COROUTINE ERROR:', 'TASK COROUTINE ERROR:', 'SIGNAL CALLBACK ERROR:'):
            status = runner._failure_reason(tag + ' /tmp/private.lua:18: attempt to call a nil value')
            self.assertEqual(status, NIL)

    def test_unsafe_error_detail_not_published(self):
        for tag in ('COROUTINE ERROR:', 'TASK COROUTINE ERROR:', 'SIGNAL CALLBACK ERROR:'):
            result = runner._failure_reason(tag + ' DUMMY_PRIVATE_VALUE')
            self.assertNotIn('DUMMY_PRIVATE_VALUE', result)

    def test_router_does_not_replace_real_nil_error_by_generic_incomplete(self):
        with tempfile.TemporaryDirectory() as tmp:
            source, output = Path(tmp)/'input.lua', Path(tmp)/'result.lua'
            source.write_bytes(b'print("synthetic fixture")')
            output.write_bytes(b'print("partial")')
            report = {'ok':False,'status':NIL,'seconds':0.1,'has_output':True}
            with patch.object(router, '_spawn', return_value=(0, 'CATLOG_JOB_RESULT ' + json.dumps(report))), \
                    patch.object(router.binpath, 'arch_problem', return_value=None), \
                    patch.object(router.lune_setup, '_loader_problem', return_value=None):
                ok, reason, _, _ = router.run(source, output)
            self.assertFalse(ok)
            self.assertEqual(reason, NIL)

    def test_router_keeps_timeout_with_partial_output(self):
        with tempfile.TemporaryDirectory() as tmp:
            source, output = Path(tmp)/'input.lua', Path(tmp)/'result.lua'
            source.write_bytes(b'print(1)')
            output.write_bytes(b'print("partial")')
            report = {'ok':False,'status':'the engine ran out of time','seconds':1,'has_output':True}
            with patch.object(router, '_spawn', return_value=(0, 'CATLOG_JOB_RESULT ' + json.dumps(report))), \
                    patch.object(router.binpath, 'arch_problem', return_value=None), \
                    patch.object(router.lune_setup, '_loader_problem', return_value=None):
                ok, reason, _, _ = router.run(source, output)
            self.assertFalse(ok)
            self.assertEqual(failure_reason(reason), 'execution time limit reached')

    def test_alternate_payload_helper_preserves_footer(self):
        tree = ast.parse((ROOT/'bot/main.py').read_text())
        helper = next(n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name=='_delivery_payload')
        helper.args.args[0].annotation=None
        helper.returns=None
        ns={'prepare_delivery':prepare_delivery}
        exec(compile(ast.Module(body=[helper],type_ignores=[]),'payload-only','exec'),ns)
        result=ns['_delivery_payload'](types.SimpleNamespace(output=b'print(1)',status=NIL,ok=False))
        self.assertTrue(result.rstrip().endswith((FOOTER+'attempt to call a nil value').encode()))


if __name__ == '__main__':
    unittest.main()
