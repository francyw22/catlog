"""Packer identification warns about uncertainty without filtering source/output."""
import asyncio
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import router
from bot import runner

ROOT=Path(__file__).resolve().parents[1]

class PackedStatusTests(unittest.TestCase):
 def test_orvyn_header_warns_without_dropping_trace(self):
  with tempfile.TemporaryDirectory() as tmp, patch.dict(os.environ, {'CATLOG_HTTP':'off'}):
   src, output=Path(tmp)/'case.luau',Path(tmp)/'out.lua'
   src.write_text('-- This script was protected by Orvyn [ test ]\nprint("alpha")\nprint("alpha")\nprint("omega")\n')
   ok,reason,_,_=router.run(src,output,engine='envlog',timeout=20)
   self.assertFalse(ok)
   self.assertIn('completeness could not be verified',reason)
   trace=output.read_text()
   self.assertEqual(trace.count('print("alpha")'),2)
   self.assertIn('print("omega")',trace)
   self.assertNotIn('UNVERIFIED PACKED TRACE',trace)
 def test_signature_in_string_does_not_trigger(self):
  with tempfile.TemporaryDirectory() as tmp, patch.dict(os.environ, {'CATLOG_HTTP':'off'}):
   src, output=Path(tmp)/'case.luau',Path(tmp)/'out.lua'
   src.write_text('print("-- This script was protected by Orvyn [ test ]")\n')
   ok,reason,_,_=router.run(src,output,engine='envlog',timeout=20)
   self.assertTrue(ok,reason)

class PackedRunnerStatusTests(unittest.IsolatedAsyncioTestCase):
 async def test_runner_retains_output_but_does_not_claim_success(self):
  with patch.dict(os.environ, {'CATLOG_HTTP':'off'}):
   result=await runner.run_job(b'-- This script was protected by Orvyn [ test ]\nprint("alpha")\nprint("omega")',timeout=20)
  self.assertFalse(result.ok)
  self.assertIn('completeness could not be verified',result.status)
  self.assertIn(b'print("alpha")',result.output)
  self.assertIn(b'print("omega")',result.output)
  self.assertNotIn(b'UNVERIFIED PACKED TRACE',result.output)
