# Sample-derived scalar/parser helpers; no compiler imports.
import re,struct,zlib
MASK=0xffffffff
STR=r'"(?:\\.|[^"\\])*"'


def require(condition, message):
    if not condition:
        raise ValueError(message)

def lua_bytes(token):
    require(token.startswith('"') and token.endswith('"'), 'quoted literal required')
    text = token[1:-1]
    result = bytearray()
    i = 0
    escapes = {'n': 10, 'r': 13, 't': 9, '\\': 92, '"': 34}
    while i < len(text):
        if text[i] != '\\':
            require(ord(text[i]) < 256, 'non-byte literal')
            result.append(ord(text[i])); i += 1
        else:
            i += 1
            m = re.match(r'\d{1,3}', text[i:])
            if m:
                value = int(m[0]); require(value <= 255, 'decimal escape overflow')
                result.append(value); i += len(m[0])
            else:
                require(i < len(text) and text[i] in escapes, 'unsupported Lua escape')
                result.append(escapes[text[i]]); i += 1
    return bytes(result)

class Reader:
    def __init__(self, data):
        self.data = data; self.pos = 0

    def take(self, count):
        require(0 <= count <= len(self.data) - self.pos, 'truncated serialized data')
        value = self.data[self.pos:self.pos+count]; self.pos += count
        return value

    def number(self, fmt):
        return struct.unpack('<' + fmt, self.take(struct.calcsize('<' + fmt)))[0]

    def byte(self): return self.number('B')
    def short(self): return self.number('H')
    def word(self): return self.number('I')

def string_unseal(cipher, index, salt, keys):
    # Direct translation of the sample's Rs function: XTEA-style counter stream.
    result = bytearray()
    for offset in range(0, len(cipher), 8):
        left = index ^ salt; right = offset // 8; total = 0
        for _ in range(32):
            mix = (((right << 4) & MASK) ^ (right >> 5)) + right
            left = (left + ((mix & MASK) ^ ((total + keys[total & 3]) & MASK))) & MASK
            total = (total + 2654435769) & MASK
            mix = (((left << 4) & MASK) ^ (left >> 5)) + left
            right = (right + ((mix & MASK) ^ ((total + keys[(total >> 11) & 3]) & MASK))) & MASK
        stream = struct.pack('<II', left, right)
        result.extend(value ^ stream[i] for i, value in enumerate(cipher[offset:offset+8]))
    return bytes(result)

def parse_proto(reader, depth=0):
    require(depth < 80, 'prototype depth')
    registers = reader.short(); parameters = reader.short(); vararg = reader.byte()
    require(1 <= registers <= 8192 and parameters <= registers and vararg <= 1, 'prototype header')
    keys = [reader.word() for _ in range(3)]
    salt = reader.byte(); offsets = [reader.byte() for _ in range(4)]
    occupied = [i for off, size in zip(offsets, [1,4,4,4]) for i in range(off, off+size)]
    require(sorted(occupied) == list(range(13)), 'invalid record offsets')
    mult = reader.word(); add = reader.word(); opcode_bias = reader.byte()
    size = reader.word(); checksum = reader.word(); count = reader.short()
    require(size > 0 and size % 13 == 0 and size <= 650000 and count <= 8192, 'prototype bounds')
    program = reader.take(size)
    require(zlib.adler32(program) == checksum, 'program Adler mismatch')
    constants = []
    for index in range(1, count+1):
        tag = reader.byte()
        if tag == 0: value = None
        elif tag == 1: value = False
        elif tag == 2: value = True
        elif tag == 3: value = reader.number('d')
        elif tag == 4:
            value = string_unseal(reader.take(reader.word()), index, salt, keys+[add])
        elif tag == 5:
            sign = reader.byte(); require(sign <= 1, 'invalid infinity'); value = float('inf') if sign else -float('inf')
        elif tag == 6:
            n = reader.short(); require(n <= 8192, 'register list too long')
            value = [reader.short() for _ in range(n)]
        else: raise ValueError('unknown constant tag')
        constants.append({'tag': tag, 'value': value})
    child_count = reader.short(); require(child_count <= 512, 'too many children')
    children = [parse_proto(reader, depth+1) for _ in range(child_count)]
    instructions = []
    for start in range(0, size, 13):
        pc = start//13+1; mask = (pc*mult+add) & MASK
        op = program[start+offsets[0]] ^ ((pc+opcode_bias) & 255)
        args = [struct.unpack_from('<I', program, start+off)[0] ^ key ^ mask for off, key in zip(offsets[1:], keys)]
        instructions.append([op, *args])
    return {'registers': registers, 'parameters': parameters, 'vararg': vararg,
            'keys': keys, 'salt': salt, 'offsets': offsets,
            'record_mask': [mult,add,opcode_bias], 'constants': constants,
            'instructions': instructions, 'children': children}

def lua_literal(value):
    if isinstance(value, bytes):
        return '"'+''.join(chr(b) if 32 <= b <= 126 and b not in (34,92) else '\\%03d'%b for b in value)+'"'
    if value is None: return 'nil'
    if value is True: return 'true'
    if value is False: return 'false'
    if isinstance(value, float):
        if value == float('inf'): return 'math.huge'
        if value == -float('inf'): return '-math.huge'
        if value.is_integer(): return str(int(value))
        return repr(value)
    raise ValueError('unsupported source constant')
