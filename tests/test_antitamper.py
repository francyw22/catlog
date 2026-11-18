"""
The fake environment must survive third-party anti-tamper detectors.

Each detector in tests/fixtures/dtc/corpus.py calls a Roblox API and compares
what comes back with what the engine really returns. They are not ours, and
they are not rewritten here: the engine has to answer correctly on its own.

Two things this file guards:

  * the score, so a change to the runtime cannot quietly re-break an API;
  * the scoring rule itself. `ud` is "undetected" in most detectors but
    "ultra detected" in one whose condition is inverted, so the literal that
    means "clean" is recorded per detector and never guessed from the word.
"""
import os
import shutil
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
FIXTURES = os.path.join(HERE, "fixtures", "dtc")
REPO = os.path.dirname(HERE)
ENGINE = os.path.join(REPO, "catlog", "deob.py")
BIN = os.path.join(REPO, ".luau-local")

sys.path.insert(0, FIXTURES)

try:
    from corpus import CORPUS, CLEAN, verdict, is_clean
except Exception:                                    # pragma: no cover
    CORPUS, CLEAN = {}, {}
    verdict = is_clean = None


def engine_ready():
    exe = os.path.join(BIN, "luau")
    if not (os.path.isfile(exe) and os.access(exe, os.X_OK)):
        return False
    return os.path.isfile(ENGINE)


@unittest.skipUnless(engine_ready(), "needs .luau-local/luau and catlog/deob.py")
class AntiTamperCorpus(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.workdir = tempfile.mkdtemp(prefix="dtc_test_")

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.workdir, ignore_errors=True)

    def run_detector(self, name):
        src = os.path.join(self.workdir, name + ".lua")
        out = os.path.join(self.workdir, name + ".out.lua")
        with open(src, "w", encoding="utf-8") as f:
            f.write(CORPUS[name])
        env = dict(os.environ, LUAU_BIN=BIN)
        subprocess.run([sys.executable, ENGINE, src, "-o", out, "--timeout", "60"],
                       capture_output=True, text=True, timeout=240, env=env)
        with open(out, encoding="utf-8", errors="replace") as f:
            return f.read()

    def test_every_detector_declares_its_clean_word(self):
        for name in CORPUS:
            self.assertIn(name, CLEAN, "no clean word recorded for " + name)
            self.assertTrue(CLEAN[name], "empty clean word set for " + name)

    def test_inverted_detector_is_not_scored_by_the_word(self):
        # This one prints `ud` when it *found* a problem (k = not (...)).
        self.assertEqual(CLEAN["ikcontrol_constraints"], {"dtc"})
        self.assertTrue(is_clean("ikcontrol_constraints", "dtc"))
        self.assertFalse(is_clean("ikcontrol_constraints", "ud"))

    def test_verdict_parser_reads_a_rendered_print(self):
        self.assertEqual(verdict('print("ud")\n'), "ud")
        self.assertEqual(verdict('print("dtc")'), "dtc")
        self.assertEqual(verdict("pass"), "pass")

    def test_no_detector_reports_a_problem(self):
        for name in CORPUS:
            with self.subTest(detector=name):
                text = self.run_detector(name)
                word = verdict(text)
                self.assertNotEqual(word, "", "detector printed no verdict:\n" + text[-400:])
                self.assertTrue(is_clean(name, word),
                                "%s printed %r (clean would be %s)" % (name, word, sorted(CLEAN[name])))


if __name__ == "__main__":
    unittest.main()
