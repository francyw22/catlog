"""Static string-layer unpacker for an audited Voltfuscator 8.1 scaffold.

This is NOT a VM devirtualizer. No uploaded source, VM handlers or original
entrypoint are executed. Only bytes from matched literals reach the installed
string-pool decoder, in a resource-limited child process.
"""
from pathlib import Path
import hashlib
import json

from catlog.orvyn.lexer import tokenize, signature, ProfileMismatch
from catlog.output import brand_lua

HERE = Path(__file__).resolve().parent


class UnsupportedVolt(ValueError):
    pass


class InvalidVolt(ValueError):
    pass


def identify(source):
    profile = json.loads((HERE/'profile.json').read_text())
    try:
        tokens = tokenize(source)
    except (ProfileMismatch, UnicodeError) as exc:
        raise UnsupportedVolt('Input cannot be matched to the audited Voltfuscator profile') from exc
    literals = [t.value for t in tokens if t.kind == 'string']
    if signature(tokens) != profile['signature'] or len(literals) != profile['literal_count']:
        raise UnsupportedVolt('No audited Voltfuscator scaffold matches this input')
    if not all(hashlib.sha256(literals[int(i)]).hexdigest() == value
               for i, value in profile['fixed_literal_sha256'].items()):
        raise UnsupportedVolt('Voltfuscator control literals do not match this profile')
    return profile, literals


def outer_strings(literals):
    index_data, encrypted = literals[28], literals[29]
    if len(index_data) != 652 or len(encrypted) != 3580:
        raise InvalidVolt('Invalid outer container lengths')
    index = {}
    offset = 0
    acc, multiplier, pending, checksum = 0, 1, None, 5381
    for byte in index_data:
        checksum = (checksum * 33 + byte) % 2147483647
        value = ((byte - 33 - 13) * 23) % 84
        acc += value % 42 * multiplier
        if acc > 2147483646 or multiplier > 2147483647:
            raise InvalidVolt('Outer index overflow')
        if value >= 42:
            multiplier *= 42
            continue
        if acc < 1:
            raise InvalidVolt('Invalid outer index value')
        if pending is None:
            pending = acc
        else:
            if not 10 <= acc < 941 or acc % 5 or offset + acc > len(encrypted) or pending in index:
                raise InvalidVolt('Invalid outer string boundaries')
            index[pending] = offset, acc
            offset += acc
            pending = None
        acc, multiplier = 0, 1
    if pending is not None or multiplier != 1 or acc or len(index) != 93 or offset != 3580 or checksum != 129968445:
        raise InvalidVolt('Outer index authentication failed')

    def decrypt(key, seed):
        offset, length = index[key]
        state = (key + 0xb562 + seed) % 65521
        check = (key + 0xb562 + seed) % 2147483647
        plain = bytearray()
        for pos in range(offset, offset + length, 5):
            number = 0
            for byte in encrypted[pos:pos+5]:
                number = number * 85 + byte - 33
            if not 0 <= number < 2**32:
                raise InvalidVolt('Invalid base85 group')
            for cipher in number.to_bytes(4, 'big'):
                n = len(plain)
                state = (state * 208 + 2836 + n) % 65521
                byte = (cipher - state % 256) % 256
                state = (state + cipher) % 65521
                if n < 4 or n >= 8:
                    check = (check * 33 + byte) % 2147483647
                plain.append(byte)
        size = int.from_bytes(plain[:4], 'little')
        expected = int.from_bytes(plain[4:8], 'little')
        if size > len(plain)-8 or len(plain)-8-size > 3 or check != expected:
            raise InvalidVolt('Outer string authentication failed')
        return bytes(plain[8:8+size])

    result = {}
    for key in index:
        for seed in (0, 0xdb60**2):
            try:
                result[key] = decrypt(key, seed)
                break
            except InvalidVolt:
                continue
        else:
            raise InvalidVolt('Outer string authentication failed')
    return result


def literal(value):
    if value is None:
        raise InvalidVolt('Unresolved string-pool lookup')
    if isinstance(value, bool):
        return str(value).lower()
    if isinstance(value, (int, float)):
        if not isinstance(value, int) and not value.is_integer():
            raise InvalidVolt('Unexpected non-integer lookup result')
        return str(int(value))
    if not isinstance(value, bytes):
        raise InvalidVolt('Unsupported lookup value type')
    # Fixed-width decimal escapes cannot consume digits from the next byte.
    return '"' + ''.join(chr(b) if 32 <= b < 127 and b not in (34, 92)
                         else '\\%03d' % b for b in value) + '"'


def unpack(source):
    profile, literals = identify(source)
    outer = outer_strings(literals)
    # Outer names select host Lua primitives inside the installed decoder.
    # Authenticate AND pin them: a valid re-encryption must not redirect a
    # primitive lookup to loadstring or another attacker-chosen callable.
    if set(outer) != {int(k) for k in profile['outer_string_sha256']} or not all(
            hashlib.sha256(outer[int(k)]).hexdigest() == expected
            for k, expected in profile['outer_string_sha256'].items()):
        raise UnsupportedVolt('Outer decoder names/data require a new audited profile')
    raw_bw = outer[1036428923]
    if len(raw_bw) != 742:
        raise InvalidVolt('Invalid numeric parameter table')
    bw = [int.from_bytes(raw_bw[i:i+7], 'little') for i in range(0, len(raw_bw), 7)]
    # The installed inner decoder is audited for these crypto parameters.
    if hashlib.sha256(raw_bw).hexdigest() != profile['numeric_parameters_sha256']:
        raise UnsupportedVolt('Numeric decoder parameters require a new audited profile')
    template = (HERE/'strings.lua').read_bytes()
    render_bytes = (HERE/'render.json').read_bytes()
    if (hashlib.sha256(template).hexdigest() != profile['inner_template_sha256'] or
            hashlib.sha256(render_bytes).hexdigest() != profile['render_sha256']):
        raise InvalidVolt('Installed Voltfuscator templates failed their integrity checks')
    from lupa.lua51 import LuaRuntime
    lua = LuaRuntime(encoding=None, unpack_returned_tuples=True, register_eval=False,
                     register_builtins=False, max_memory=256*1024*1024)
    lua.execute(b'os=nil;io=nil;package=nil;require=nil;dofile=nil;loadfile=nil;python=nil;debug=nil')
    lua.globals()[b'__volt_BW'] = lua.table_from(bw)
    lua.globals()[b'__volt_outer'] = lua.table_from(outer)
    lua.globals()[b'__volt_literals'] = lua.table_from(literals)
    try:
        decoder = lua.execute(template)[b'decode']
        segments = json.loads(render_bytes)
        output = []
        lookups = {}
        for part in segments:
            if isinstance(part, str):
                output.append(part)
            elif 'input' in part:
                output.append(literal(literals[part['input']]))
            elif 'bw' in part:
                output.append('{' + ', '.join(map(str, bw)) + '}')
            elif 'outer' in part:
                output.append(literal(outer[part['outer']]))
            else:
                args = tuple(part['inner'])
                if args not in lookups:
                    lookups[args] = decoder(*args)
                output.append(literal(lookups[args]))
        rendered = ''.join(output)
        # A decoded literal can be the base of an index expression. Lua/Luau
        # require parentheses there: ("")["char"], not ""["char"].
        tokens = tokenize(rendered)
        for i in range(len(tokens)-2, -1, -1):
            token = tokens[i]
            if token.kind == 'string' and tokens[i+1].text == '[':
                rendered = rendered[:token.start] + '(' + token.text + ')' + rendered[token.end:]
        data = brand_lua(rendered.encode()).decode()
        metadata = dict(profile=profile['id'], stage='static string-layer unpacking',
                        outer_strings=len(outer), inner_lookups=len(lookups),
                        vm_remaining=True, complete_devirtualization=False,
                        payload_executed=False,
                        input_sha256=hashlib.sha256(source.encode()).hexdigest())
        return data, metadata
    except (InvalidVolt, UnsupportedVolt):
        raise
    except Exception as exc:
        raise InvalidVolt('Voltfuscator string-pool decoding failed') from exc
