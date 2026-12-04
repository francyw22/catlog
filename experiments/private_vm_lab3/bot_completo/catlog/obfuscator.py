"""Catmio Obf v1: reversible source packaging, not a secure VM or encryption.

Generation never evaluates submitted source. The output requires an executor's
loadstring and Roblox HttpService for local JSON parsing. These APIs can be
emulated; this is not an exclusive-environment or anti-analysis guarantee.
"""
from __future__ import annotations

import base64
import json
import secrets
import zlib

from catlog.output import BANNER

MAX_INPUT = 4 * 1024 * 1024
MAX_OUTPUT = 8 * 1024 * 1024
ALPHABET = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'


class ObfuscationError(ValueError):
    pass


def validate_source(source: bytes) -> None:
    if not source or not source.strip():
        raise ObfuscationError('empty input')
    if len(source) > MAX_INPUT:
        raise ObfuscationError('input exceeds 4 MiB')
    if b'\x00' in source:
        raise ObfuscationError('binary input is not supported')
    try:
        source.decode('utf-8')
    except UnicodeError:
        raise ObfuscationError('input must be UTF-8 Luau text') from None


def make_manifest(source: bytes) -> dict:
    validate_source(source)
    seed = secrets.randbelow(2**32)
    alphabet = list(ALPHABET)
    secrets.SystemRandom().shuffle(alphabet)
    alphabet = ''.join(alphabet)
    state = seed
    masked = bytearray(len(source))
    for i, byte in enumerate(source):
        state = (state * 1664525 + 1013904223) & 0xffffffff
        masked[i] = byte ^ ((state >> 16) & 255)
    encoded = base64.b64encode(masked).translate(bytes.maketrans(ALPHABET.encode(), alphabet.encode())).decode('ascii')
    chunks = [[i + 1, encoded[p:p + 2048]] for i, p in enumerate(range(0, len(encoded), 2048))]
    secrets.SystemRandom().shuffle(chunks)
    return {'v': 1, 'n': len(source), 's': seed, 'a': alphabet,
            'h': zlib.adler32(source) & 0xffffffff, 'd': chunks}


def unpack_manifest(manifest: dict) -> bytes:
    """Reference round-trip verifier for tests; not a security bypass service."""
    try:
        if (not isinstance(manifest,dict) or type(manifest['v']) is not int or manifest['v'] != 1
                or type(manifest['n']) is not int or not 0 < manifest['n'] <= MAX_INPUT):
            raise ValueError
        alphabet = manifest['a']
        if not isinstance(alphabet,str) or len(alphabet) != 64 or set(alphabet) != set(ALPHABET):
            raise ValueError
        chunks = manifest['d']
        if not isinstance(chunks,list) or len(chunks) > (MAX_INPUT * 4 // 3 + 2047) // 2048 + 1:
            raise ValueError
        ordered = {}
        for index, data in chunks:
            if type(index) is not int or index in ordered or not 1 <= index <= len(chunks):
                raise ValueError
            if not isinstance(data, str) or not 0 < len(data) <= 2048:
                raise ValueError
            ordered[index] = data
        value = ''.join(ordered[i] for i in range(1, len(chunks) + 1)).encode('ascii')
        value = value.translate(bytes.maketrans(alphabet.encode(), ALPHABET.encode()))
        masked = base64.b64decode(value, validate=True)
        if len(masked) != manifest['n']:
            raise ValueError
        state = manifest['s']
        if type(state) is not int or not 0 <= state < 2**32:
            raise ValueError
        out = bytearray(len(masked))
        for i, byte in enumerate(masked):
            state = (state * 1664525 + 1013904223) & 0xffffffff
            out[i] = byte ^ ((state >> 16) & 255)
        if zlib.adler32(out) & 0xffffffff != manifest['h']:
            raise ValueError
        return bytes(out)
    except (KeyError, ValueError, TypeError, UnicodeError):
        raise ObfuscationError('damaged payload') from None


# This loader has no network request, fingerprint, timed trap or anti-debug loop.
# The checksum detects corruption, not deliberate modification or key extraction.
_TEMPLATE = '''return(function(...)
local m=game:GetService("HttpService"):JSONDecode(@MANIFEST@)
local function bad() error("Catmio Obf: damaged payload",0) end
if m.v~=1 or type(m.n)~="number" or m.n<1 or m.n>4194304 or #m.a~=64 then bad() end
local p={}
for _,c in ipairs(m.d) do if type(c[1])~="number" or c[1]%1~=0 or c[1]<1 or c[1]>#m.d or p[c[1]]~=nil or type(c[2])~="string" or #c[2]>2048 then bad() end p[c[1]]=c[2] end
for i=1,#m.d do if p[i]==nil then bad() end end
local d=table.concat(p)
if #d~=math.floor((m.n+2)/3)*4 then bad() end
local t={}
for i=1,64 do local c=m.a:sub(i,i) if t[c]~=nil then bad() end t[c]=i-1 end
local r,b={},{}
local state,acc,bits,n,a,z=m.s,0,0,0,1,0
for i=1,#d do
 local c=d:sub(i,i)
 if c=="=" then break end
 local v=t[c] if v==nil then bad() end
 acc=acc*64+v bits=bits+6
 if bits>=8 then
  bits=bits-8 local q=2^bits
  local x=math.floor(acc/q) acc=acc%q
  state=(state*1664525+1013904223)%4294967296
  x=bit32.bxor(x,bit32.band(bit32.rshift(state,16),255))
  n=n+1 if n>m.n then bad() end
  a=(a+x)%65521 z=(z+a)%65521
  b[#b+1]=string.char(x)
  if #b==512 then r[#r+1]=table.concat(b) b={} end
 end
end
if n~=m.n or z*65536+a~=m.h then bad() end
if #b>0 then r[#r+1]=table.concat(b) end
local s=table.concat(r)
if type(loadstring)~="function" then error("Catmio Obf: executor loadstring is required",0) end
local f=loadstring(s,"=CatmioObf")
if type(f)~="function" then error("Catmio Obf: source compilation failed",0) end
if type(getfenv)=="function" and type(setfenv)=="function" then setfenv(f,getfenv(1)) end
return f(...)
end)(...)'''


def obfuscate(source: bytes, *, max_output: int = MAX_OUTPUT) -> bytes:
    manifest = make_manifest(source)
    # All manifest characters are ASCII. JSON quoting here uses escapes that
    # have the same meaning in a Luau short string (quotes and backslashes).
    literal = json.dumps(json.dumps(manifest, separators=(',', ':')), ensure_ascii=True)
    output = (BANNER + '\n' + _TEMPLATE.replace('@MANIFEST@', literal) + '\n').encode('ascii')
    if len(output) > min(max_output, MAX_OUTPUT):
        raise ObfuscationError('output exceeds the configured limit')
    return output
