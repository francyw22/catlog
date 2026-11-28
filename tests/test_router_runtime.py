import os
from pathlib import Path
import struct
import tempfile
import unittest
from unittest.mock import patch

import router
from catlog import lune_setup


class RouterRuntimeTests(unittest.TestCase):
    def test_missing_container_path_uses_matching_bundled_lune(self):
        if not router._LUNE_EMBEDDED.is_file():
            self.skipTest('bundled Lune missing')
        with tempfile.TemporaryDirectory() as tmp:
            source = Path(tmp) / 'input.lua'
            out = Path(tmp) / 'out.lua'
            source.write_text('assert(2 + 2 == 4)\n')
            with patch.object(router, 'LUNE', '/opt/crock-bin/lune'), \
                 patch.object(Path, 'is_file', autospec=True, side_effect=lambda p: False if str(p) == '/opt/crock-bin/lune' else os.path.isfile(p)), \
                 self.assertLogs('catlog.router', level='WARNING'):
                ok, reason, _, _ = router.run(source, out, engine='envlog', timeout=30)
            self.assertTrue(ok, reason)
            self.assertIn(b'assert(true)', out.read_bytes())
            self.assertNotEqual(source.read_bytes(), out.read_bytes())

    def test_missing_explicit_path_does_not_silently_fallback(self):
        with tempfile.TemporaryDirectory() as tmp:
            source = Path(tmp) / 'input.lua'
            source.write_text('print(1)')
            with patch.object(router, 'LUNE', '/not-a-real-lune'):
                ok, reason, _, _ = router.run(source, Path(tmp)/'out.lua', engine='envlog')
            self.assertFalse(ok)
            self.assertIn('Lune is missing', reason)
            self.assertIn('LUNE_BIN', reason)

    def test_missing_mobile_path_does_not_use_incompatible_runtime(self):
        with tempfile.TemporaryDirectory() as tmp:
            source = Path(tmp) / 'input.lua'
            source.write_text('print(1)')
            with patch.object(router, 'LUNE', '/opt/crock-bin/lune'), \
                 patch.object(Path, 'is_file', autospec=True, side_effect=lambda p: False if str(p) == '/opt/crock-bin/lune' else os.path.isfile(p)), \
                 patch.object(router.binpath, 'arch_problem', return_value='built for wrong architecture'):
                ok, reason, _, _ = router.run(source, Path(tmp)/'out.lua', engine='envlog')
            self.assertFalse(ok)
            self.assertIn('Lune is missing', reason)

    def test_exec_missing_script_interpreter_is_clean_error(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            exe = root / 'lune'
            exe.write_text('#!/nonexistent/loader\n')
            exe.chmod(0o755)
            source = root / 'input.lua'
            source.write_text('print(1)')
            with patch.object(router, 'LUNE', exe):
                ok, reason, _, _ = router.run(source, root/'out.lua', engine='envlog')
            self.assertFalse(ok)
            self.assertIn('Unable to start', reason)
            self.assertNotIn(str(root), reason)

    def test_lune_stack_footer_is_not_the_user_error(self):
        log = 'error requiring module "./data": could not resolve child component "data"\n[Stack Begin]\n[Stack End]\n'
        reason = router._reason(log)
        self.assertIn('runtime files', reason)
        self.assertNotIn('[Stack End]', reason)
        self.assertNotIn('./data', reason)
        reason = router._reason('other error\n[Stack Begin]\n[Stack End]\n')
        self.assertIn('before producing a file', reason)
        self.assertNotIn('[Stack End]', reason)

    def test_external_timeout_recovers_only_new_partial_output(self):
        with tempfile.TemporaryDirectory() as tmp:
            source, out = Path(tmp)/'input.lua', Path(tmp)/'out.lua'
            source.write_text('print("start")')
            def timed_out_with_new_output(*args, **kwargs):
                out.write_text('-- partial\nprint("observed")\n')
                return None, 'timeout'
            with patch.object(router, '_spawn', side_effect=timed_out_with_new_output):
                ok, reason, _, _ = router.run(source, out, engine='envlog', timeout=5)
            self.assertFalse(ok)
            self.assertEqual(reason, router.INCOMPLETE_TRACE)
            self.assertTrue(out.exists())
            with patch.object(router, '_spawn', return_value=(None, 'timeout')):
                ok, reason, _, _ = router.run(source, out, engine='envlog', timeout=5)
            self.assertFalse(ok)
            self.assertEqual(reason, 'timeout')

    def test_internal_timeout_does_not_report_success(self):
        with tempfile.TemporaryDirectory() as tmp:
            source = Path(tmp) / 'input.lua'
            out = Path(tmp) / 'out.lua'
            source.write_text('print("start")')
            def fake_spawn(*args, **kwargs):
                out.write_text('-- banner\nprint("partial")\n-- timed out after 5s')
                return 0, 'saved to output'
            with patch.object(router, '_spawn', side_effect=fake_spawn):
                ok, reason, _, _ = router.run(source, out, engine='envlog', timeout=30)
            self.assertFalse(ok)
            self.assertEqual(reason, router.INCOMPLETE_TRACE)

    def test_coroutine_failure_is_not_reported_as_success(self):
        with tempfile.TemporaryDirectory() as tmp:
            source = Path(tmp) / 'input.lua'
            out = Path(tmp) / 'out.lua'
            source.write_text('print("start"); error("boom")')
            ok, reason, _, _ = router.run(source, out, engine='envlog', timeout=30)
            self.assertFalse(ok)
            self.assertEqual(reason, router.INCOMPLETE_TRACE)
            self.assertTrue(out.exists())

    def test_spawned_and_deferred_errors_are_not_success(self):
        for code in ('task.spawn(function() error("task boom") end)',
                     'task.defer(function() error("defer boom") end)'):
            with self.subTest(code=code), tempfile.TemporaryDirectory() as tmp:
                source, out = Path(tmp)/'input.lua', Path(tmp)/'out.lua'
                source.write_text(code)
                ok, reason, _, _ = router.run(source, out, engine='envlog', timeout=30)
                self.assertFalse(ok)
                self.assertEqual(reason, router.INCOMPLETE_TRACE)
                self.assertTrue(out.exists())

    def test_task_limit_is_not_success(self):
        with tempfile.TemporaryDirectory() as tmp:
            source, out = Path(tmp)/'input.lua', Path(tmp)/'out.lua'
            source.write_text('for i=1,55 do task.defer(function() print(i) end) end')
            ok, reason, _, _ = router.run(source, out, engine='envlog', timeout=30)
            self.assertFalse(ok)
            self.assertEqual(reason, router.INCOMPLETE_TRACE)

    def test_serializing_table_does_not_execute_its_callbacks(self):
        with tempfile.TemporaryDirectory() as tmp:
            source, out = Path(tmp)/'input.lua', Path(tmp)/'out.lua'
            source.write_text('local counter=0\n'
                              'local t={callback=function() counter+=1 end}\n'
                              'print(t)\n'
                              'assert(counter == 0, "serialization executed callback")\n')
            ok, reason, _, _ = router.run(source, out, engine='envlog', timeout=30)
            self.assertFalse(ok)
            self.assertEqual(reason, router.INCOMPLETE_TRACE)
            trace = out.read_text()
            self.assertIn('assert(true', trace)
            self.assertIn('body not observed', trace)

    def test_debug_info_invalid_argument_and_options(self):
        with tempfile.TemporaryDirectory() as tmp:
            source, out = Path(tmp)/'input.lua', Path(tmp)/'out.lua'
            source.write_text((Path(__file__).parent/'fixtures/debug-info-validation.luau').read_text())
            ok, reason, _, _ = router.run(source, out, engine='envlog', timeout=15)
            # The debug checks ran, but the tracer did not observe f's body;
            # do not report a function placeholder as a complete dump.
            self.assertFalse(ok)
            self.assertEqual(reason, router.INCOMPLETE_TRACE)
            trace = out.read_text()
            self.assertIn('print("ud")', trace)
            self.assertNotIn('task.wait()', trace)
            self.assertNotIn('error(', trace)

    def test_non_yielding_loop_timeout_recovers_checkpoint(self):
        with tempfile.TemporaryDirectory() as tmp:
            source, out = Path(tmp)/'input.lua', Path(tmp)/'out.lua'
            source.write_text('print("before loop"); while true do end')
            ok, reason, _, _ = router.run(source, out, engine='envlog', timeout=3)
            self.assertFalse(ok)
            self.assertEqual(reason, router.INCOMPLETE_TRACE)
            trace = out.read_text()
            self.assertTrue(trace.startswith('-- this file was generated by catmio | https://discord.gg/2aDSEyhcq\n'))
            self.assertNotIn('INCOMPLETE TRACE', trace)
            self.assertIn('print("before loop")', trace)

    def test_position_independent_elf_interpreter_is_parsed(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp)/'lune'
            head = bytearray(64)
            head[0:7] = b'\x7fELF\x02\x01\x01'
            struct.pack_into('<H', head, 16, 3) # ET_DYN: normal PIE binary
            struct.pack_into('<Q', head, 32, 64)
            struct.pack_into('<H', head, 54, 56)
            struct.pack_into('<H', head, 56, 1)
            ph = bytearray(56)
            struct.pack_into('<I', ph, 0, 3) # PT_INTERP
            struct.pack_into('<Q', ph, 8, 120)
            path.write_bytes(head + ph + b'/missing/ld.so\0')
            self.assertEqual(lune_setup._elf_interpreter(str(path)), '/missing/ld.so')
            self.assertIn('loader', lune_setup._loader_problem(path))


if __name__ == '__main__': unittest.main()
