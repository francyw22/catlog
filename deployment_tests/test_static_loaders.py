"""Data-only loader extraction regressions. Never run submitted Lua."""
import unittest
from unittest.mock import patch
from catlog.generic.lexer import tokenize
from catlog.static_loaders import literal_loader, http_loader, MAX_BYTES
from catlog.recovery import recover_source, can_recover_without_runtime


def extract(text):
    return literal_loader(tokenize(text))


class LiteralExpressionTests(unittest.TestCase):
    def test_plain_literal_and_parentheses(self):
        for source in ['loadstring("print(1)")()', 'return loadstring((("print(1)")))();;',
                       'assert(loadstring("print(1)"))()', 'load "print(1)"(...)']:
            with self.subTest(source=source):
                self.assertEqual(extract(source), b'print(1)')

    def test_decimal_and_hex_char(self):
        self.assertEqual(extract('loadstring(string.char(0x70,114,105,110,116,40,49,41))()'), b'print(1)')

    def test_concat_and_char_mixed(self):
        self.assertEqual(extract('loadstring("pri" .. string.char(110,116) .. "(1)")()'), b'print(1)')

    def test_array_concat_and_separator(self):
        self.assertEqual(extract('loadstring(table.concat({"print"; "(1)",}))()'), b'print(1)')
        self.assertEqual(extract('loadstring(table.concat({"return","1"}," "))()'), b'return 1')

    def test_reverse_data(self):
        self.assertEqual(extract('loadstring(string.reverse(")1(tnirp"))()'), b'print(1)')

    def test_repeat_data(self):
        self.assertEqual(extract('loadstring("return "..string.rep("1",3))()'), b'return 111')

    def test_bad_char_ranges(self):
        for value in ['256','-1','1.5','1e2','0x100','foo()','0/0']:
            self.assertIsNone(extract('loadstring(string.char('+value+'))()'))

    def test_no_arbitrary_calls_or_member_access(self):
        for source in ['loadstring(untrusted())()', 'loadstring(string.dump(fn))()',
                       'loadstring(table.concat(items))()', 'loadstring(foo.bar)()',
                       'loadstring(string.char(table.unpack(data)))()']:
            self.assertIsNone(extract(source))

    def test_trailing_effects_are_not_discarded(self):
        self.assertIsNone(extract('loadstring("return 1")(); print("outer")'))

    def test_local_shadowing_whole_program_is_not_matched(self):
        self.assertIsNone(extract('local string={char=function()end}; loadstring(string.char(1))()'))

    def test_literal_data_never_claimed_complete(self):
        result=recover_source(b'loadstring(string.char(112,114,105,110,116,40,49,41))()')
        self.assertEqual(result.output,b'print(1)')
        self.assertFalse(result.ok)
        self.assertFalse(result.metadata['payload_executed'])
        self.assertFalse(result.metadata['wrapper_error_equivalence'])

    def test_nested_literal_loaders(self):
        result=recover_source(b'loadstring([=[loadstring("print(1)")()]=])()')
        self.assertEqual(result.output,b'print(1)')
        self.assertEqual(result.metadata['literal_loader_depth'],2)

    def test_depth_limit_no_recursion_failure(self):
        self.assertIsNone(extract('loadstring('+'('*40+'"return 1"'+')'*40+')()'))

    def test_item_budget(self):
        self.assertIsNone(extract('loadstring(string.char('+','.join(['65']*4097)+'))()'))

    def test_rep_size_budget_before_allocation(self):
        self.assertIsNone(extract('loadstring(string.rep("'+'a'*1024+'",4096))()'))

    def test_bare_http_loader_is_not_literal_source(self):
        self.assertIsNone(extract('loadstring(game:HttpGet("https://example.com/a"))()'))


class HttpGrammarTests(unittest.TestCase):
    def test_http_colon_dot_and_async(self):
        for source in ['loadstring(game:HttpGet("https://example.com/a"))()',
                       'return loadstring(game.HttpGet(game,"https://example.com/a"))();',
                       'loadstring(game:HttpGetAsync("https://example.com/".."a"))()']:
            self.assertEqual(http_loader(tokenize(source)),'https://example.com/a')

    def test_http_extra_effects_not_lost(self):
        for source in ['loadstring(game:HttpGet("https://example.com/a"))();warn(1)',
                       'loadstring(game:HttpGet(geturl()))()',
                       'loadstring(game:HttpPost("https://example.com/a"))()',
                       'loadstring(game.HttpGet(other,"https://example.com/a"))()']:
            self.assertIsNone(http_loader(tokenize(source)))

    def test_preflight_allows_static_loader_without_runtime(self):
        self.assertTrue(can_recover_without_runtime(b'loadstring(game:HttpGet("https://example.com/a"))()'))
        self.assertTrue(can_recover_without_runtime(b'assert(loadstring("print(1)"))()'))
        self.assertFalse(can_recover_without_runtime(b'print(1)'))

    def test_url_budget(self):
        self.assertIsNone(http_loader(tokenize('loadstring(game:HttpGet("https://example.com/'+'a'*4096+'"))()')))


if __name__=='__main__':
    unittest.main()
