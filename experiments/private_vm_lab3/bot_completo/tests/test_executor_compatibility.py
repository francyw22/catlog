"""Functional checks in Catmio; they do not certify a Roblox executor."""
import ctypes
import ctypes.util
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
LUNE = Path(os.environ.get('CATLOG_TEST_LUNE', str(ROOT / 'lune')))


def run_source(source):
    with tempfile.TemporaryDirectory() as tmp:
        src, out = Path(tmp)/'test.luau', Path(tmp)/'output.lua'
        src.write_text(source, encoding='utf-8')
        p = subprocess.run([str(LUNE), 'run', str(ROOT/'main.luau'), str(src), str(out)],
                           cwd=ROOT, capture_output=True, text=True, timeout=30)
        log = p.stdout + p.stderr
        if p.returncode or 'COROUTINE ERROR' in log or 'run status: script compilation failed' in log:
            raise AssertionError(log)
        return log


class ExecutorCompatibilityTests(unittest.TestCase):
    def test_virtual_filesystem_global_environment_and_paths(self):
        log = run_source((ROOT/'tests/fixtures/executor-filesystem-regression.luau').read_text())
        self.assertIn('virtual workspace pass', log)

    def test_buffers_and_math_are_functional_and_mutations_are_traced(self):
        source = (ROOT/'tests/fixtures/buffer-math-compat.luau').read_text()
        with tempfile.TemporaryDirectory() as tmp:
            src, out = Path(tmp)/'test.luau', Path(tmp)/'output.lua'
            src.write_text(source)
            p = subprocess.run([str(LUNE), 'run', str(ROOT/'main.luau'), str(src), str(out)],
                               cwd=ROOT, capture_output=True, text=True, timeout=30)
            log = p.stdout + p.stderr
            self.assertEqual(p.returncode, 0, log)
            self.assertNotIn('COROUTINE ERROR', log, log)
            self.assertIn('binary compatibility pass', log)
            trace = out.read_text()
            for call in ['buffer.writeu32(', 'buffer.writef32(', 'buffer.writestring(', 'buffer.copy(', 'buffer.fill(']:
                self.assertIn(call, trace)

    def test_raw_lz4_and_invalid_inputs(self):
        log = run_source((ROOT/'tests/fixtures/executor-lz4-regression.luau').read_text())
        self.assertIn('lz4 pass', log)

    def test_lz4_interoperates_with_system_liblz4(self):
        path = ctypes.util.find_library('lz4')
        if not path:
            self.skipTest('liblz4 unavailable')
        lib = ctypes.CDLL(path)
        lib.LZ4_compress_default.argtypes = [ctypes.c_char_p, ctypes.c_void_p, ctypes.c_int, ctypes.c_int]
        lib.LZ4_compress_default.restype = ctypes.c_int
        lib.LZ4_decompress_safe.argtypes = [ctypes.c_char_p, ctypes.c_void_p, ctypes.c_int, ctypes.c_int]
        lib.LZ4_decompress_safe.restype = ctypes.c_int
        samples = [b'A', bytes(range(256))*2, b'abcd'*3000, bytes(range(251))*100]
        lines = ["local function unhex(s) return (s:gsub('..', function(h) return string.char(tonumber(h,16)) end)) end",
                 "local function hex(s) return (s:gsub('.', function(c) return string.format('%02x', string.byte(c)) end)) end"]
        for data in samples:
            dest = ctypes.create_string_buffer(len(data)*2+64)
            n = lib.LZ4_compress_default(data, dest, len(data), len(dest))
            self.assertGreater(n, 0)
            lines.append("assert(lz4decompress(unhex('%s'), %d) == unhex('%s'))" % (dest.raw[:n].hex(), len(data), data.hex()))
            lines.append("print('LZ4HEX:' .. hex(lz4compress(unhex('%s'))))" % data.hex())
        log = run_source('\n'.join(lines))
        blocks = [bytes.fromhex(s.split(':',1)[1]) for s in log.splitlines() if s.startswith('LZ4HEX:')]
        self.assertEqual(len(blocks), len(samples))
        for raw, block in zip(samples, blocks):
            dest = ctypes.create_string_buffer(len(raw))
            n = lib.LZ4_decompress_safe(block, dest, len(block), len(raw))
            self.assertEqual(n, len(raw))
            self.assertEqual(dest.raw[:n], raw)
