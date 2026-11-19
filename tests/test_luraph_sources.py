import unittest
from types import SimpleNamespace as NS
from unittest.mock import AsyncMock, patch

from bot import main
from bot.fetch import FetchResult


def message(content='', attachments=(), reference=None):
    return NS(content=content, attachments=list(attachments), reference=reference)


def context(content='.luraph', *, reference=None, attachments=()):
    return NS(message=message(content, attachments, reference),
              channel=NS(id=10, fetch_message=AsyncMock()))


class LuraphSourceTests(unittest.IsolatedAsyncioTestCase):
    async def test_direct_attachment(self):
        attachment = NS(filename='input.lua', size=10, read=AsyncMock(return_value=b'print(1)'))
        result = await main._luraph_source_of(context(attachments=[attachment]))
        self.assertEqual(result, (b'print(1)', 'input.lua', ''))

    async def test_reply_code_block(self):
        ref = NS(resolved=message('```lua\nprint(42)\n```'), message_id=1, channel_id=10)
        result = await main._luraph_source_of(context(reference=ref))
        self.assertEqual(result, (b'print(42)', 'pasted.lua', ''))

    async def test_unresolved_reply_attachment(self):
        ref = NS(resolved=None, message_id=1, channel_id=10)
        ctx = context(reference=ref)
        attachment = NS(filename='file.lua', size=12, read=AsyncMock(return_value=b'print(42)'))
        ctx.channel.fetch_message.return_value = message(attachments=[attachment])
        self.assertEqual(await main._luraph_source_of(ctx), (b'print(42)', 'file.lua', ''))
        ctx.channel.fetch_message.assert_awaited_once_with(1)

    async def test_unresolved_cross_channel_is_not_fetched(self):
        ctx = context(reference=NS(resolved=None, message_id=1, channel_id=99))
        self.assertIsNone((await main._luraph_source_of(ctx))[0])
        ctx.channel.fetch_message.assert_not_awaited()

    async def test_reply_github_file_link_uses_guarded_fetch(self):
        ref = NS(resolved=message('https://github.com/a/b/blob/main/a.lua'), message_id=1, channel_id=10)
        with patch.object(main, 'fetch', new=AsyncMock(return_value=FetchResult(True, b'print(1)'))) as fetch:
            data, name, error = await main._luraph_source_of(context(reference=ref))
        self.assertEqual((data, name, error), (b'print(1)', 'a.lua', ''))
        fetch.assert_awaited_once_with('https://raw.githubusercontent.com/a/b/main/a.lua', max_bytes=main.MAX_ATTACHMENT_BYTES)

    async def test_explicit_link_takes_priority_over_reply_code(self):
        ref = NS(resolved=message('```lua\nprint(2)\n```'), message_id=1, channel_id=10)
        ctx = context('.luraph https://example.com/a.lua', reference=ref)
        with patch.object(main, 'fetch', new=AsyncMock(return_value=FetchResult(True, b'print(1)'))) as fetch:
            self.assertEqual((await main._luraph_source_of(ctx))[0], b'print(1)')
            fetch.assert_awaited_once_with('https://example.com/a.lua', max_bytes=main.MAX_ATTACHMENT_BYTES)

    async def test_usage_is_exact(self):
        handlers = {}
        class FakeBot:
            def command(self, *, name):
                def decorate(fn):
                    handlers[name] = fn
                    return fn
                return decorate
        main.register(FakeBot())
        ctx = context()
        ctx.reply = AsyncMock()
        await handlers['luraph'](ctx)
        ctx.reply.assert_awaited_once_with(
            'Use `.luraph` with a `.lua`/`.luau` file, pasted code, a reply to a message with one, or a direct link.')

    def test_other_urls_are_not_rewritten(self):
        for url in ['https://github.com/a/b/tree/main/a.lua',
                    'https://evil.example/a/b/blob/main/a.lua',
                    'https://github.com/a/b/blob/main']:
            self.assertEqual(main._github_raw_url(url), url)


if __name__ == '__main__':
    unittest.main()
