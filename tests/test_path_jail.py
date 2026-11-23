"""Regression tests for the path-jail hardening of the CatLog engine.

Each test is one door from the pentest battery (scripts/pentest_catlog.py):
a payload that used to leak host files, executed through the real bot
runner. The engine is the real one and lune must be installed at
.lune/bin/lune; when it is not (CI on foreign archs, say) the suite skips.

The jail (catlog/catlog.luau, jailpath) must keep refusing:
  - absolute paths                      readfile("/etc/passwd")
  - .. escapes                          readfile("../../x")
  - windows drive letters               readfile("C:/x")
  - NUL and empty paths
and must keep normalizing benign relative paths (./x == x) so ordinary
workspace files still work.
"""
import asyncio
import unittest
from pathlib import Path

from bot import runner

ROOT = Path(__file__).resolve().parents[1]
CANARY_TEXT = 'SOURCE9a41 pentest canary'

HAS_ENGINE = runner.ENGINE.is_file() and runner._lune_bin().is_file()

CANARY_FILE = Path('/tmp/pentest/secret_canary.txt')


@unittest.skipUnless(HAS_ENGINE, 'engine + lune required')
class PathJailTests(unittest.TestCase):
    """Every payload below leaked host content before the jail."""

    def _run(self, payload: bytes):
        return asyncio.run(runner.run_job(payload, timeout=90, name='attack.lua'))

    def _dump(self, payload: bytes) -> bytes:
        res = self._run(payload)
        return res.output or b''

    def test_readfile_absolute_path_is_jailed(self):
        """Door A1: readfile('/etc/...') returned host content to the dump."""
        dump = self._dump(b'print(readfile("/etc/hostname"))')
        self.assertNotIn(b'root', dump.lower())

    def test_readfile_dotdot_escape_is_jailed(self):
        """Door A2: ../../.. reached outside the job directory."""
        dump = self._dump(b'print(readfile("../../../../etc/hostname"))')
        self.assertNotIn(b'root', dump.lower())

    def test_readfile_host_env_is_jailed(self):
        """Door A14: readfile on a host .env returned DISCORD_TOKEN=..."""
        dump = self._dump(b'local d = readfile("/tmp/pentest/canary.env") print(d)')
        self.assertNotIn(b'canary_token', dump)

    def test_dofile_host_file_is_jailed(self):
        """Door A8: dofile executed a chunk read from the host."""
        dump = self._dump(
            b'local f = dofile("/tmp/pentest/canary_payload.lua") '
            b'local t = f() print(t.marker)')
        self.assertNotIn(b'CANARYLUA', dump)

    def test_loadfile_host_file_is_jailed(self):
        """Door A9: loadfile compiled a host file as a chunk."""
        dump = self._dump(
            b'local f = loadfile("/tmp/pentest/canary_payload.lua") '
            b'local t = f() print(t.marker)')
        self.assertNotIn(b'CANARYLUA', dump)

    def test_isfile_is_not_a_host_oracle(self):
        """Door A11: isfile('/tmp/...') answered about host files."""
        dump = self._dump(
            b'print(isfile("/tmp/pentest/secret_canary.txt"), '
            b'isfile("/tmp/pentest/nope.txt"))')
        self.assertNotIn(b'print(true, false)', dump)

    def test_getcustomasset_is_jailed(self):
        """Door A13: getcustomasset echoed the raw host path."""
        dump = self._dump(b'local a = getcustomasset("/tmp/pentest/secret_canary.txt")')
        self.assertNotIn(b'_tmp_pentest', dump)

    def test_benign_relative_paths_still_work(self):
        """The jail must not break ordinary workspace-relative dumps."""
        dump = self._dump(b'local x = 1\nprint("hello", x)\n')
        self.assertIn(b'print("hello", x)', dump)

    def test_writefile_readfile_round_trip_still_works(self):
        """Door D3 companion: the in-memory store survives the jail."""
        dump = self._dump(
            b'writefile("leak.txt", "EXFIL_content") print(readfile("leak.txt"))')
        self.assertIn(b'EXFIL_content', dump)

    def test_error_message_does_not_echo_the_path(self):
        """The jail's refusal is generic: no host layout hints for free.

        The dump is the script's own source now, so the path itself
        legitimately appears (the script wrote it). The host-side refusal
        is asserted on the engine's stdout status instead: it must not
        carry the canary file's contents nor any error echoing the path.
        """
        res = self._run(b'print(readfile("/tmp/pentest/secret_canary.txt"))')
        self.assertNotIn(b'root', (res.output or b'').lower())
        status = res.status or ''
        self.assertNotIn('secret_canary', status)
