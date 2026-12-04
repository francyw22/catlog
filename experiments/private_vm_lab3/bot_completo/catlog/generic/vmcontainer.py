"""Partial data parser for the custom64/ChaCha container family.

Raw instructions are NOT devirtualized and no opcode semantics are guessed.
Constants are decoded for the initial state only; runtime-dependent keys can
produce other values. Returns data candidates, never executable Lua source.
"""
import struct
from .chacha import rolling, MASK


def chain(data, seed):
    x=seed%2147483647 or 1
    previous=(seed*7+3)%256
    out=bytearray()
    for cy in data:
        x=(x*69621)%2147483647
        y=x-x%32768
        out.append(((cy-previous)%256-(y%256)*3)%256)
        previous=cy
    return bytes(out)


def decompress(data):
    out=bytearray();p=0
    while p<len(data):
        marker=data[p];p+=1
        if marker==146:
            if p>=len(data): raise ValueError('truncated literal length')
            count=data[p];p+=1
            if p+count>len(data): raise ValueError('truncated literal')
            out.extend(data[p:p+count]);p+=count
        else:
            if p+3>len(data): raise ValueError('truncated match')
            length=data[p];distance=data[p+1]+data[p+2]*256;p+=3
            if distance<1 or distance>len(out): raise ValueError('invalid match')
            for _ in range(length): out.append(out[-distance])
        if len(out)>2*1024*1024: raise ValueError('decompression limit')
    return bytes(out)


def parse(data):
    if len(data)<48: raise ValueError('short header')
    header=struct.unpack_from('>12I',data)
    _,aliases,table_count,compressed,_,_,_,_,seed,check,code_len,string_len=header
    if aliases>4096 or table_count>4096 or compressed not in (0,1): raise ValueError('invalid header')
    start=48+4*table_count;strings_start=start+code_len
    if strings_start+string_len>len(data): raise ValueError('invalid lengths')
    code=chain(data[start:strings_start],seed)
    if compressed: code=decompress(code)
    if rolling(code)!=(check-seed)&MASK: raise ValueError('code integrity mismatch')
    p=0
    def integer():
        nonlocal p
        if p+4>len(code): raise ValueError('truncated integer')
        n=struct.unpack_from('>i',code,p)[0];p+=4;return n
    count=integer();nstrings=integer()
    if not 0<count<=4096 or not 0<=nstrings<=65536: raise ValueError('invalid counts')
    prototypes=[];instructions=0
    for fid in range(count):
        nup,clen,sled,vararg,nlocals,lkey,nregs,nparams=[integer() for _ in range(8)]
        if not (0<=nup<=4096 and 0<=clen<=200000 and 0<=sled<=2147483647 and 0<=nregs<=65536):
            raise ValueError('invalid prototype')
        words=[integer() for _ in range(clen)];upvalues=[[integer(),integer()] for _ in range(nup)]
        instructions+=clen
        prototypes.append({'id':fid,'registers':nregs,'parameters':nparams,'vararg':vararg,
                           'local_count':nlocals,'key':lkey,'sled':sled,'upvalues':upvalues,
                           'raw_words':words,'opcode_semantics':'unresolved'})
    spans=[[integer(),integer()] for _ in range(nstrings)]
    alias_table=[[integer(),integer()] for _ in range(aliases)]
    constants=[]
    for i,(offset,length) in enumerate(spans):
        if offset<0 or length<1 or offset+length>string_len: raise ValueError('invalid string span')
        sd=(seed+i*2246822519+i*i*768066)&MASK
        value=chain(data[strings_start+offset:strings_start+offset+length],sd)
        entry={'index':i+1,'type_tag':value[0],'value_hex':value[1:].hex()}
        try: entry['text']=value[1:].decode('utf-8')
        except UnicodeError: pass
        constants.append(entry)
    return {'schema':1,'kind':'partial-vm-data','complete_devirtualization':False,
            'vm_remaining':True,'payload_executed':False,'header_u32_be':list(header),
            'prototypes':prototypes,'prototype_count':count,'instruction_words':instructions,
            'constants_initial_state':constants,'constant_count':nstrings,'aliases':alias_table,
            'unparsed_code_bytes':len(code)-p,'container_trailing_bytes':len(data)-(strings_start+string_len),
            'warning':'Instruction words have no recovered opcode semantics. Constants assume runtime key modifiers equal zero.'}
