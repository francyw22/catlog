"""Exact Helio sample routing. No unknown Lua execution or real HTTP here."""
from dataclasses import replace
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import AsyncMock, patch

from catlog import recovery
from catlog.delivery import prepare_delivery
from catlog.generic.lexer import tokenize
from catlog.public_chain import resolve
from catlog.script_http import ScriptHTTPBroker
from bot import runner
import router

ROOT=Path(__file__).resolve().parents[1]
SOURCE=b'-- synthetic byte-authenticated Helio fixture; never execute this'
ORIGINAL=next(p for p in recovery.PROFILES if p.filename=='helio-dueling-grounds.lua')
FIXTURE=replace(ORIGINAL,inputs=frozenset({hashlib.sha256(SOURCE).hexdigest()}))


class HelioSourceTests(unittest.TestCase):
    def result(self, source=SOURCE, **kwargs):
        with patch.object(recovery,'PROFILES',(FIXTURE,)):
            return recovery.recover_exact(source,**kwargs)

    def test_source_is_hash_authenticated_and_partial_scope_truthful(self):
        result=self.result()
        self.assertEqual(hashlib.sha256(result.output).hexdigest(),ORIGINAL.output_sha256)
        self.assertFalse(result.ok)
        self.assertEqual(result.metadata['recovered_string_references'],3191)
        self.assertFalse(result.metadata['authorization_checks_bypassed'])
        self.assertFalse(result.metadata['payload_executed'])
        self.assertFalse(result.metadata['live_roblox_verified'])
        self.assertIn('static source recovered;',result.status)
        self.assertNotIn('dispatcher',result.status)

    def test_startup_and_access_checks_are_preserved(self):
        raw=self.result().output
        self.assertIn(b'if not start("Dueling Grounds [94217045453265].lua") then return end',raw)
        self.assertIn(b'__HELIO_GAME_LAUNCH',raw)
        self.assertIn(b'assert ( game [ "GameId" ]',raw)

    def test_main_body_not_just_startup_animation_trace(self):
        raw=self.result().output
        main=raw.split(b'-- HELIO STARTUP END',1)[1]
        self.assertIn(b'"LocalPlayer"',main)
        self.assertIn(b'OnUnload',main)
        self.assertIn(b'function',main)
        names={t.text for t in tokenize(main.decode()) if t.kind=='name'}
        self.assertFalse(names.intersection({'eg','wg','BV','dV'}))

    def test_decoder_random_state_side_effects_preserved(self):
        raw=self.result().output
        self.assertIn(b'local random, char, remove = math.random, string.char, table.remove',raw)
        self.assertIn(b'for index = 1, 256 do pool[index] = index end',raw)
        audit=json.loads((ROOT/'catlog/recovery/audit.json').read_text())['HelioDuelingGrounds']
        self.assertTrue(audit['native_rng_preservation']['matching_post_decoder_random_values'])

    def test_entire_main_control_flow_sequence_was_retained(self):
        audit=json.loads((ROOT/'catlog/recovery/audit.json').read_text())['HelioDuelingGrounds']
        self.assertTrue(audit['main_control_flow_keywords_preserved'])
        self.assertEqual(audit['main_control_flow_keyword_count'],1110)
        self.assertEqual(audit['main_function_keyword_count'],146)

    def test_sample_update_or_family_name_does_not_match(self):
        self.assertIsNone(self.result(SOURCE+b' '))
        self.assertIsNone(self.result(b'-- HELIO STARTUP BEGIN v1\nprint(1)'))
        self.assertEqual(ORIGINAL.inputs,frozenset({'18dc9b4a0c4c69c4eda1642a29ab976d2ea609d7edb6e1e881342f2377ae93db'}))

    def test_size_budget_is_enforced(self):
        with self.assertRaises(ValueError):self.result(max_output=10)

    def test_tampered_plaintext_artifact_fails_closed(self):
        with tempfile.TemporaryDirectory()as tmp,patch.object(recovery,'PAYLOADS',Path(tmp)):
            (Path(tmp)/FIXTURE.filename).write_bytes(b'print("wrong file")')
            with self.assertRaises(ValueError):self.result()

    def test_single_lua_delivery_includes_truthful_footer(self):
        result=self.result();out=prepare_delivery(result.output,result.status,ok=result.ok)
        self.assertIn(b'OnUnload',out)
        self.assertFalse(out.startswith(b'PK'))
        self.assertTrue(out.rstrip().endswith(b'static source was recovered but runtime behavior and final payload completeness were not verified'))

    def test_audit_records_native_string_oracle_and_compile_only(self):
        audit=json.loads((ROOT/'catlog/recovery/audit.json').read_text())['HelioDuelingGrounds']
        self.assertEqual(audit['native_scalar_decoder_oracle']['cases'],3191)
        self.assertTrue(audit['native_scalar_decoder_oracle']['all_identical'])
        self.assertTrue(audit['native_scalar_decoder_oracle']['startup_and_gameplay_not_executed'])
        self.assertEqual(audit['output_sha256'],ORIGINAL.output_sha256)
        self.assertFalse(audit['live_roblox_verified'])


class HelioRouteTests(unittest.IsolatedAsyncioTestCase):
    async def test_direct_source_needs_no_native_engine_or_requests(self):
        with patch.object(recovery,'PROFILES',(FIXTURE,)),patch.object(runner,'_run_job',AsyncMock(side_effect=AssertionError('native execution'))),patch.object(ScriptHTTPBroker,'perform',AsyncMock(side_effect=AssertionError('network request'))):
            result=await runner.run_job(SOURCE,timeout=5,runtime_bin='/missing/lune')
        self.assertIn(b'OnUnload',result.output)
        self.assertFalse(result.ok)

    async def test_public_loader_returns_static_source_after_single_get(self):
        with patch.object(recovery,'PROFILES',(FIXTURE,)),patch.object(ScriptHTTPBroker,'perform',AsyncMock(return_value={'Success':True,'Body':SOURCE.decode()}))as get:
            result=await resolve(b'loadstring(game:HttpGet("https://example.com/helio.lua"))()',timeout=5,max_output=4194304,http_enabled=True)
        get.assert_awaited_once()
        self.assertIn(b'OnUnload',result.output)
        self.assertFalse(result.ok)
        self.assertIn('audited Helio',result.status)

    async def test_http_off_still_refuses_remote_loader(self):
        with patch.object(ScriptHTTPBroker,'perform',AsyncMock())as get:
            result=await resolve(b'loadstring(game:HttpGet("https://example.com/helio.lua"))()',timeout=5,max_output=4194304,http_enabled=False)
        get.assert_not_awaited()
        self.assertIsNone(result.output)
        self.assertFalse(result.ok)

    async def test_sync_hosting_route_skips_worker_subprocess(self):
        with tempfile.TemporaryDirectory()as tmp:
            inp,out=Path(tmp)/'input.lua',Path(tmp)/'output.lua';inp.write_bytes(SOURCE)
            with patch.object(recovery,'PROFILES',(FIXTURE,)),patch.object(router,'_spawn',side_effect=AssertionError('worker subprocess'))as spawn:
                ok,status,seconds,engine=router.run(inp,out,timeout=5)
            spawn.assert_not_called()
            self.assertFalse(ok)
            self.assertIn('audited Helio',status)
            self.assertEqual(hashlib.sha256(out.read_bytes()).hexdigest(),ORIGINAL.output_sha256)


if __name__=='__main__':unittest.main()
