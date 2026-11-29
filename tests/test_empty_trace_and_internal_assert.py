"""Regression tests for empty traces and engine-internal assertions."""
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import router


class TraceStatusTests(unittest.TestCase):
    def run_trace(self, source):
        with tempfile.TemporaryDirectory() as tmp, patch.dict(os.environ, {'CATLOG_HTTP': 'off'}):
            src, dst = Path(tmp) / 'input.luau', Path(tmp) / 'out.lua'
            src.write_text(source)
            result = router.run(src, dst, engine='envlog', timeout=20)
            return result, dst.read_text() if dst.exists() else ''

    def test_returned_closure_only_is_not_a_success(self):
        result, trace = self.run_trace('return function() print("not executed") end')
        self.assertFalse(result[0])
        self.assertIn('no executable script code', result[1].lower())
        self.assertNotIn('not executed', trace)

    def test_internal_asserts_are_not_logged_but_script_asserts_are(self):
        result, trace = self.run_trace('''assert(true, "direct")
local r = Random.new(123)
local x = r:NextInteger(1, 9)
assert(x >= 1 and x <= 9, "result")
pcall(function() assert(true, "nested") end)
print("done")
''')
        self.assertTrue(result[0], result[1])
        self.assertIn('assert(true, "direct")', trace)
        self.assertIn('assert(true, "result")', trace)
        self.assertIn('assert(true, "nested")', trace)
        self.assertNotIn('NextInteger expects', trace)
        self.assertNotIn('seed must be', trace)

    def test_failing_script_assert_is_not_suppressed(self):
        result, trace = self.run_trace('assert(false, "script failure")')
        self.assertFalse(result[0])
        self.assertIn('assert(false, "script failure")', trace)

if __name__ == '__main__':
    unittest.main()
