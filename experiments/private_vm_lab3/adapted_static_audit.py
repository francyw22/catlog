# Adapted only for a lexical route table literal instead of native freeze({...}).
"""Independent limited audit decoder. Python stdlib only; never executes input.

Derived by inspecting the generated runtime. No imports from Catmio, no access
of companion original-source files. Supports only the straight-line operations
listed below; this is NOT a general Luau decompiler or a blind audit.
"""
import argparse,base64,json,math,re,struct,zlib
from pathlib import Path

ALPHABET=set(b'0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz!#$%&()*+-;<=>?@^_`{|}~')
ID=r'[A-Za-z]{2,4}'


def fnv(data):
    value=2166136261
    for byte in data:value=((value^byte)*16777619)&0xffffffff
    return value


def decrypt(data,seed,stride):
    out=bytearray();prev=0
    for i,c in enumerate(data):out.append(c^((seed+i*stride)%256)^prev);prev=c
    return bytes(out)


def recover_stream(cipher,index,keys,extra,salt):
    # Independent implementation from the emitted runtime; keys remain embedded.
    out=bytearray();words=[*keys,extra]
    for offset in range(0,len(cipher),8):
        left=index^salt;right=offset//8;total=0
        for round_number in range(32):
            f=(((right<<4)^(right>>5))+right)&0xffffffff
            left=(left+(f^((total+words[total%4])&0xffffffff)))&0xffffffff
            total=(total+2654435769)&0xffffffff
            f=(((left<<4)^(left>>5))+left)&0xffffffff
            right=(right+(f^((total+words[(total>>11)%4])&0xffffffff)))&0xffffffff
        stream=left.to_bytes(4,'little')+right.to_bytes(4,'little')
        out.extend(cipher[offset+i]^stream[i] for i in range(min(8,len(cipher)-offset)))
    return bytes(out)


class Reader:
    def __init__(self,data):self.data=data;self.at=1;self.nodes=0
    def take(self,n):
        if n<0 or self.at+n>len(self.data):raise ValueError('truncated')
        b=self.data[self.at:self.at+n];self.at+=n;return b
    def unpack(self,fmt):return struct.unpack(fmt,self.take(struct.calcsize(fmt)))
    def u8(self):return self.unpack('<B')[0]
    def u16(self):return self.unpack('<H')[0]
    def u32(self):return self.unpack('<I')[0]
    def node(self,depth=1):
        self.nodes+=1
        if depth>80 or self.nodes>512:raise ValueError('limits')
        n,d,w,x1,x2,x3,s=self.unpack('<HHBIIIB')
        if not 1<=n<=8192 or d>n or w>1:raise ValueError('header')
        layout=list(self.take(4));covered=[]
        for i,off in enumerate(layout):covered.extend(range(off,off+(1 if i==0 else 4)))
        if sorted(covered)!=list(range(13)):raise ValueError('layout')
        q1,q2,q3=self.unpack('<IIB');length,checksum,count=self.unpack('<IIH')
        if not 13<=length<=650000 or length%13 or count>8192:raise ValueError('length')
        code=self.take(length)
        if zlib.adler32(code)&0xffffffff!=checksum:raise ValueError('program checksum')
        constants=[]
        for _ in range(count):
            tag=self.u8()
            if tag==0:kind,value='nil',None
            elif tag in (1,2):kind,value='bool',tag==2
            elif tag==3:kind,value='number',self.unpack('<d')[0]
            elif tag==4:
                cipher=self.take(self.u32());kind,value='string',recover_stream(cipher,len(constants)+1,[x1,x2,x3],q2,s)
            elif tag==5:
                sign=self.u8()
                if sign>1:raise ValueError('infinity')
                kind,value='number',math.inf if sign else -math.inf
            elif tag==6:
                amount=self.u16()
                if amount>8192:raise ValueError('refs')
                value=[self.u16() for _ in range(amount)]
                if any(not 1<=r<=n for r in value):raise ValueError('register refs')
                kind='refs'
            else:raise ValueError('constant tag')
            constants.append((kind,value))
        children=self.u16()
        if children>512:raise ValueError('children')
        result={'registers':n,'parameters':d,'vararg':bool(w),'constants':constants,'children':[self.node(depth+1) for _ in range(children)],'instructions':[]}
        for pc in range(0,length,13):
            pos=pc//13+1;mask=(pos*q1+q2)&0xffffffff
            op=code[pc+layout[0]]^((pos+q3)%256)
            args=[struct.unpack_from('<I',code,pc+layout[i+1])[0]^key^mask for i,key in enumerate([x1,x2,x3])]
            result['instructions'].append([op,*args])
        return result


def table_handlers(text):
    match=re.search(r'local function ('+ID+r')\(('+ID+r'),('+ID+r'),('+ID+r'),('+ID+r')\)',text)
    if not match:raise ValueError('known indirect dispatcher signature missing')
    op=match[2];formals=list(match.group(3,4,5))
    region=text[match.end():text.index('while not ',match.end())]
    lookup=re.search(r'local ('+ID+r')=('+ID+r')\[\('+op+r'\*(\d+)\+(\d+)\)%256\+1\]',region)
    if not lookup:raise ValueError('known affine route lookup missing')
    handler,routes,multiplier,salt=lookup.groups();multiplier=int(multiplier);salt=int(salt)
    if not 1<=multiplier<=255 or multiplier%2!=1 or not 0<=salt<=255:raise ValueError('invalid route parameters')
    call=re.search(r'return '+handler+r'\(('+ID+r'),('+ID+r'),('+ID+r')\)',region)
    if not call or set(call.groups())!=set(formals):raise ValueError('unsupported operand ABI')
    prefix=text[:match.start()];binding=re.search(r'local '+routes+r'=\{',prefix)
    if not binding or not prefix.endswith('};'):raise ValueError('route table boundary missing')
    content=prefix[binding.end():-2]
    pattern=r'\[(\d+)\]=function\(('+ID+r'),('+ID+r'),('+ID+r')\)(.*?)end(?=,\[\d+\]=function\(|$)'
    leaves={};previous=0
    for entry in re.finditer(pattern,content):
        if entry.start()!=previous:raise ValueError('unparsed route entry')
        slot=int(entry[1]);params=entry.group(2,3,4);body=entry[5].strip()
        opcode=((slot-1-salt)*pow(multiplier,-1,256))%256
        if not 1<=slot<=256 or opcode==0 or opcode in leaves:raise ValueError('route collision')
        canonical=('__audit_a','__audit_b','__audit_c')
        replacements={param:canonical[formals.index(argument)] for param,argument in zip(params,call.groups())}
        normalized=re.sub(r'\b(?:'+r'|'.join(re.escape(p) for p in params)+r')\b',lambda m:replacements[m[0]],body)
        leaves[opcode]={'body':normalized,'raw_body':body,'parameters':list(params),'slot':slot}
        previous=entry.end()+1
    if not leaves or previous!=len(content)+1:raise ValueError('incomplete route table')
    return leaves



def is_kpack(body,a,b,c):
    pattern=r'local ('+ID+r')=('+ID+r')\('+b+r'\);('+ID+r')\['+c+r'\]=\1;\3\['+a+r'\]=\{(.*)\}'
    match=re.fullmatch(pattern,body)
    return bool(match and match[4]=='["'+chr(92)+'110"]=1,[1]='+match[1])


def dispatcher(text):
    leaves={};a,b,c='__audit_a','__audit_b','__audit_c'
    for opcode,info in table_handlers(text).items():
        body=info['body'];kind=None
        mixed_rk=re.fullmatch(r'local ('+ID+r')='+ID+r'\('+c+r'\);'+ID+r'\['+a+r'\]='+ID+r'\['+b+r'\]\s*(//|\.\.|==|~=|<=|>=|[+*/%^<>-])\s*\1',body)
        mixed_kr=re.fullmatch(r'local ('+ID+r')='+ID+r'\('+b+r'\);'+ID+r'\['+a+r'\]=\1\s*(//|\.\.|==|~=|<=|>=|[+*/%^<>-])\s*'+ID+r'\['+c+r'\]',body)
        if mixed_rk:kind='BINARY_RK'
        elif mixed_kr:kind='BINARY_KR'
        elif is_kpack(body,a,b,c):kind='KPACK'
        elif re.fullmatch(ID+r'=\('+a+r'-1\)\*13',body):kind='JMP'
        elif re.search(r';'+ID+r'=true\s*$',body):kind='RETURN'
        elif 'for ' in body:kind='PACK'
        elif re.fullmatch(ID+r'\['+a+r'\]='+ID+r'\['+b+r'\]',body):kind='MOVE'
        elif re.fullmatch(ID+r'\['+a+r'\]='+ID+r'\('+b+r'\)',body):kind='CONST'
        elif re.fullmatch(ID+r'\['+a+r'\]='+ID+r'\['+ID+r'\('+b+r'\)\]',body):kind='GGET'
        elif re.search(ID+r'\['+a+r'\]='+ID+r'\('+ID+r'\['+b+r'\]\(',body):kind='CALL'
        if kind is None:raise NotImplementedError('unrecognized handler body: '+body[:300])
        leaves[opcode]=dict(info,kind=kind)
        if mixed_rk or mixed_kr:leaves[opcode]['operator']=(mixed_rk or mixed_kr)[2]
    if not leaves:raise ValueError('no handlers recognized')
    return leaves


def lua_string(data):
    return '"'+''.join(chr(b) if 32<=b<127 and b not in (34,92) else '\\'+str(b).zfill(3) for b in data)+'"'


def literal(kind,value):
    if kind=='string':return lua_string(value)
    if kind=='nil':return 'nil'
    if kind=='bool':return 'true' if value else 'false'
    if kind=='number':
        if not math.isfinite(value):raise NotImplementedError('nonfinite emitter')
        return str(int(value)) if value.is_integer() else repr(value)
    raise NotImplementedError('metadata as literal')


def recover_straightline(node,handlers):
    if node['children']:raise NotImplementedError('closure decompilation not implemented')
    registers={};lines=[];listing=[]
    pool=node['constants']
    def scalar(reg):
        value=registers[reg]
        if not isinstance(value,str):raise NotImplementedError('non-scalar value in expression')
        return value
    pc=1;seen=set()
    while True:
        if not 1<=pc<=len(node['instructions']):raise ValueError('jump out of bounds')
        if pc in seen:raise NotImplementedError('cyclic path; not a general control-flow decompiler')
        seen.add(pc);op,a,b,c=node['instructions'][pc-1]
        kind=handlers[op]['kind'];listing.append([pc,kind,a,b,c])
        if kind=='JMP':pc=a;continue
        pc+=1
        if kind in ('BINARY_RK','BINARY_KR'):
            left=scalar(b) if kind=='BINARY_RK' else literal(*pool[b-1])
            right=literal(*pool[c-1]) if kind=='BINARY_RK' else scalar(c)
            registers[a]='('+left+' '+handlers[op]['operator']+' '+right+')'
        elif kind=='KPACK':
            registers[c]=literal(*pool[b-1]);registers[a]=[registers[c]]
        elif kind=='CONST':registers[a]=literal(*pool[b-1])
        elif kind=='GGET':
            tag,key=pool[b-1]
            if tag!='string':raise ValueError('non-string global')
            name=key.decode('ascii')
            registers[a]=name if re.fullmatch(r'[A-Za-z_][A-Za-z_0-9]*',name) and name not in {'nil','true','false','function','end','return','local'} else 'getfenv()['+lua_string(key)+']'
        elif kind=='MOVE':registers[a]=registers[b]
        elif kind=='PACK':
            tag,refs=pool[b-1]
            if tag!='refs':raise ValueError('pack metadata')
            items=[registers[r] for r in refs]
            if c:
                if not items or not isinstance(items[-1],list):raise NotImplementedError('multiple-return expansion')
                items=items[:-1]+items[-1]
            registers[a]=items
        elif kind=='CALL':
            args=registers[c]
            if not isinstance(args,list) or any(not isinstance(x,str) for x in args):raise NotImplementedError('call args')
            expression=scalar(b)+'('+', '.join(args)+')'
            lines.append(expression);registers[a]={'call_result':expression}
        elif kind=='RETURN':
            values=registers[a]
            if not isinstance(values,list) or any(not isinstance(x,str) for x in values):raise NotImplementedError('return values depend on call; emitter does not support this')
            if values:lines.append('return '+', '.join(values))
            break
        else:raise NotImplementedError(kind)
    return '\n'.join(lines)+'\n',listing


def serializable(value):
    if isinstance(value,bytes):return {'bytes_hex':value.hex(),'utf8':value.decode('utf-8',errors='replace')}
    if isinstance(value,dict):return {k:serializable(v) for k,v in value.items()}
    if isinstance(value,(list,tuple)):return [serializable(v) for v in value]
    return value


def custom_envelope(text,encoded):
    profiles=[]
    for match in re.finditer(r'"((?:\\[0-9]{3}){106})"',text):
        profile=bytes(int(x)for x in re.findall(r'\\([0-9]{3})',match[1]))
        if set(profile[:85])!=ALPHABET or sorted(profile[85:90])!=list(range(5)):continue
        state,mul,add,length=struct.unpack('<IIII',profile[90:])
        if not 1<=mul<=65535 or mul%2!=1 or length>2097152 or len(encoded)!=(length+3)//4*5:continue
        profiles.append((profile,state,mul,add,length))
    if len(profiles)!=1:raise ValueError('custom profile not unique')
    profile,state,mul,add,length=profiles[0];lookup={chr(c):i for i,c in enumerate(profile[:85])};order=profile[85:90];out=bytearray()
    for offset in range(0,len(encoded),5):
        word=0
        for index in order:word=word*85+lookup[encoded[offset+index]]
        if word>0xffffffff:raise ValueError('custom word overflow')
        out.extend((word^state).to_bytes(4,'little'));state=(state*mul+word+add)&0xffffffff
    if any(out[length:]):raise ValueError('custom noncanonical tail')
    return bytes(out[:length])


def audit(path,outdir,emit=True):
    data=Path(path).read_bytes()
    if len(data)>3*1024*1024:raise ValueError('audit input limit')
    text=data.decode('ascii');candidates=[]
    for match in re.finditer(r'"((?:\\.|[^"\\])*)"',text):
        candidate=match[1].encode()
        if len(candidate)>=100 and set(candidate)<=ALPHABET:candidates.append(candidate)
    if not candidates:raise ValueError('base85 literal not recognized')
    cipher=custom_envelope(text,max(candidates,key=len).decode());seed=cipher[0]^7
    candidates=[]
    for stride in range(1,256,2):
        prefix=decrypt(cipher[:42],seed,stride)
        try:
            # Fast rejection avoids parsing the padding for 128 guesses.
            n,d,w=struct.unpack_from('<HHB',prefix,1)
            if not 1<=n<=8192 or d>n or w>1:continue
            layout=list(prefix[19:23]);covered=[]
            for i,off in enumerate(layout):covered.extend(range(off,off+(1 if i==0 else 4)))
            if sorted(covered)!=list(range(13)):continue
            raw=decrypt(cipher,seed,stride);reader=Reader(raw);node=reader.node()
            candidates.append((raw,reader,node,stride))
        except (ValueError,struct.error,IndexError):continue
    if len(candidates)!=1:raise ValueError('ambiguous transport parameters')
    raw,reader,node,stride=candidates[0]
    checks=re.search(r'if '+ID+r'\*65536\+'+ID+r'~=(\d+) or '+ID+r'~=(\d+)\s*then',text)
    if not checks:raise ValueError('bootstrap checks not recognized')
    assert zlib.adler32(raw)&0xffffffff==int(checks[1]);assert fnv(raw)==int(checks[2])
    target=Path(outdir);target.mkdir(parents=True,exist_ok=True)
    report={'input':Path(path).name,'bytes':len(data),'sealed_bytes':len(cipher),'useful_bytes':reader.at,'padding_bytes':len(raw)-reader.at,'transport_checks_verified':True,'stateful_custom_envelope_decoded':True,'original_source_read':False,'compiler_modules_imported':False,'exact_source_recovered_claim':False,'scope':'Known generated 7.15 format; fused operations, routes and embedded keys recoverable. Not a blind or general decompiler.'}
    if emit:
        handlers=dispatcher(text);source,listing=recover_straightline(node,handlers)
        (target/'recovered_equivalent.luau').write_text(source)
        (target/'handler_analysis.json').write_text(json.dumps(handlers,indent=2)+'\n')
        (target/'disassembly.json').write_text(json.dumps(listing,indent=2)+'\n')
        report['equivalent_straightline_source_emitted']=True
    (target/'decoded_tree.json').write_text(json.dumps(serializable(node),indent=2)+'\n')
    (target/'audit.json').write_text(json.dumps(report,indent=2)+'\n')
    return report


if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('input');p.add_argument('outdir');p.add_argument('--constants-only',action='store_true');args=p.parse_args()
    print(json.dumps(audit(args.input,args.outdir,emit=not args.constants_only),indent=2))
