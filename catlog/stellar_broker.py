"""Opt-in, narrowly scoped network broker for Stellar results.

The untrusted worker has no network. This broker only sends bounded JSON to the
hard-coded HTTPS endpoint, pins a verified public DNS address and never follows
redirects. Caller must explicitly enable it and must have consent to publish.
"""
from __future__ import annotations
import http.client
import ipaddress
import json
import re
import socket
import ssl

HOST = 'trystellar.wtf'
MAX_BODY = 4 * 1024 * 1024
MAX_RESPONSE = 65536
_URL = re.compile(r'^https://trystellar\.wtf/results/[A-Za-z0-9._-]+$')


def prepare(body: bytes) -> bytes | None:
    if not body or len(body) > MAX_BODY: return None
    try:
        parsed = json.loads(body)
        if not isinstance(parsed, dict) or not isinstance(parsed.get('content'), str): return None
        # No attacker-selected headers, URL or extra JSON fields.
        text = parsed['content']
        encoded = json.dumps({'content': text}, ensure_ascii=True, separators=(',', ':')).encode('ascii')
        return encoded if len(encoded) <= MAX_BODY else None
    except (ValueError, UnicodeError, RecursionError):
        return None


def submit(body: bytes) -> str | None:
    payload = prepare(body)
    if payload is None: return None
    try:
        records = socket.getaddrinfo(HOST, 443, type=socket.SOCK_STREAM)
        addresses = []
        for record in records:
            address = ipaddress.ip_address(record[4][0].split('%')[0])
            if not address.is_global or address.is_multicast or address.is_reserved:
                return None
            if str(address) not in addresses: addresses.append(str(address))
        if not addresses: return None
        # Pin the checked address and retain hostname for TLS SNI/verification.
        connection = http.client.HTTPSConnection(HOST, 443, timeout=10,
                                                 context=ssl.create_default_context())
        address = addresses[0]
        connection._create_connection = lambda _address, timeout, source_address=None: socket.create_connection(
            (address, 443), timeout, source_address)
        try:
            connection.request('POST', '/api/submit', payload,
                               {'Content-Type': 'application/json', 'User-Agent': 'Catmio/1'})
            response = connection.getresponse()
            if not 200 <= response.status < 300: return None
            data = response.read(MAX_RESPONSE + 1)
            if len(data) > MAX_RESPONSE: return None
            parsed = json.loads(data)
            url = parsed.get('url') if isinstance(parsed, dict) else None
            return url if isinstance(url, str) and _URL.fullmatch(url) else None
        finally:
            connection.close()
    except (OSError, ValueError, UnicodeError, RecursionError, http.client.HTTPException):
        return None
