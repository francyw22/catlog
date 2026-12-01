from pathlib import Path
HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
import json,re,collections
p=json.loads((HERE / 'entry_proto.json').read_text());aliases=json.loads((HERE / '__volt_aliases.json').read_text());macros=json.loads((HERE / '__volt_macros.json').read_text())
MOD=2147483647
s=(HERE / 'trusted_decoder.lua').read_text();a=s.index('local qp = {');b=s.index('local qx =',a)
num=lambda s:int(s,16) if s.lower().startswith('0x') else int(s)
perm={num(k):num(v) for k,v in re.findall(r'\[(0[xX][\da-fA-F]+|\d+)\]\s*=\s*(0[xX][\da-fA-F]+|\d+)',s[a:b])}
params=[p['18'][str(i)] for i in range(1,22)]
Xo,XN,Xf,Xz,XM,XY,XS,XQ,XJ,Xl,XL,Xg,Xj,Xn,Xs,Xc,Xt,XO,Xe,XC,XF=params
pool=[p['15']['1'][str(i)] for i in range(1,len(p['15']['1'])+1)];qw=p['15']['2'];qa=p['15']['3'];qb=p['8'];blocks=p['2']
def decode_block(pc,seed):
 block=blocks[str(pc)];cipher=bytes.fromhex(block['1']['bytes_hex']);count=block['2'];nwords=count*4
 mask=(seed*131+pc*257+qb*65537)%MOD
 state=(seed+pc*XN)%MOD;data=[]
 for pos,c in enumerate(cipher):
  state=(state*Xo+(qb if pos==0 else cipher[pos-1])*257+pos+1)%MOD
  data.append((c-state%256)%256)
 def get(qt):
  if qt<=count*4:
   qr=(qt-1)%4;qe=(qt-1)//4
   qz=qe*(1+qw*3)+(0 if qr==0 else 1+((XM if qr==1 else XY if qr==2 else XS)+((pc-1)//4+qe)*Xe)%3*qw)
   size=1 if qr==0 else qw
  else:qz=count*(1+qw*3)+(qt-count*4-1)*4;size=4
  val=sum(data[qz+i]*256**i for i in range(size))
  if qt>nwords:return val%MOD
  if (qt-1)%4==0:
   ox,oa=val//16,val%16;oa=(oa-ox*ox-Xt)%16;ox=(ox-oa*oa-XO)%16
   val=((ox*16+oa)-Xt-(pc+qt-1)*XO)*Xc%256
   return perm.get(val,val)
  u=val%len(pool)+1
  val=pool[u-1]
  return u*Xz+val%2*256 if u>qa else val
 words=[get(qt) for qt in range(1,nwords+1)]
 trailers=[get(nwords+i) for i in range(1,block['3']+1)]
 return dict(pc=pc,seed=seed,mask=mask,words=words,trailers=trailers)
def nextseed(block,target,edge):
 m=(block['trailers'][edge]-block['mask']-target*Xf-block['pc']*XN-block['words'][0]*XF)%MOD
 shift=XO%29+1
 return m%(2**shift)*2**(31-shift)+m//2**shift

def branch_targets():
 a=s.index('local function If(');b=s.index('local function IL(',a);part=s[a:b];result={}
 for match in re.finditer(r'(?:if|elseif) IY == (\w+) then(.*?)(?=elseif IY ==|else\s+return Ir|\Z)',part,re.S):
  offsets=re.findall(r'Iq = IS\[(?:5|0[xX]5)\] \+ (-?(?:0[xX][a-fA-F0-9]+|\d+))',match[2]);result[num(match[1])]=[(-num(x[1:]) if x.startswith('-') else num(x)) for x in offsets]
 return result

def decode_all():
 from handlers import handlers
 branches=branch_targets();todo=[(1,(1009311675-p['20'])%MOD)];decoded={}
 while todo:
  pc,seed=todo.pop()
  if pc in decoded:
   assert decoded[pc]['seed']==seed,('seed conflict',pc)
   continue
  d=decode_block(pc,seed);op=d['words'][0]
  assert handlers[op],('unsupported opcode',pc,op)
  assert all(x==6 for x in d['words'][4::4]),('missing macro fusion',pc)
  decoded[pc]=d;block=blocks[str(pc)];targets=[]
  if block['3']:targets.append(block['4'])
  if block['3']==2:
   candidates={pc+offset for offset in branches[op]}
   assert block['4'] in candidates,(pc,'primary target mismatch',op)
   candidates.remove(block['4']);assert len(candidates)==1
   targets+=list(candidates)
  d['targets']=targets
  for edge,target in enumerate(targets):
   assert str(target) in blocks,(pc,target)
   todo.append((target,nextseed(d,target,edge)))
 # Additional blocks can be statically unreachable from the entry.
 return decoded

def const_key(d,wi):
 assert (wi-1)%512==0,('bad constant reference',wi)
 rg=pool[(wi-1)//512-1]
 qj=(d['seed']+d['pc']*XN)%MOD*Xo%MOD
 qn=qj%2097152*2147483648+(qj*Xo)%MOD
 rs=d['mask']*1048576+(d['seed']+d['pc']*17+qb*257)%MOD%1048576
 re=((rg//2-qn)%4503599627370496)-rg%2*256
 c=((re%1048576-rs%1048576-qb*257)%1048576)%len(p['1'])
 f=(re//1048576-1-rs-qb*65537-c*131)%MOD
 f=(f-1747760743)%MOD
 key=f%131072*16384+f//131072
 return c+1,key


if __name__ == '__main__':
 result = decode_all()
 (HERE / 'decoded_blocks.json').write_text(json.dumps(result, indent=2))
 print('Decoded', len(result), 'reachable candidate blocks with seed/edge/handler checks')
