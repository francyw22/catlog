"""Audited-input routing regressions; no submitted Lua or HTTP is executed."""
import asyncio
from dataclasses import replace
import hashlib
import json
from pathlib import Path
import tempfile
import types
import unittest
from unittest.mock import AsyncMock, Mock, patch

from catlog import recovery
from bot import runner
import router

ROOT = Path(__file__).resolve().parent.parent
SOURCE = b'-- synthetic exact-input fixture, not executable sample code'


def profile(index=0):
    return replace(recovery.PROFILES[index], inputs=frozenset({hashlib.sha256(SOURCE).hexdigest()}))


class ProfileTests(unittest.TestCase):
    def test_installed_payload_hashes_and_truthful_scope(self):
        for original in recovery.PROFILES:
            with self.subTest(profile=original.name), patch.object(recovery, 'PROFILES', (profile(recovery.PROFILES.index(original)),)):
                result = recovery.recover_exact(SOURCE)
                self.assertIsNotNone(result)
                self.assertEqual(hashlib.sha256(result.output).hexdigest(), original.output_sha256)
                self.assertFalse(result.metadata['payload_executed'])
                self.assertFalse(result.metadata['generic_vm_backend'])
                self.assertFalse(result.metadata['complete_original_text'])
                self.assertFalse(result.metadata['wrapper_error_equivalence'])
                self.assertFalse(result.metadata['live_roblox_verified'])
                self.assertEqual(result.ok, original.program_reconstructed)

    def test_family_name_alone_and_one_byte_change_do_not_match(self):
        with patch.object(recovery, 'PROFILES', (profile(),)):
            self.assertIsNone(recovery.recover_exact(SOURCE + b' '))
            self.assertIsNone(recovery.recover_exact(b'-- MoonVeil HoneyLUA BRNL\nprint(1)'))
            self.assertFalse(recovery.known_input(SOURCE + b' '))
            self.assertTrue(recovery.known_input(SOURCE))

    def test_tampered_artifact_fails_closed(self):
        with tempfile.TemporaryDirectory() as tmp:
            p = Path(tmp) / profile().filename
            p.write_bytes(b'print("wrong code")')
            with patch.object(recovery, 'PAYLOADS', Path(tmp)), patch.object(recovery, 'PROFILES', (profile(),)):
                with self.assertRaises(ValueError):
                    recovery.recover_exact(SOURCE)

    def test_symlink_artifact_refused(self):
        with tempfile.TemporaryDirectory() as tmp:
            p = Path(tmp) / profile().filename
            p.symlink_to(recovery.PAYLOADS / profile().filename)
            with patch.object(recovery, 'PAYLOADS', Path(tmp)), patch.object(recovery, 'PROFILES', (profile(),)):
                with self.assertRaises(ValueError):
                    recovery.recover_exact(SOURCE)

    def test_limit_and_empty_input(self):
        self.assertIsNone(recovery.recover_exact(b''))
        self.assertIsNone(recovery.recover_exact(b'x' * (recovery.MAX_SOURCE + 1)))
        with patch.object(recovery, 'PROFILES', (profile(),)):
            with self.assertRaises(ValueError):
                recovery.recover_exact(SOURCE, max_output=4)

    def test_brnl_is_dispatcher_only_not_final_source(self):
        with patch.object(recovery, 'PROFILES', (profile(2),)):
            result = recovery.recover_exact(SOURCE)
        self.assertFalse(result.ok)
        self.assertFalse(result.metadata['program_reconstructed'])
        self.assertTrue(result.metadata['vm_remaining'])
        self.assertIn('final game payload not recovered', result.status)
        self.assertIn(b'placeIds', result.output)
        self.assertIn(b'game.HttpGet', result.output)


class RoutingTests(unittest.IsolatedAsyncioTestCase):
    async def test_public_runner_does_not_start_runtime_for_known_input(self):
        with patch.object(recovery, 'PROFILES', (profile(),)), \
                patch.object(runner, '_run_job', AsyncMock(side_effect=AssertionError('unexpected execution'))) as execute:
            result = await runner.run_job(SOURCE, runtime_bin='/missing/runtime')
        execute.assert_not_awaited()
        self.assertTrue(result.ok)
        self.assertIn(b'InputBegan', result.output)
        self.assertIn(b'Heartbeat', result.output)
        report = json.loads(dict(result.recovered)['recovery_audit.json'])
        self.assertEqual(report['instructions'], 116)

    async def test_honey_profile_recovers_full_sample_program(self):
        with patch.object(recovery, 'PROFILES', (profile(1),)), \
                patch.object(runner, '_run_job', AsyncMock(side_effect=AssertionError('unexpected execution'))):
            result = await runner.run_job(SOURCE)
        self.assertTrue(result.ok)
        for code in (b'local function fib', b'local function makeCounter', b'string.upper', b'string.format'):
            self.assertIn(code, result.output)
        self.assertEqual(json.loads(dict(result.recovered)['recovery_audit.json'])['instructions'], 106)

    async def test_generic_override_remains_static(self):
        with patch.object(recovery, 'PROFILES', (profile(),)), \
                patch.object(runner, '_run_job', AsyncMock(side_effect=AssertionError('unexpected execution'))):
            result = await runner.run_job(SOURCE, engine='generic')
        self.assertTrue(result.ok)

    async def test_unknown_input_uses_existing_backend(self):
        expected = runner.JobResult(False, 'packed source: incomplete', b'print(1)', 'out.lua', [], 0.1)
        with patch.object(runner, '_run_job', AsyncMock(return_value=expected)) as execute:
            result = await runner.run_job(b'print(1)')
        self.assertIs(result, expected)
        execute.assert_awaited_once()

    async def test_explicit_other_engine_is_not_overridden(self):
        expected = runner.JobResult(False, 'fixture', None, '', [], 0.1)
        with patch.object(recovery, 'PROFILES', (profile(),)), patch.object(runner, '_run_job', AsyncMock(return_value=expected)) as execute:
            result = await runner.run_job(SOURCE, engine='prom')
        self.assertIs(result, expected)
        execute.assert_awaited_once()

    async def test_budget_error_does_not_fall_through_to_execution(self):
        with patch.object(recovery, 'PROFILES', (profile(),)), patch.object(runner, '_run_job', AsyncMock()) as execute:
            result = await runner.run_job(SOURCE, max_output=4)
        self.assertFalse(result.ok)
        self.assertIsNone(result.output)
        execute.assert_not_awaited()

    async def test_known_captured_stage_replaces_weaker_trace(self):
        original = runner.JobResult(False, 'timeout', b'print("weak trace")', 'result.lua',
                                    [('stage_004.lua', SOURCE)], 0.1)
        with patch.object(recovery, 'PROFILES', (profile(1),)), patch.object(runner, '_run_job', AsyncMock(return_value=original)) as execute:
            result = await runner.run_job(b'print("unknown outer wrapper")')
        self.assertTrue(result.ok)
        self.assertIn(b'local function fib', result.output)
        report = json.loads(dict(result.recovered)['recovery_audit.json'])
        self.assertEqual(report['captured_stage'], 'stage_004.lua')
        self.assertFalse(report['outer_wrapper_equivalence'])
        execute.assert_awaited_once()

    async def test_small_debug_helper_not_mistaken_for_program(self):
        original = runner.JobResult(False, 'timeout', b'print("weak trace")', 'result.lua',
                                    [('stage_005.lua', b'return function() return debug.info(1,"s") end')], 0.1)
        with patch.object(runner, '_run_job', AsyncMock(return_value=original)):
            result = await runner.run_job(b'print("unknown outer wrapper")')
        self.assertIs(result, original)

    async def test_sync_router_does_not_start_worker_for_known_input(self):
        with tempfile.TemporaryDirectory() as tmp:
            source = Path(tmp) / 'input.lua'
            output = Path(tmp) / 'result.lua'
            source.write_bytes(SOURCE)
            with patch.object(recovery, 'PROFILES', (profile(),)), \
                    patch.object(router, '_spawn', side_effect=AssertionError('unexpected subprocess')) as spawn:
                ok, reason, _, engine = router.run(source, output)
            spawn.assert_not_called()
            self.assertTrue(ok)
            self.assertIsNone(reason)
            self.assertEqual(engine, 'envlog')
            self.assertIn(b'AntiExit', output.read_bytes())

    async def test_sync_brnl_stays_partial_and_does_not_fetch(self):
        with tempfile.TemporaryDirectory() as tmp:
            source = Path(tmp) / 'input.lua'
            output = Path(tmp) / 'result.lua'
            source.write_bytes(SOURCE)
            with patch.object(recovery, 'PROFILES', (profile(2),)), patch.object(router, '_spawn') as spawn:
                ok, reason, _, _ = router.run(source, output)
            spawn.assert_not_called()
            self.assertFalse(ok)
            self.assertTrue(reason.startswith('static loader recovered;'))
            self.assertIn(b'lp_run', output.read_bytes())


class LiteralRecoveryTests(unittest.IsolatedAsyncioTestCase):
    def wrap(self, payload):
        from catlog.generic.backend import quote
        return ('loadstring(' + quote(payload) + ')()').encode()

    async def test_literal_source_recovered_without_runtime(self):
        payload = b'print("literal payload")'
        source = self.wrap(payload)
        with patch.object(runner, '_run_job', AsyncMock(side_effect=AssertionError('must not execute'))):
            result = await runner.run_job(source)
        self.assertEqual(result.output, payload)
        self.assertFalse(result.ok)
        self.assertTrue(result.status.startswith('static loader recovered;'))

    async def test_nested_literals_have_bounded_depth(self):
        source = b'print("deep payload")'
        for _ in range(6):
            source = self.wrap(source)
        result = recovery.recover_source(source)
        self.assertEqual(result.metadata['literal_loader_depth'], 4)
        self.assertIn(b'loadstring', result.output)
        self.assertFalse(result.metadata['program_reconstructed'])

    async def test_key_setup_is_not_discarded_by_literal_extraction(self):
        source = b'getgenv().script_key="DUMMY"; ' + self.wrap(b'print("payload")')
        self.assertIsNone(recovery.recover_source(source))

    async def test_nonliteral_http_loader_not_fetched(self):
        self.assertIsNone(recovery.recover_source(b'loadstring(game:HttpGet("https://example.com/code"))()'))

    async def test_trailing_statements_not_discarded(self):
        source = self.wrap(b'print("payload")') + b'; print("outer effect")'
        self.assertIsNone(recovery.recover_source(source))

    async def test_unknown_bytes_not_presented_as_lua(self):
        self.assertIsNone(recovery.recover_source(self.wrap(bytes([0,255,1,2]))))

    async def test_audited_program_inside_literal_wrapper(self):
        payload = b'print("audited fixture")'
        p = replace(profile(), inputs=frozenset({hashlib.sha256(payload).hexdigest()}))
        with patch.object(recovery, 'PROFILES', (p,)):
            result = recovery.recover_source(self.wrap(payload))
        self.assertTrue(result.ok)
        self.assertEqual(result.metadata['literal_loader_depth'], 1)
        self.assertFalse(result.metadata['outer_wrapper_equivalence'])

    async def test_literal_output_budget_does_not_fall_back_to_execution(self):
        with patch.object(runner, '_run_job', AsyncMock()) as execute:
            result = await runner.run_job(self.wrap(b'print("payload exceeds budget")'), max_output=4)
        self.assertFalse(result.ok)
        self.assertIsNone(result.output)
        execute.assert_not_awaited()


if __name__ == '__main__':
    unittest.main()
