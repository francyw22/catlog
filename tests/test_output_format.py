import re
import unittest
from unittest.mock import patch
from catlog.output import BANNER, brand_lua, random_name
from bot.main import _result_files


class OutputFormatTests(unittest.TestCase):
    def test_random_name_all_extensions_and_zero_padding(self):
        for old, new in [('x.lua', '.lua'), ('source.TXT', '.txt'), ('image.PNG', '.png'), ('raw', '.lua'), ('file.bin', '.bin')]:
            with self.subTest(old=old), patch('catlog.output.secrets.randbelow', return_value=42):
                self.assertEqual(random_name(old), "catmio'0000042" + new)

    def test_old_brand_and_marker_replaced_without_changing_code(self):
        data = (b'-- this was deobfuscated by catmio | https://discord.gg/2aDSEyhcq\n'
                b'-- Catmio: INCOMPLETE TRACE; execution stopped.\n'
                b'print("partial")\n')
        self.assertEqual(brand_lua(data), BANNER.encode() + b'\nprint("partial")\n')
        self.assertEqual(brand_lua(brand_lua(data)), brand_lua(data))

    def test_result_file_gets_random_name(self):
        files = _result_files(b'print(1)', 'anything.lua')
        self.assertRegex(files[0].filename, r"^catmio'\d{7}\.lua$")
        self.assertEqual(files[0].fp.read(), b'print(1)')
