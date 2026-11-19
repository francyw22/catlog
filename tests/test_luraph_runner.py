import asyncio
import os
import shutil
import subprocess
import sys
from pathlib import Path
import tempfile
import unittest
from unittest import mock

from bot import runner


class LuraphRunnerTests(unittest.IsolatedAsyncioTestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        self.driver = self.root / 'deob.js'
        self.driver.touch()
        self.node = self.root / 'fake-node'
        self.node.write_text('''#!/usr/bin/env python3
import os, pathlib, subprocess, sys, time
mode = os.environ.get("FAKE_MODE", "ok")
if mode == "hang":
    child = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(60)"])
    pathlib.Path(os.environ["FAKE_PID"]).write_text(str(child.pid))
    time.sleep(60)
else:
    output = pathlib.Path(sys.argv[sys.argv.index("-o") + 1])
    if mode == "partial":
        output.write_text('error("devirt: unlifted block")')
    else:
        output.write_text(os.environ["CATLOG_LUAU"] + "\\n" + os.environ["CATLOG_LUAU_AST"])
''')
        self.node.chmod(0o755)
        self.patches = [
            mock.patch.object(runner, 'LURAPH_DRIVER', self.driver),
            mock.patch.object(runner, 'LURAPH_PLUGIN', self.root),
            mock.patch.dict(os.environ, {'NODE_BIN': str(self.node)}),
        ]
        for p in self.patches:
            p.start()
        self.addCleanup(self.tmp.cleanup)
        for p in self.patches:
            self.addCleanup(p.stop)

    async def test_uses_resolved_binary_paths(self):
        result = await runner.run_luraph_job(b'input', plugin='luraph_v14', timeout=1)
        self.assertTrue(result.ok)
        import binpath
        self.assertEqual(result.output.decode().splitlines(),
                         [binpath.tool('luau'), binpath.tool('luau-ast')])

    async def test_incomplete_code_is_not_reported_as_success(self):
        with mock.patch.dict(os.environ, {'FAKE_MODE': 'partial'}):
            result = await runner.run_luraph_job(b'input', plugin='luraph_v15', timeout=1)
        self.assertFalse(result.ok)
        self.assertIsNone(result.output)
        self.assertIn('incomplete', result.status)

    @unittest.skipUnless(os.name == 'posix', 'process groups are POSIX-specific')
    async def test_timeout_terminates_process_group(self):
        pidfile = self.root / 'child.pid'
        real_wait_for = asyncio.wait_for
        async def short_wait(awaitable, timeout):
            return await real_wait_for(awaitable, 0.5)
        with mock.patch.dict(os.environ, {'FAKE_MODE': 'hang', 'FAKE_PID': str(pidfile)}), \
                mock.patch.object(runner.asyncio, 'wait_for', short_wait):
            result = await runner.run_luraph_job(b'input', plugin='luraph_v14', timeout=1)
        self.assertFalse(result.ok)
        self.assertIn('time', result.status)
        pid = int(pidfile.read_text())
        # An orphan may briefly remain as a zombie until init reaps it; it is
        # no longer running and cannot keep the runner's pipes open.
        stat = Path(f'/proc/{pid}/stat')
        if stat.exists():
            self.assertEqual(stat.read_text().split()[2], 'Z')


class LuraphBinaryResolutionTests(unittest.TestCase):
    def test_python_bridge_uses_explicit_executables(self):
        core = Path(runner.LURAPH_PLUGIN) / "core"
        env = dict(os.environ, PYTHONPATH=str(core), CATLOG_LUAU="/chosen/luau",
                   CATLOG_LUAU_AST="/other/luau-ast")
        result = subprocess.run([sys.executable, "-c",
            "import harness; print(harness.find_luau()); print(harness.luau_ast())"],
            env=env, capture_output=True, text=True, check=True)
        self.assertEqual(result.stdout.splitlines(), ["/chosen/luau", "/other/luau-ast"])

    @unittest.skipUnless(shutil.which("node"), "Node.js is not installed")
    def test_node_uses_explicit_executables(self):
        harness = Path(runner.LURAPH_PLUGIN) / "src" / "harness.js"
        env = dict(os.environ, CATLOG_LUAU="/chosen/luau", CATLOG_LUAU_AST="/other/luau-ast")
        result = subprocess.run(["node", "-e",
            "const h = require(process.argv[1]); console.log(h.findLuau()); console.log(h.luauAst());",
            str(harness)], env=env, capture_output=True, text=True, check=True)
        self.assertEqual(result.stdout.splitlines(), ["/chosen/luau", "/other/luau-ast"])


if __name__ == '__main__':
    unittest.main()
