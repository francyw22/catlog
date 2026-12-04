"""Opt-in authenticated Catmio service client. Never falls back on remote errors."""
import asyncio
import hashlib
import json
import re
from urllib.parse import urlsplit
import aiohttp

ERRORS={'empty input','service input exceeds 128 KiB','VM compiler limit reached','VM output validation failed',
        'Luau syntax validation failed','Luau syntax validation timed out','binary input is not supported',
        'input must be UTF-8 Luau text','output exceeds the configured limit'}


def endpoint(base):
    try:
        parts=urlsplit(base)
        if (parts.scheme!='https' or not parts.hostname or parts.username is not None or parts.password is not None
                or parts.query or parts.fragment or parts.path not in ('','/') or parts.port not in (None,443)):
            raise ValueError()
    except ValueError:raise ValueError('remote API URL must be an HTTPS origin without credentials or a path') from None
    return base.rstrip('/')+'/api/obfuscate'


async def request_obfuscation(source,base,key,*,timeout=30,max_output=2*1024*1024):
    try:url=endpoint(base)
    except ValueError as exc:return None,str(exc)
    if not isinstance(key,str) or not 16<=len(key)<=512:return None,'remote API credentials are missing or invalid'
    if len(source)>128*1024:return None,'remote service input exceeds 128 KiB'
    maximum=max(0,min(2*1024*1024,int(max_output)))
    try:
        async with aiohttp.ClientSession(timeout=aiohttp.ClientTimeout(total=max(1,min(60,timeout)))) as session:
            async with session.post(url,json={'source':source.decode('utf-8')},headers={'Authorization':'Bearer '+key},allow_redirects=False) as response:
                if response.status in (401,403):return None,'remote service access denied; check API credentials and Vercel protection'
                if response.status==429:return None,'remote compiler is busy or rate limited; try later'
                if response.status!=200:
                    raw=await response.content.read(4097)
                    try:data=json.loads(raw) if len(raw)<=4096 else {};error=data.get('error','') if isinstance(data,dict) else ''
                    except (ValueError,UnicodeError):error=''
                    if isinstance(error,str) and (error in ERRORS or re.fullmatch(r'VM subset unsupported at line [1-9][0-9]{0,6}',error)):
                        return None,error
                    return None,'remote compilation failed; no output was sent'
                out=bytearray()
                async for chunk in response.content.iter_chunked(65536):
                    out.extend(chunk)
                    if len(out)>maximum:return None,'remote output exceeds the configured limit'
                payload=bytes(out);h=response.headers
                if (not payload or h.get('X-Catmio-Version')!='7' or h.get('X-Catmio-Executed')!='false'
                        or h.get('X-Catmio-Syntax-Validated')!='true'
                        or h.get('X-Catmio-Input-SHA256')!=hashlib.sha256(source).hexdigest()
                        or h.get('X-Catmio-Output-SHA256')!=hashlib.sha256(payload).hexdigest()):
                    return None,'remote output verification failed; no output was sent'
                return payload,'finished: Catmio VM v7; authenticated remote compiler'
    except asyncio.CancelledError:raise
    except (aiohttp.ClientError,asyncio.TimeoutError,UnicodeError):return None,'remote compiler unavailable or timed out; no output was sent'
