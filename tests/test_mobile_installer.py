"""Host-side checks of the Android installer; these do not emulate Android."""
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / 'scripts' / 'install_mobile.sh'


class MobileInstallerTests(unittest.TestCase):
    def test_installer_shell_syntax(self):
        subprocess.run(['sh', '-n', str(SCRIPT)], check=True)

    def test_reinstall_does_not_delete_guest_checkout(self):
        source = SCRIPT.read_text()
        self.assertNotIn('rm -rf "$ROOTFS/opt/crock/catlog"', source)
        self.assertIn("--exclude='./.env'", source)

    def test_engine_self_test_accepts_current_verbatim_output_and_catches_failures(self):
        source = SCRIPT.read_text()
        marker = 'cat > "$ROOTFS/tmp/crock-selftest.sh" <<\'EOF\'\n'
        guest = source.split(marker, 1)[1].split('\nEOF', 1)[0]
        guest = guest.split('# Optional: the Discord bot', 1)[0]
        if not (ROOT / 'lune').is_file():
            self.skipTest('bundled Lune unavailable')
        with tempfile.TemporaryDirectory() as temp:
            guest = guest.replace('cd /opt/crock/catlog', 'cd "' + str(ROOT) + '"')
            guest = guest.replace('/opt/crock-bin/lune', str(ROOT / 'lune'))
            guest = guest.replace('/tmp/probe', temp + '/probe')
            good = Path(temp) / 'test.sh'
            good.write_text(guest)
            success = subprocess.run(['sh', str(good)], capture_output=True, text=True, timeout=30)
            self.assertEqual(success.returncode, 0, success.stdout + success.stderr)
            bad = Path(temp) / 'bad.sh'
            bad.write_text(guest.replace('assert(twice(4) == 44)', 'assert(twice(4) == 45)'))
            failure = subprocess.run(['sh', str(bad)], capture_output=True, text=True, timeout=30)
            self.assertNotEqual(failure.returncode, 0, failure.stdout + failure.stderr)
            self.assertIn('self-test failed', failure.stderr)
