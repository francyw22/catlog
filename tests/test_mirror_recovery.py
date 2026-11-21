"""Regression: the events mirror recovers a trace when the runtime dies.

The Termux failure ('environment logger did not return a complete trace'
within ~1s on many files) was a logger that died mid-run with the whole
protocol still in memory. The driver now mirrors every event to a sidecar
file between scheduler steps, and the engine rebuilds the trace from it.
"""
import os
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "catlog"))

from catlog import lune_engine  # noqa: E402


class FakeArgs:
    timeout = 30
    raw = None
    chunks = None
    recover = False
    budget = None
    no_tidy = False
    no_fold = False
    keep_preamble = False


def _driver_available():
    return lune_engine._lune_bin().is_file()


class MirrorRecoveryTests(unittest.TestCase):
    def test_mirror_parses_lines_and_drops_torn_tail(self):
        with tempfile.NamedTemporaryFile("w", suffix=".events", delete=False) as f:
            f.write(b"print('a')".hex() + "\n")
            f.write(b"print('b')".hex() + "\n")
            f.write("deadbe")  # torn final line: crash mid-append
            path = f.name
        try:
            events = lune_engine._mirror_events(__import__("pathlib").Path(path))
            self.assertEqual(events, ["print('a')", "print('b')"])
        finally:
            os.unlink(path)

    def test_mirror_empty_or_missing_is_none(self):
        self.assertIsNone(lune_engine._mirror_events(__import__("pathlib").Path("/nonexistent/x")))
        with tempfile.NamedTemporaryFile("w", suffix=".events", delete=False) as f:
            f.write("\n \n")
            path = f.name
        try:
            self.assertIsNone(lune_engine._mirror_events(__import__("pathlib").Path(path)))
        finally:
            os.unlink(path)

    @unittest.skipUnless(_driver_available(), "lune binary not installed")
    def test_killed_logger_still_produces_a_trace(self):
        """A SIGKILLed logger must yield the mirrored events, not an empty file."""
        lune = str(lune_engine._lune_bin())
        driver = str(lune_engine.DRIVER)
        script = tempfile.NamedTemporaryFile("w", suffix=".lua", delete=False)
        # Big enough that the logger is still mid-run when we kill it.
        script.write("print('first')\n")
        script.write("for i = 1, 200 do local p = Instance.new('Part') p:Destroy() end\n")
        script.write("task.wait(5)\n")
        script.write("print('last')\n")
        script.close()
        mirror = script.name + ".events"
        out = script.name + ".out"
        try:
            proc = subprocess.Popen(
                [lune, "run", driver, script.name, "--events-file=" + mirror],
                stdout=subprocess.PIPE, stderr=subprocess.PIPE)
            # Let events flow, then kill hard (the Termux failure mode).
            import time
            deadline = time.monotonic() + 10
            while time.monotonic() < deadline and proc.poll() is None:
                try:
                    if os.path.getsize(mirror) > 200:
                        break
                except OSError:
                    pass
                time.sleep(0.02)
            if proc.poll() is not None:
                proc.wait()
                self.skipTest("logger finished before it could be killed")
            proc.kill()
            proc.communicate(timeout=10)

            class DeadProc:  # what the engine sees after the kill
                returncode = -9
                stdout = b""

            def fake_run_logger(_lune, input_path, timeout, extra_env=None, events_file=None):
                # Re-run and kill for real, so the mirror lands where
                # deobfuscate expects it (its own events_file argument).
                p = subprocess.Popen(
                    [lune, "run", driver, input_path, "--events-file=" + (events_file or mirror)],
                    stdout=subprocess.PIPE, stderr=subprocess.PIPE)
                until = time.monotonic() + 10
                while time.monotonic() < until and p.poll() is None:
                    try:
                        if os.path.getsize(events_file or mirror) > 200:
                            break
                    except OSError:
                        pass
                    time.sleep(0.02)
                if p.poll() is None:
                    p.kill()
                p.communicate(timeout=10)
                return DeadProc()

            real = lune_engine._run_logger
            lune_engine._run_logger = fake_run_logger
            try:
                lune_engine.deobfuscate(script.name, "", out, FakeArgs())
            finally:
                lune_engine._run_logger = real
            text = open(out, encoding="utf-8").read()
            self.assertIn("print", text, "mirrored events were not recovered")
        finally:
            for path in (script.name, mirror, out):
                try:
                    os.unlink(path)
                except OSError:
                    pass


if __name__ == "__main__":
    unittest.main()
