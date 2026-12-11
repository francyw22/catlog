"""Fast-delivery regressions, with synthetic data and no network/native calls."""
import ast
import os
from pathlib import Path
import types
import unittest
from unittest.mock import AsyncMock, patch

from catlog.delivery import prepare_delivery, strip_unused_packed_prefix
from catlog.output import format_trace
from catlog.public_chain import _unwrap, resolve
from catlog.generic.lexer import tokenize
from catlog.script_http import ScriptHTTPBroker


class FastOutputTests(unittest.TestCase):
    def test_default_delivery_does_not_spawn_formatter(self):
        raw=b'print("'+b'x'*300+b'")\n'
        with patch.dict(os.environ,{},clear=True), \
                patch('catlog.output.subprocess.run',side_effect=AssertionError('formatter started')), \
                patch('catlog.output.shutil.which',side_effect=AssertionError('formatter searched')):
            self.assertEqual(format_trace(raw),raw)

    def test_explicit_formatting_opt_in_remains_available(self):
        raw=b'print("'+b'x'*300+b'")\n'
        fake=types.SimpleNamespace(returncode=0,stdout=b'print("formatted")\n')
        with patch.dict(os.environ,{'CATLOG_FORMAT_OUTPUT':'on','CATMIO_STYLUA':'/synthetic/stylua'}), \
                patch('catlog.output.subprocess.run',return_value=fake)as run:
            self.assertEqual(format_trace(raw),fake.stdout)
        run.assert_called_once()
        self.assertEqual(run.call_args.kwargs['input'],raw)
        self.assertEqual(run.call_args.kwargs['timeout'],4)

    def test_ordinary_trace_does_not_construct_token_list(self):
        raw=b'local x=1\nprint(x)\n'*1000
        with patch('catlog.generic.lexer.tokenize',side_effect=AssertionError('unnecessary tokenizer')):
            self.assertEqual(strip_unused_packed_prefix(raw),(raw,False,True))

    def test_plain_buffer_code_without_fromstring_skips_prefix_lexer(self):
        raw=b'local b=buffer.create(16)\nprint(buffer.len(b))\n'
        with patch('catlog.generic.lexer.tokenize',side_effect=AssertionError('unnecessary tokenizer')):
            self.assertEqual(strip_unused_packed_prefix(raw),(raw,False,True))

    def test_comment_only_output_remains_diagnostic(self):
        with patch('catlog.generic.lexer.tokenize',side_effect=AssertionError('unnecessary tokenizer')):
            self.assertEqual(strip_unused_packed_prefix(b'-- only a comment'),(b'-- only a comment',False,False))

    def test_packed_bootstrap_still_removed(self):
        raw=b'local packed=buffer.fromstring("ANTI!!'+b'x'*200+b'")\nprint(1)\n'
        result=prepare_delivery(raw,'script error: attempt to call a nil value',ok=False)
        self.assertNotIn(b'ANTI!!',result)
        self.assertIn(b'print(1)',result)
        self.assertTrue(result.rstrip().endswith(b'attempt to call a nil value'))

    def test_source_bytes_not_shortened_by_fast_formatting(self):
        raw=b'print("'+b'x'*2000+b'")\n'
        with patch.dict(os.environ,{'CATLOG_FORMAT_OUTPUT':'off'}):
            output=prepare_delivery(raw,'finished',ok=True)
        self.assertIn(raw.rstrip(),output)
        self.assertNotIn(b'couldnt dump',output)

    def test_nonloader_declaration_skips_unwrap_tokenizer(self):
        raw=b'local x=1;print(x)'
        with patch('catlog.public_chain.tokenize',side_effect=AssertionError('duplicate parse')):
            self.assertEqual(_unwrap(raw),(raw,None))

    def test_commented_loader_still_unwraps(self):
        raw=b'-- public stage\nloadstring(game:HttpGet("https://example.com/b"))()'
        self.assertEqual(_unwrap(raw)[1],'https://example.com/b')


class FastChainTests(unittest.IsolatedAsyncioTestCase):
    async def test_plain_download_is_lexed_once_not_twice(self):
        source=b'loadstring(game:HttpGet("https://example.com/a"))()'
        body='local value=1; print(value)'
        with patch.object(ScriptHTTPBroker,'perform',AsyncMock(return_value={'Success':True,'Body':body})), \
                patch('catlog.public_chain.tokenize',wraps=tokenize)as lex:
            result=await resolve(source,timeout=5,max_output=4096,http_enabled=True)
        self.assertEqual(result.output,body.encode())
        count=sum(call.args[0]==body for call in lex.call_args_list)
        self.assertEqual(count,1)


class NoProgressRoundTripsTests(unittest.TestCase):
    def test_dump_has_no_progress_send_edit_or_delete(self):
        source=(Path(__file__).resolve().parents[1]/'bot/main.py').read_text()
        tree=ast.parse(source)
        register=next(n for n in tree.body if isinstance(n,ast.FunctionDef)and n.name=='register')
        dump=next(n for n in register.body if isinstance(n,ast.AsyncFunctionDef)and n.name=='dump')
        dump_source=ast.get_source_segment(source,dump)
        self.assertNotIn('thinking',dump_source)
        self.assertNotIn('_result_embed(',dump_source)
        self.assertNotIn('Running CatLog',dump_source)


if __name__=='__main__':
    unittest.main()
