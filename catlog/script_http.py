"""Per-job HTTPS GET broker for the mocked script HTTP helpers.

This narrows network operations; it is NOT process or filesystem isolation.
No uploaded script or downloaded response is executed by this module itself.
"""
from __future__ import annotations

import asyncio
import secrets
import time
from urllib.parse import urlsplit

from aiohttp import web
from bot.fetch import fetch


class ScriptHTTPBroker:
    MAX_REQUESTS = 16
    MAX_BODY = 2 * 1024 * 1024
    MAX_TOTAL = 4 * 1024 * 1024
    REQUEST_TIMEOUT = 25

    def __init__(self, timeout=30):
        self.token = secrets.token_urlsafe(32)
        # A cold-starting script CDN (serverless hosts answering in >10s) must
        # not kill a loader chain mid-hop, so the deadline scales with the job
        # budget instead of dying 30 seconds in.
        self.deadline = time.monotonic() + max(1, min(300, timeout))
        self.requests = 0
        self.total = 0
        self.url = ''
        self.runner = None
        self.lock = asyncio.Lock()

    async def start(self):
        app = web.Application(client_max_size=16384)
        app.router.add_post('/fetch', self.handle)
        self.runner = web.AppRunner(app, access_log=None)
        try:
            await self.runner.setup()
            site = web.TCPSite(self.runner, '127.0.0.1', 0)
            await site.start()
            port = site._server.sockets[0].getsockname()[1]
            self.url = f'http://127.0.0.1:{port}/fetch'
        except BaseException:
            await self.close()
            raise
        return self

    async def close(self):
        if self.runner is not None:
            await self.runner.cleanup()
            self.runner = None

    @staticmethod
    def response(*, body='', status=0, message='', success=False):
        return {'Body': body, 'StatusCode': status, 'StatusMessage': message,
                'Headers': {}, 'Success': success}

    async def handle(self, request):
        supplied = request.headers.get('X-Catlog-Job', '')
        if not secrets.compare_digest(supplied, self.token):
            return web.json_response(self.response(message='Unauthorized'), status=403)
        try:
            opts = await request.json()
        except (ValueError, UnicodeError):
            return web.json_response(self.response(message='Invalid request'), status=400)
        return web.json_response(await self.perform(opts))

    async def perform(self, opts):
        if not isinstance(opts, dict):
            return self.response(message='Invalid request')
        url = opts.get('Url')
        method = opts.get('Method', 'GET')
        if not isinstance(url, str) or not isinstance(method, str):
            return self.response(message='Invalid request')
        if method.upper() != 'GET' or opts.get('Body'):
            return self.response(message='Only public HTTPS GET downloads are enabled')
        if len(url) > 4096:
            return self.response(message='URL too long')
        try:
            parts = urlsplit(url)
            if parts.scheme != 'https' or not parts.hostname or parts.port not in (None, 443):
                return self.response(message='Only public HTTPS on port 443 is enabled')
        except ValueError:
            return self.response(message='Invalid URL')
        async with self.lock:
            remaining = self.deadline - time.monotonic()
            budget = min(self.MAX_BODY, self.MAX_TOTAL - self.total)
            if self.requests >= self.MAX_REQUESTS or remaining <= 0 or budget <= 0:
                return self.response(message='Job HTTP budget exhausted')
            self.requests += 1
            try:
                # Pinned-resolver fetch with SSRF checks; https_only enforced.
                result = await asyncio.wait_for(
                    fetch(url, max_bytes=budget, timeout=min(self.REQUEST_TIMEOUT, remaining), https_only=True),
                    timeout=min(self.REQUEST_TIMEOUT, remaining))
            except (asyncio.TimeoutError, OSError, ValueError):
                return self.response(message='HTTPS download failed or timed out')
            if not result.ok or result.data is None:
                return self.response(status=result.status, message=result.error or 'HTTPS download failed')
            self.total += len(result.data)
            try:
                body = result.data.decode('utf-8-sig')
            except UnicodeError:
                return self.response(message='Response is not UTF-8 text')
            return self.response(body=body, status=result.status, message='OK', success=True)
