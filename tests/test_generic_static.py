"""Generic extraction is data-only, bounded, and cannot claim VM recovery."""
import asyncio
import base64
import gzip
import hashlib
import json
import lzma
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import AsyncMock, patch
import zlib

from catlog.generic.backend import analyze, quote, decoded_forms, StaticLimit, MAX_INPUT
from catlog.generic.lexer import tokenize
from catlog.generic.chacha import block, extract
from catlog.generic.vmcontainer import parse
from catlog.engines import detect
from catlog.output import BANNER, prepare_output, failure_message
from catlog.redact import strip_comments
from bot import runner
import router

ROOT=Path(__file__).resolve().parents[1]
FIXTURE=ROOT/'tests/fixtures/generic-custom64-chacha.lua'


class StaticTests(unittest.TestCase):
    def test_every_byte_quote_roundtrip(self):
        data=bytes(range(256))*3
        self.assertEqual(tokenize(quote(data))[0].value,data)

    def test_only_banner_and_byte_equal_literals(self):
        source=b'-- noise\nlocal s="\\104\\101\\108\\108\\111--data" -- tail\nprint(s)'
        result=analyze(source)
        self.assertEqual(result.report['normalized_literals'],1)
        text=result.output.decode()
        self.assertEqual(text.splitlines()[0],BANNER)
        body=text.split('\n',1)[1]
        self.assertEqual(strip_comments(body),body)
        self.assertIn('hello--data',body)
        self.assertEqual([t.value for t in tokenize(source.decode()) if t.kind=='string'],
                         [t.value for t in tokenize(body) if t.kind=='string'])
        self.assertFalse(result.report['payload_executed'])
        self.assertFalse(result.report['complete_devirtualization'])
        self.assertEqual(prepare_output(result.output,'Generic static partial:'),result.output)

    def test_template_is_opaque_and_unicode_escape_supported(self):
        source='local t=`hello {"\\065"} -- data`\nlocal s="\\u{1F600}"'
        result=analyze(source.encode())
        self.assertIn('`hello {"\\065"} -- data`',result.output.decode())
        self.assertEqual([t.value for t in tokenize(result.output.decode()) if t.kind=='string'],
                         ['😀'.encode()])

    def test_long_strings_keep_newline_semantics(self):
        value=tokenize('[==[\r\nfirst\r\nlast]==]')[0].value
        self.assertEqual(value,b'first\nlast')

    def test_literal_loader_stages_are_separate_and_partial(self):
        value=b'print("hello")'
        source=('return loadstring('+quote(value)+')()').encode()
        result=analyze(source)
        self.assertEqual(result.report['literal_loader_stages'],1)
        self.assertIn(value,[v for _,v in result.artifacts])
        self.assertFalse(result.report['complete_devirtualization'])
        self.assertTrue(all(v['role']!='recovered-program' for v in result.report['artifacts']))

    def test_no_dynamic_call_or_wrapper_discard(self):
        for source in (b'loadstring(game:HttpGet("x"))()',b'print("side effect"); loadstring("return 1")()',
                       b'return loadstring("return 1", "chunk")()', b'return loadstring("return 1")(42)'):
            self.assertEqual(analyze(source).report['literal_loader_stages'],0)

    def test_multilayer_loader(self):
        value=b'print("hello")'
        inner=('return loadstring('+quote(value)+')()').encode()
        result=analyze(('loadstring('+quote(inner)+')()').encode())
        self.assertEqual(result.report['literal_loader_stages'],2)
        self.assertIn(value,[v for _,v in result.artifacts])

    def test_char_literals_extracted_not_rewritten(self):
        source=b'local string={char=function() return "not hi" end}; print(string.char(104,105))'
        result=analyze(source)
        self.assertIsNone(result.output)
        self.assertIn(b'hi',[v for _,v in result.artifacts])
        self.assertEqual(result.report['artifacts'][0]['role'],'unverified-candidate')

    def test_codec_set_and_compressed_layers(self):
        value=b'local msg = "hello"; print(msg)\n'*8
        inputs=[('hex',value.hex().encode()),('base64',base64.b64encode(value)),
                ('ascii85',base64.a85encode(value,adobe=True)),('gzip',gzip.compress(value)),
                ('zlib',zlib.compress(value)),('xz',lzma.compress(value))]
        for codec,data in inputs:
            with self.subTest(codec=codec): self.assertIn((codec,value),list(decoded_forms(data)))
        source=('local encoded='+quote(base64.b64encode(gzip.compress(value)))).encode()
        result=analyze(source)
        self.assertIn(value,[v for _,v in result.artifacts])

    def test_sotr_little_endian(self):
        value=b'SOTRabcd'
        encoded=b'SOTR>'
        for pos in range(0,len(value),4):
            number=struct.unpack_from('<I',value,pos)[0];part=[]
            for _ in range(5): part.append(number%85+33);number//=85
            encoded+=bytes(reversed(part))
        self.assertIn(('sotr-base85-le',value),list(decoded_forms(encoded)))

    def test_bomb_and_trailing_stream_rejected(self):
        self.assertEqual(list(decoded_forms(zlib.compress(b'x'*(3*1024*1024)))),[])
        self.assertEqual(list(decoded_forms(gzip.compress(b'hello world')+b'trailing')),[])

    def test_limits_and_invalid_syntax(self):
        with self.assertRaises(StaticLimit): analyze(b' '*(MAX_INPUT+1))
        with self.assertRaises(StaticLimit): analyze(b'\xff')
        result=analyze(b'local s="unterminated')
        self.assertIsNone(result.output)
        self.assertTrue(result.report['warnings'])

    def test_provenance_and_no_duplicate_artifacts(self):
        blob=base64.b64encode(b'print("hello world")')
        result=analyze(('local a='+quote(blob)+';local b='+quote(blob)).encode())
        hashes=[x['sha256'] for x in result.report['artifacts']]
        self.assertEqual(len(hashes),len(set(hashes)))
        for record in result.report['artifacts']:
            actual=dict(result.artifacts)[record['name']]
            self.assertEqual(hashlib.sha256(actual).hexdigest(),record['sha256'])

    def test_chacha_rfc8439_block(self):
        expected=('10f1e7e4d13b5915500fdd1fa32071c4c7d1f4c733c068030422aa9ac3d46c4e'
                  'd2826446079faa0914c2d705d98b02a2b5129cd1de164eb9cbd083e8a2503c4e')
        self.assertEqual(block(bytes(range(32)),bytes.fromhex('000000090000004a00000000'),1).hex(),expected)

    def test_attached_container_counts_and_integrity(self):
        source=FIXTURE.read_text();result=analyze(source.encode())
        self.assertEqual(detect(source),'generic')
        self.assertTrue(result.report['vm_remaining'])
        self.assertEqual(result.report['vm_containers'],[{'prototype_count':12,'instruction_words':966,
            'constant_count':586,'unparsed_code_bytes':0,'container_trailing_bytes':4}])
        record=next(v for v in result.report['artifacts'] if v['codec']=='partial-vm-data')
        data=json.loads(dict(result.artifacts)[record['name']])
        self.assertEqual(data['constants_initial_state'][0]['text'],'print')
        self.assertEqual(data['constants_initial_state'][1]['text'],'heh')
        self.assertTrue(all(p['opcode_semantics']=='unresolved' for p in data['prototypes']))
        raw,_=extract(source,tokenize(source))[0]
        damaged=bytearray(raw);damaged[100]^=1
        with self.assertRaises(ValueError): parse(damaged)

    def test_cipher_integrity_change_is_not_recovery(self):
        source=FIXTURE.read_text().replace('2109094845','2109094846',1)
        result=analyze(source.encode())
        self.assertNotIn('vm_containers',result.report)
        self.assertFalse(result.report['complete_devirtualization'])

    def test_worker_and_router_cli_write_artifact_zip_without_lune(self):
        with tempfile.TemporaryDirectory() as td:
            inp,out=Path(td)/'input.lua',Path(td)/'output.lua'
            inp.write_bytes(b'return loadstring("print(42)")()')
            result=subprocess.run([sys.executable,str(ROOT/'router.py'),str(inp),str(out),'--generic'],
                                  cwd=td,capture_output=True,text=True,timeout=15)
            self.assertEqual(result.returncode,2,result.stdout+result.stderr)
            self.assertTrue(out.with_suffix('.artifacts.zip').is_file())
            self.assertIn('partial',result.stdout)


class RunnerTests(unittest.IsolatedAsyncioTestCase):
    async def test_explicit_static_never_runs_dynamic_backend(self):
        result=await runner.run_job(b'os.execute("not executed"); local x="\\104\\105"',engine='generic',timeout=5)
        self.assertFalse(result.ok)
        self.assertIn('Generic static partial:',result.status)
        self.assertTrue(result.output)
        self.assertEqual(result.recovered[0][0],'static_report.json')
        self.assertIn('not verified',failure_message(result.status))

    async def test_attached_sample_autoroutes_static(self):
        result=await runner.run_job(FIXTURE.read_bytes(),timeout=10,runtime_bin='/does/not/exist')
        self.assertFalse(result.ok)
        self.assertIn('Generic static partial:',result.status)
        report=json.loads(result.recovered[0][1])
        self.assertEqual(report['vm_containers'][0]['prototype_count'],12)

    async def test_failed_trace_static_rescue_keeps_diagnostics(self):
        failed=runner.JobResult(False,'no trace',None,'',[('CRASH.txt',b'original diagnostic')],0)
        with patch.object(runner,'_run_job',new=AsyncMock(return_value=failed)):
            result=await runner.run_job(b'return loadstring("print(42)")()',engine='envlog',timeout=10)
        self.assertFalse(result.ok)
        self.assertIn(('CRASH.txt',b'original diagnostic'),result.recovered)
        self.assertIn('Generic static partial:',result.status)

    async def test_existing_success_never_replaced(self):
        original=runner.JobResult(True,'finished',b'print(1)','out.lua',[],.1)
        with patch.object(runner,'_run_job',new=AsyncMock(return_value=original)), \
             patch.object(runner,'_run_backend',new=AsyncMock()) as backend:
            result=await runner.run_job(b'print(1)')
        self.assertIs(result,original);backend.assert_not_called()

    async def test_cancellation_propagates(self):
        with patch.object(runner,'_run_job',new=AsyncMock(side_effect=asyncio.CancelledError)):
            with self.assertRaises(asyncio.CancelledError): await runner.run_job(b'print(1)')

if __name__=='__main__': unittest.main()
