"""Nonexecuting decoder regressions and shared-runner integration."""

import asyncio
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from types import SimpleNamespace
from unittest.mock import AsyncMock, patch

import router
from bot import runner
from catlog.orvyn.backend import decode, identify, UnsupportedOrvyn, InvalidOrvyn
from catlog.orvyn.lexer import tokenize, signature, ProfileMismatch
from catlog.process_policy import child_environment, validate_engine_args

ROOT = Path(__file__).resolve().parents[1]
SAMPLE = ROOT / "tests/fixtures/orvyn-arx73.lua"


class DecoderTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.source = SAMPLE.read_text()
        cls.output, cls.metadata, cls.functions = decode(cls.source)

    def test_verified_sample_counts(self):
        self.assertEqual(
            (
                self.metadata["functions"],
                self.metadata["instructions"],
                self.metadata["entry_function"],
            ),
            (43, 1700, 37),
        )
        self.assertFalse(self.metadata["payload_executed"])
        self.assertEqual(self.metadata["block_fallbacks"], [])
        self.assertNotIn("__catlog_literals", self.output)
        self.assertIn("return functions[37]({}, ...)", self.output)

    def test_decoded_instructions_match_independent_recovery(self):
        expected = json.loads((ROOT / "tests/fixtures/orvyn-evidence.json").read_text())
        canonical = json.dumps(
            self.functions, sort_keys=True, ensure_ascii=True, separators=(",", ":")
        )
        self.assertEqual(
            hashlib.sha256(canonical.encode()).hexdigest(), expected["decoded_sha256"]
        )

    def test_comments_and_literal_quote_styles(self):
        tokens = tokenize(self.source)
        chosen = next(t for t in tokens if t.kind == "string" and t.value == b"freeze")
        source = self.source[: chosen.start] + "'freeze'" + self.source[chosen.end :]
        source = "-- harmless additional comment\n" + source
        self.assertEqual(identify(source)[0]["id"], self.metadata["profile"])

    def test_changed_executable_scaffold_is_unsupported(self):
        with self.assertRaises(UnsupportedOrvyn):
            identify(self.source + '\nos.execute("never-run")')

    def test_changed_control_literal_is_unsupported(self):
        chosen = next(
            t
            for t in tokenize(self.source)
            if t.kind == "string" and t.value == b"freeze"
        )
        source = self.source[: chosen.start] + '"different"' + self.source[chosen.end :]
        with self.assertRaises(UnsupportedOrvyn):
            identify(source)

    def test_authenticated_page_corruption_is_rejected(self):
        token = [t for t in tokenize(self.source) if t.kind == "string"][23]
        # Preserve the scaffold and string length, but break ciphertext authentication.
        altered = token.text.replace("SvzA5", "TvzA5", 1)
        self.assertNotEqual(altered, token.text)
        source = self.source[: token.start] + altered + self.source[token.end :]
        with self.assertRaises(InvalidOrvyn):
            decode(source)

    def test_bounds_and_incomplete_strings(self):
        for source in ("x" * (4 * 1024 * 1024 + 1), '"unfinished', "[=[unfinished"):
            with (
                self.subTest(source_length=len(source)),
                self.assertRaises(ProfileMismatch),
            ):
                tokenize(source)

    def test_lexer_byte_escapes(self):
        tokens = tokenize(r""""\065\x42\n" -- comment
[=[text]=]""")
        self.assertEqual([t.value for t in tokens], [b"AB\n", b"text"])

    def test_compile_and_mock_semantics(self):
        compiler = os.environ.get("LUAU_COMPILE_BIN")
        runtime = os.environ.get("LUAU_TEST_BIN")
        if not compiler or not runtime:
            self.skipTest(
                "set LUAU_COMPILE_BIN and LUAU_TEST_BIN for official Luau checks"
            )
        with tempfile.TemporaryDirectory() as tmp:
            output = Path(tmp) / "recovered.luau"
            output.write_text(self.output)
            result = subprocess.run(
                [compiler, str(output)], capture_output=True, timeout=30
            )
            self.assertEqual(result.returncode, 0, result.stderr)
            # Do not invoke the reconstructed entry; only deterministic functions with mocks.
            harness = self.output.replace("return functions[37]({}, ...)", "")
            harness += (ROOT / "tests/fixtures/orvyn-semantic.luau").read_text()
            output.write_text(harness)
            result = subprocess.run(
                [runtime, str(output)], capture_output=True, timeout=30
            )
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertIn(b"Mock semantic checks passed: 20", result.stdout)

    def test_restructured_cfg_matches_decoded_branches(self):
        import copy
        from catlog.orvyn.lifter import lift
        from catlog.orvyn.structure import structure

        runtime = os.environ.get("LUAU_TEST_BIN")
        if not runtime:
            self.skipTest("set LUAU_TEST_BIN for official Luau CFG checks")
        _, _, lowered, _ = lift(self.functions, 37)
        lowered = copy.deepcopy(lowered)
        code = ["local structured = {}", "local graphs = {}"]
        for fid, lower in lowered.items():
            for pc, (_, flow) in list(lower.items()):
                trace = [f"visit({pc})"]
                if flow == "return":
                    trace.append("return")
                elif isinstance(flow, tuple) and flow[0] != "jump":
                    flow = (f"branch({pc})", flow[1], flow[2])
                lower[pc] = (trace, flow)
        for fid, fn in self.functions.items():
            body = structure(fid, fn, lowered)
            code.append(
                f"structured[{fid}] = function(visit, branch)\n"
                + "\n".join(body)
                + "\nend"
            )
            nodes = []
            for pc, (_, flow) in lowered[fid].items():
                if flow == "return":
                    dest = "nil"
                elif not flow:
                    dest = str(pc + 1)
                elif flow[0] == "jump":
                    dest = str(flow[1])
                else:
                    dest = "{" + str(flow[1]) + "," + str(flow[2]) + "}"
                nodes.append(f"[{pc}] = " + dest)
            code.append(f"graphs[{fid}] = {{" + ",".join(nodes) + "}")
        code.append((ROOT / "tests/fixtures/orvyn-cfg.luau").read_text())
        with tempfile.TemporaryDirectory() as td:
            path = Path(td) / "cfg.luau"
            path.write_text("\n".join(code))
            result = subprocess.run(
                [runtime, str(path)], capture_output=True, timeout=30
            )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn(b"CFG traces matched: 1290", result.stdout)


class IntegrationTests(unittest.IsolatedAsyncioTestCase):
    async def test_real_shared_worker(self):
        result = await runner.run_job(SAMPLE.read_bytes(), engine="orvyn", timeout=30)
        self.assertTrue(result.ok, result.status)
        self.assertIn("43 functions / 1700 instructions", result.status)
        self.assertIn(b"return functions[37]", result.output)

    async def test_unknown_orvyn_never_reaches_tracer_even_if_forced(self):
        with patch.object(
            runner, "_engine_cmd", side_effect=AssertionError("tracer must not run")
        ):
            result = await runner.run_job(
                b'-- protected by Orvyn\nerror("never-run")',
                engine="envlog",
                timeout=10,
            )
        self.assertFalse(result.ok)
        self.assertIn("unsupported", result.status)
        self.assertIsNone(result.output)

    async def test_prometheus_still_runs_under_shared_limits(self):
        import shutil

        if (
            not shutil.which("node")
            or not (ROOT / "v1sexy/node_modules/luau-web").is_dir()
        ):
            self.skipTest(
                "install Node.js and v1sexy dependencies for the Prometheus smoke test"
            )
        result = await runner.run_job(
            (ROOT / "tests/fixtures/prom-weak-smoke.lua").read_bytes(),
            engine="prom",
            timeout=20,
        )
        self.assertTrue(result.ok, result.status)
        self.assertIn(b'print("hello")', result.output)

    async def test_reconnect_does_not_duplicate_worker(self):
        spec = importlib.util.spec_from_file_location(
            "legacy_reconnect_test", ROOT / "bot.py"
        )
        legacy = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(legacy)
        entered = []
        blocker = asyncio.Event()

        async def worker():
            entered.append(True)
            await blocker.wait()

        legacy.http = SimpleNamespace(closed=False)
        with (
            patch.object(legacy, "worker", worker),
            patch.object(legacy.bot, "change_presence", AsyncMock()),
        ):
            try:
                await legacy.on_ready()
                first = legacy.worker_task
                await asyncio.sleep(0)
                await legacy.on_ready()
                self.assertIs(first, legacy.worker_task)
                self.assertEqual(len(entered), 1)
            finally:
                legacy.worker_task.cancel()
                await asyncio.gather(legacy.worker_task, return_exceptions=True)


class ProcessPolicyTests(unittest.TestCase):
    def test_secrets_excluded_and_http_default_off(self):
        with patch.dict(
            os.environ,
            {"DISCORD_TOKEN": "do-not-inherit", "HTTPS_PROXY": "private"},
            clear=True,
        ):
            env = child_environment(10)
        self.assertNotIn("DISCORD_TOKEN", env)
        self.assertNotIn("HTTPS_PROXY", env)
        self.assertEqual(env["CATLOG_HTTP"], "off")

    def test_path_and_command_arguments_are_rejected(self):
        for arg in ("output=/etc/passwd", "../evil", "debug=hello", "hookOp=/tmp/evil"):
            with self.subTest(arg=arg), self.assertRaises(ValueError):
                validate_engine_args([arg])

    def test_output_reader_rejects_symlink_and_oversize(self):
        with tempfile.TemporaryDirectory() as td:
            file = Path(td) / "file"
            file.write_bytes(b"12345")
            link = Path(td) / "link"
            link.symlink_to(file)
            self.assertIsNone(runner._bounded_output(link, 10))
            self.assertIsNone(runner._bounded_output(file, 4))
            self.assertEqual(runner._bounded_output(file, 5), b"12345")
