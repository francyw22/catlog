"""End-to-end test of deferred Stellar submission, using loopback only."""
import asyncio
import http.server
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import threading
import unittest
from unittest.mock import patch

import bot.runner as runner

ROOT = Path(__file__).resolve().parents[1]


class Handler(http.server.BaseHTTPRequestHandler):
    received = []
    status = 200

    def do_POST(self):
        data = self.rfile.read(int(self.headers['Content-Length']))
        self.__class__.received.append((json.loads(data), dict(self.headers)))
        self.send_response(self.__class__.status)
        self.send_header('Content-Type', 'application/json')
        self.end_headers()
        self.wfile.write(b'{"url":"https://trystellar.wtf/results/test.lua"}')

    def log_message(self, *args):
        pass


class StellarIntegrationTests(unittest.TestCase):
    def test_deferred_upload_link_and_failure(self):
        Handler.received = []
        server = http.server.HTTPServer(('127.0.0.1', 0), Handler)
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        endpoint = f'http://127.0.0.1:{server.server_port}/api/submit'
        try:
            with tempfile.TemporaryDirectory() as tmp:
                tmp = Path(tmp)
                shutil.copytree(ROOT / 'core', tmp / 'core')
                engine = (ROOT / 'main.luau').read_text().replace('https://trystellar.wtf/api/submit', endpoint)
                (tmp / 'main.luau').write_text(engine)
                module = tmp / 'core/io/stellar/init.luau'
                module.write_text(module.read_text().replace('https://trystellar.wtf/api/submit', endpoint))
                script = tmp / 'input.luau'
                script.write_text('''local svc = game:GetService("HttpService")
local body = svc:JSONEncode({content = "[ud] 0001 pass\\n[dtc] 0002 fail\\nloser you failed 1 checks\\n  [dtc] 0002 fail\\n50.0% unc"})
local result = syn.request({Url="'''+endpoint+'''", Method="POST", Body=body})
assert(not result.Success and result.StatusCode == 0)
print("queued")''')
                out = tmp / 'out.lua'
                env = {**os.environ, 'CATMIO_STELLAR_POST': '1'}
                for lune in [ROOT / 'lune', Path(os.environ.get('CATMIO_LUNE_0109', ROOT / 'lune'))]:
                    if not lune.exists():
                        continue
                    Handler.status = 200
                    p = subprocess.run([str(lune), 'run', 'main.luau', str(script), str(out)],
                                       cwd=tmp, env=env, capture_output=True, text=True, timeout=20)
                    self.assertEqual(p.returncode, 0, p.stdout + p.stderr)
                    self.assertNotIn('COROUTINE ERROR', p.stdout)
                    self.assertNotIn('panicked', p.stderr)
                    self.assertIn('print("Stellar result: https://trystellar.wtf/results/test.lua")', out.read_text())
                    payload, headers = Handler.received[-1]
                    self.assertEqual(payload['content'].count('[dtc] 0002 fail'), 1)
                    self.assertEqual({k.lower(): v for k, v in headers.items()}['content-type'], 'application/json')
                # The UNC ends with an assertion. Even after a script error,
                # a queued request is sent; the trace stays marked partial.
                script.write_text(script.read_text() + '\nassert(false, "expected failure")')
                p = subprocess.run([str(ROOT / 'lune'), 'run', 'main.luau', str(script), str(out)],
                                   cwd=tmp, env=env, capture_output=True, text=True, timeout=20)
                self.assertIn('COROUTINE ERROR', p.stdout)
                self.assertIn('Stellar result: https://trystellar.wtf/results/test.lua', out.read_text())
                # The secure bot worker must never contact a script-selected
                # localhost endpoint, even when Stellar is enabled.
                with patch.object(runner, 'ROOT', tmp), \
                     patch.object(runner, 'ENGINE', tmp / 'main.luau'), \
                     patch.object(runner, 'APIDUMP', tmp / 'core/io/apidump.json'), \
                     patch.object(runner, 'LUNE', ROOT / 'lune'), \
                     patch.dict(os.environ, {'CATMIO_STELLAR_POST': '1'}):
                    before = len(Handler.received)
                    result = asyncio.run(runner.run_job(script.read_bytes(), timeout=30))
                self.assertFalse(result.ok)
                self.assertEqual(len(Handler.received), before)
                self.assertNotIn(b'Stellar result: https://trystellar.wtf/results/test.lua', result.output)
                Handler.status = 500
                p = subprocess.run([str(ROOT / 'lune'), 'run', 'main.luau', str(script), str(out)],
                                   cwd=tmp, env=env, capture_output=True, text=True, timeout=20)
                self.assertEqual(p.returncode, 0, p.stdout + p.stderr)
                self.assertIn('Stellar POST failed:', out.read_text())
                self.assertNotIn('Stellar result: https://', out.read_text())
        finally:
            server.shutdown()
            server.server_close()
            thread.join(timeout=5)
