"""Data-only ChaCha20/custom-alphabet container candidate extraction.

This is not a VM lifter and never invokes the source's decoder or handlers.
Key/nonce byte arrays are accepted only as literal data. Hash verification is
format integrity, not authenticity or evidence of payload reachability.
"""
import re
import struct
MASK = 0xffffffff


def block(key, nonce, counter=0):
    if len(key)!=32 or len(nonce)!=12 or not 0<=counter<=MASK:
        raise ValueError('invalid ChaCha20 parameters')
    initial=list(struct.unpack('<4I',b'expand 32-byte k')+struct.unpack('<8I',key)+(counter,)+struct.unpack('<3I',nonce))
    state=initial.copy()
    def qr(a,b,c,d):
        for x,y,z,n in ((a,b,d,16),(c,d,b,12),(a,b,d,8),(c,d,b,7)):
            state[x]=(state[x]+state[y])&MASK
            v=state[z]^state[x];state[z]=((v<<n)|(v>>(32-n)))&MASK
    for _ in range(10):
        for args in ((0,4,8,12),(1,5,9,13),(2,6,10,14),(3,7,11,15),
                     (0,5,10,15),(1,6,11,12),(2,7,8,13),(3,4,9,14)):
            qr(*args)
    return struct.pack('<16I',*((x+y)&MASK for x,y in zip(state,initial)))


def decrypt(data,key,nonce):
    if len(data)>2*1024*1024: raise ValueError('container limit')
    out=bytearray()
    for start in range(0,len(data),64):
        stream=block(key,nonce,start//64)
        out.extend(x^y for x,y in zip(data[start:start+64],stream))
    return bytes(out)


def rolling(data):
    h=2166136261
    for v in data: h=(h*1000003+v)&MASK
    return h


def custom64(data):
    text=data.decode('utf-8')
    alphabet=text[:64]
    if len(set(alphabet))!=64 or '$' in alphabet: raise ValueError('not this alphabet')
    payload=text[64:];end=payload.find('$')
    if end<0: raise ValueError('missing delimiter')
    indices={c:i for i,c in enumerate(alphabet)}
    out=bytearray();acc=bits=0
    for c in payload[:end]:
        if c not in indices: continue
        acc=acc*64+indices[c];bits+=6
        if bits>=8:
            bits-=8;v=acc>>bits;acc-=v<<bits;out.append(v)
    return bytes(out)


def extract(source,tokens):
    if not all(str(v) in source for v in (1634760805,857760878,2036477234,1797285236)):
        return []
    # Exact token pattern: samevariable = decoder(samevariable, {bytes}, {bytes}).
    keys=[]
    for i in range(len(tokens)-8):
        ts=tokens
        if not (ts[i].kind=='name' and ts[i+1].text=='=' and ts[i+2].kind=='name'
                and ts[i+3].text=='(' and ts[i+4].text==ts[i].text and ts[i+5].text==','):
            continue
        p=i+6;arrays=[]
        for count in (32,12):
            if p>=len(ts) or ts[p].text!='{': break
            p+=1;values=[]
            for j in range(count):
                if p>=len(ts) or ts[p].kind!='number': break
                try: v=int(ts[p].text,10)
                except ValueError: break
                if not 0<=v<=255: break
                values.append(v);p+=1
                if j<count-1:
                    if p>=len(ts) or ts[p].text!=',': break
                    p+=1
            if len(values)!=count or p>=len(ts) or ts[p].text!='}': break
            p+=1;arrays.append(bytes(values))
            if count==32:
                if p>=len(ts) or ts[p].text!=',': break
                p+=1
        if len(arrays)==2 and p<len(ts) and ts[p].text==')': keys.append(tuple(arrays))
        if len(keys)>=2: break
    # This rolling integrity check is optional; never call it authentication.
    expected=[int(x) for x in re.findall(r'if\s+__rh\s*~=\s*(\d+)\s+then\s+return\s+nil',source)]
    if len(expected)!=1: return []
    results=[]
    strings=sorted((t for t in tokens if t.kind=='string' and 256<=len(t.value)<=512*1024),key=lambda t:len(t.value),reverse=True)[:4]
    for token in strings:
        try: encrypted=custom64(token.value)
        except (ValueError,UnicodeError): continue
        for key,nonce in keys:
            plain=decrypt(encrypted,key,nonce)
            if rolling(plain)==expected[0]:
                results.append((plain,{'literal_offset':token.start,'integrity':'rolling32-matched',
                                      'key_hex':key.hex(),'nonce_hex':nonce.hex()}))
    return results
