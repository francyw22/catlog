"""Regression tests for the simulated RenderingTest instance, not real rendering."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]


class RenderingTraceTests(unittest.TestCase):
    def run_fixture(self, name):
        lune = os.environ.get("CATLOG_TEST_LUNE") or str(ROOT / "lune")
        if not Path(lune).is_file() or not os.access(lune, os.X_OK):
            self.skipTest("Lune executable unavailable")
        with tempfile.TemporaryDirectory() as tmp:
            out = Path(tmp) / "trace.lua"
            result = subprocess.run([lune, "run", "main.luau", str(ROOT / "tests" / "fixtures" / name), str(out)],
                                    cwd=ROOT, capture_output=True, text=True, timeout=60)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertNotIn("COROUTINE ERROR", result.stdout + result.stderr)
            self.assertTrue(out.is_file(), result.stdout + result.stderr)
            return out.read_text(), result.stdout

    def test_original_rendering_probe(self):
        trace, output = self.run_fixture("rendering-probe.luau")
        self.assertIn('print("ud", "")', trace)
        self.assertNotIn('print("dtc"', trace)
        self.assertIn('RenderingTest:RenderdocTriggerCapture()', trace)
        self.assertIn('assert(true, "fail")', trace)

    def test_position_type_and_instance_isolation(self):
        trace, output = self.run_fixture("rendering-state.luau")
        self.assertIn('print("rendering state passed")', trace)
        self.assertNotIn('assert(false', trace)

    def test_studio_audit_regressions(self):
        trace, output = self.run_fixture("studio-audit-regression.luau")
        self.assertIn('print("studio audit regression passed")', trace)
        self.assertNotIn('assert(false', trace)

    def test_studio_datatype_regressions(self):
        trace, output = self.run_fixture("studio-datatypes-regression.luau")
        self.assertIn('print("studio datatypes regression passed")', trace)
        self.assertNotIn('assert(false', trace)

    def test_native_newproxy_metatable_semantics(self):
        trace, output = self.run_fixture("newproxy-semantics.luau")
        self.assertIn('print("newproxy semantics passed")', trace)
        self.assertNotIn('assert(false', trace)

    def test_standard_library_compatibility(self):
        trace, output = self.run_fixture("builtin-compat.luau")
        self.assertIn('print("builtin compatibility passed")', trace)
        self.assertNotIn('assert(false', trace)

    def test_gui_inset_rect_uses_studio_return_type(self):
        trace, output = self.run_fixture("gui-inset-rect.luau")
        self.assertIn('print("inset rect passed")', trace)
        self.assertNotIn('assert(false', trace)

    def test_task_wait_yields_and_resumes(self):
        trace, output = self.run_fixture("task-wait-semantics.luau")
        self.assertIn('print("task wait semantics passed")', trace)
        self.assertNotIn('assert(false', trace)
