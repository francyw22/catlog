"""Compare the simulated PCG XSH-RR state to an independent integer oracle.

This verifies the algorithm and mapping, not Roblox's exact Random API in
all versions or integer ranges.
"""
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
MASK64 = (1 << 64) - 1
MASK32 = (1 << 32) - 1


def reference(seed: int):
    state = 0

    def step():
        nonlocal state
        old = state
        state = (old * 6364136223846793005 + 105) & MASK64
        x = (((old >> 18) ^ old) >> 27) & MASK32
        rot = old >> 59
        return ((x >> rot) | (x << ((-rot) & 31))) & MASK32

    step()
    state = (state + seed) & MASK64
    step()
    return [step() for _ in range(10)]


class PcgReferenceTests(unittest.TestCase):
    def test_seeded_words_against_python_bigints(self):
        lune = ROOT / 'lune'
        if not lune.is_file():
            self.skipTest('Lune unavailable')
        code = '''local rng = require('../core/io/random')
for _, seed in ipairs({0,1,-1,12345,4294967295,9007199254740991,-9007199254740991}) do
    local r = rng.new(seed)
    local words = {}
    for i = 1, 10 do words[i] = string.format('%.0f', r:NextInteger(0,4294967295)) end
    print(string.format('%.0f',seed),table.concat(words,','))
end
'''
        with tempfile.NamedTemporaryFile(mode='w', suffix='.luau', dir=ROOT / 'tests') as source:
            source.write(code)
            source.flush()
            result = subprocess.run([str(lune), 'run', source.name], cwd=ROOT,
                                    capture_output=True, text=True, timeout=30)
        self.assertEqual(result.returncode, 0, result.stderr)
        lines = result.stdout.splitlines()
        self.assertEqual(len(lines), 7)
        for line in lines:
            seed, values = line.split()
            self.assertEqual([int(v) for v in values.split(',')], reference(int(seed)))
