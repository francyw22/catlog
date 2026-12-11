"""Offline exact-input source reconstruction, no Lua evaluation or requests.
Usage: python tests/rebuild_helio_sample.py INPUT.lua OUTPUT_DIRECTORY
Emitted oracle Lua is data for independently isolated tests, never executed here.
"""
from pathlib import Path
import ast,hashlib,json,math,sys
INPUT=Path(sys.argv[1]);W=Path(sys.argv[2]);W.mkdir(parents=True,exist_ok=True)
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from catlog.generic.lexer import tokenize
from catlog.generic.backend import quote
S=INPUT.read_text();assert hashlib.sha256(S.encode()).hexdigest()=='18dc9b4a0c4c69c4eda1642a29ab976d2ea609d7edb6e1e881342f2377ae93db'
T=tokenize(S);texts=[t.text for t in T]
def expr(text):
 tree=ast.parse(text.replace('^','**'),mode='eval');count=0
 def walk(n,depth=0):
  nonlocal count
  count+=1
  if count>256 or depth>32:raise ValueError('arithmetic budget')
  if isinstance(n,ast.Expression):v=walk(n.body,depth+1)
  elif isinstance(n,ast.Constant)and type(n.value)in(int,float):v=float(n.value)
  elif isinstance(n,ast.UnaryOp)and isinstance(n.op,(ast.UAdd,ast.USub)):v=walk(n.operand,depth+1)*(1 if isinstance(n.op,ast.UAdd)else-1)
  elif isinstance(n,ast.BinOp)and isinstance(n.op,(ast.Add,ast.Sub,ast.Mult,ast.Div,ast.Mod,ast.Pow)):
   a,b=walk(n.left,depth+1),walk(n.right,depth+1)
   if isinstance(n.op,ast.Pow)and(abs(b)>64 or abs(a)>2**53):raise ValueError('power budget')
   v={ast.Add:lambda:a+b,ast.Sub:lambda:a-b,ast.Mult:lambda:a*b,ast.Div:lambda:a/b,ast.Mod:lambda:a%b,ast.Pow:lambda:a**b}[type(n.op)]()
  else:raise ValueError('not constant arithmetic')
  if not isinstance(v,(float,int))or not math.isfinite(v)or abs(v)>2**53:raise ValueError('number budget')
  return v
 v=walk(tree)
 if int(v)!=v:raise ValueError('not integral')
 return int(v)
def value(a,b):return expr(' '.join(texts[a:b]))
def closing(i):
 pairs={'(':')','[':']','{':'}'};stack=[]
 for j in range(i,len(T)):
  if texts[j]in pairs:stack.append(pairs[texts[j]])
  elif texts[j]in pairs.values():
   if not stack or texts[j]!=stack.pop():raise ValueError('mismatched delimiter')
   if not stack:return j
 raise ValueError('no closing delimiter')
# Locate an exact data scaffold within the hash-locked specimen.
a=next(i for i in range(len(T)-4)if texts[i:i+5]==['local','eg','=','{','}'])
i=a+5;array={}
while texts[i]=='eg':
 keys=[]
 while True:
  assert texts[i:i+2]==['eg','['];j=closing(i+1);keys.append(value(i+2,j));i=j+1
  if texts[i]=='=':i+=1;break
  assert texts[i]==',';i+=1
 vals=[]
 for p in range(len(keys)):
  assert T[i].kind=='string';vals.append(T[i].value);i+=1
  if p+1<len(keys):assert texts[i]==',';i+=1
 for k,v in zip(keys,vals):assert k not in array;array[k]=v
assert set(array)==set(range(1,len(array)+1))
assert texts[i:i+7]==['for','e',',','w','in','ipairs','(']
i+=7;assert texts[i]=='{';j=closing(i);rotations=[];k=i+1
while k<j:
 assert texts[k]=='{';end=closing(k);sep=next(p for p in range(k+1,end)if texts[p]in(',', ';'));rotations.append((value(k+1,sep),value(sep+1,end)));k=end+1
 if k<j:assert texts[k]in(',', ';');k+=1
for lo,hi in rotations:
 assert 1<=lo<=hi<=len(array)
 while lo<hi:array[lo],array[hi]=array[hi],array[lo];lo+=1;hi-=1
wg_start=S.index('local function wg(');wg_offset=expr(S[wg_start:].split('eg[e-',1)[1].split(']end',1)[0])
def wg(arg):return array[arg-wg_offset]
def mapping(name,after):
 start=next(p for p in range(after,len(T)-3)if texts[p:p+4]==['local',name,'=','{']);end=closing(start+3);p=start+4;m={}
 while p<end:
  if texts[p]=='[':
   assert T[p+1].kind=='string'and texts[p+2]==']';key=T[p+1].value.decode('latin1');p+=3
  else:key=texts[p];p+=1
  assert texts[p]=='=';p+=1;q=p;depth=0
  while q<end:
   if texts[q]=='(':depth+=1
   elif texts[q]==')':depth-=1
   if depth==0 and texts[q]in(',', ';'):break
   q+=1
  m[key]=value(p,q);p=q+1
 return m,end
map85,j=mapping('J',i);map64,j=mapping('v',j)
assert sorted(map85.values())==list(range(85));assert sorted(map64.values())==list(range(64))
def decode_container(blob):
 s=blob.decode('latin1');prefix,s=s[0],s[1:];out=bytearray()
 if prefix=='K':
  acc=0;count=0
  for k,c in enumerate(s):
   if c in map64:
    acc+=map64[c]*64**(3-count);count+=1
    if count==4:out.extend(acc.to_bytes(3,'big'));acc=0;count=0
   elif c=='=':
    out.append(acc//65536)
    if k+1>=len(s)or s[k+1]!='=':out.append((acc%65536)//256)
    break
 elif prefix=='4':
  for h in range(0,len(s),5):
   chunk=s[h:h+5];acc=0
   for k in range(5):acc=acc*85+(map85[chunk[k]]if k<len(chunk)else 84)
   if len(chunk)>1:out.extend(acc.to_bytes(4,'big')[:len(chunk)-1])
 else:return blob
 return bytes(out)
array={k:decode_container(v)for k,v in array.items()}
# Known scalar/byte-only PRNG decryption parameters; authenticated by the full
# input hash. No source or key prompt is executed. All values are public data.
C1=expr('31420419748494-(-427899)');MOD=expr('35184373063202-974370');SHIFT=expr('(1321876640-(-313099))%9246082');SEEDADD=expr('1715304362%16336232')
assert (MOD,SEEDADD)==(2**45,2)
def decrypt(cipher,seed):
 t=seed%MOD;m=seed%255+SEEDADD;queue=[];last=63;out=bytearray()
 for byte in cipher:
  if not queue:
   t=(t*53+C1)%MOD
   while True:
    m=(m*12)%257
    if m!=1:break
   e=m%32;w=SHIFT-(m-e)//32
   p=(math.floor(t/2.0**w)%2**32)/2.0**e
   c=math.floor((p%1)*2**32)+math.floor(p)
   lo=c%65536;hi=(c-lo)//65536
   queue=[lo%256,lo//256,hi%256,hi//256]
  last=(byte+queue.pop()+last)%256;out.append(last)
 return bytes(out)
scaffold_end=S.index('local e=getgenv()',S.index('local BV,dV do'))
body_start=next(i for i,t in enumerate(T)if t.start==scaffold_end)
edits=[];oracle=[];p=body_start
while p<len(T):
 if texts[p:p+6]==['dV','[','BV','(','wg','(']:
  a1=p+5;b1=closing(a1);assert texts[b1+1]==','
  end=closing(p+3);assert texts[b1+2:end]and texts[end+1]==']'
  index=value(a1+1,b1);seed=value(b1+2,end);plain=decrypt(wg(index),seed)
  edits.append((T[p].start,T[end+1].end,"("+quote(plain)+")"));oracle.append({'expr':S[T[p].start:T[end+1].end],'hex':plain.hex()});p=end+2
 elif texts[p:p+2]==['wg','(']:
  end=closing(p+1);plain=wg(value(p+2,end));edits.append((T[p].start,T[end].end,"("+quote(plain)+")"));p=end+1
 else:p+=1
body=S[scaffold_end:]
for lo,hi,new in reversed(edits):body=body[:lo-scaffold_end]+new+body[hi-scaffold_end:]
residual=[t for t in tokenize(body)if t.kind=='name'and t.text in {'eg','wg','dV','BV'}]
assert not residual,'decoder references remain'
# Keep ALL startup/access/UI logic. Only remove the authenticated unused
# string-data decoder scaffold, after every reference was replaced.
# Keep the original decoder's observable RNG consumption. The shuffled
# byte map is an identity map, but deleting its 256 random draws would change
# later math.random results in Roblox even though all strings decoded equally.
rng_scaffold = """do
    local random, char, remove = math.random, string.char, table.remove
    local pool, bytes = {}, {}
    for index = 1, 256 do pool[index] = index end
    repeat
        local index = random(1, #pool)
        local value = remove(pool, index)
        bytes[value] = char(value - 1)
    until #pool == 0
end
"""
result=S[:T[a].start]+rng_scaffold+body
(W/'decoded_strings.lua').write_text(result)
(W/'oracle_cases.json').write_text(json.dumps(oracle))
# Native oracle program consists solely of the exact public data decoder,
# followed by constant queries. No startup/game/access logic is run.
oracle_code=S[T[a].start:scaffold_end]+'\nlocal results={}\n'
for item in oracle:
 oracle_code+='do local v='+item['expr']+'; local h=v:gsub(".",function(c)return string.format("%02x",string.byte(c))end); results[#results+1]=h end\n'
oracle_code+='require("@lune/fs").writeFile("/work/oracle.txt",table.concat(results,"\\n"))\n'
(W/'oracle_input.lua').write_text(oracle_code)
report={'input_sha256':hashlib.sha256(S.encode()).hexdigest(),'input_bytes':len(S.encode()),'output_sha256':hashlib.sha256(result.encode()).hexdigest(),'output_bytes':len(result.encode()),'array_entries':len(array),'constant_replacements':len(edits),'decrypted_string_references':len(oracle),'rotation_ranges':rotations,'numeric_parameters':{'modulus':MOD,'lcg_add':C1,'bit_offset':SHIFT},'startup_logic_retained':True,'residual_decoder_identifiers':len(residual),'decoder_rng_draws_preserved':256,'whole_program_equivalence_claimed':False,'live_roblox_verified':False}
(W/'static_decode.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2));print('FIRST MAIN BODY:',body[:1300])

s=(W/'decoded_strings.lua').read_text();begin=s.index('local e=getgenv()',s.index('-- HELIO STARTUP END'))
prefix,body=s[:begin],s[begin:];folds=0
for _ in range(24):
 ts=tokenize(body);edits=[];i=0
 while i<len(ts):
  if i+2<len(ts)and ts[i].kind=='string'and ts[i+1].text=='..'and ts[i+2].kind=='string':
   edits.append((ts[i].start,ts[i+2].end,quote(ts[i].value+ts[i+2].value)));i+=3
  elif i+2<len(ts)and ts[i].text=='('and ts[i+1].kind=='string'and ts[i+2].text==')'and(i+3==len(ts)or ts[i+3].text not in {':','[','.','(','{'}and ts[i+3].kind!='string')and(i==0 or ts[i-1].text in {'(', '[', ',', '=', '..', 'return'}):
   edits.append((ts[i].start,ts[i+2].end,quote(ts[i+1].value)));i+=3
  else:i+=1
 if not edits:break
 folds+=len(edits)
 for a,b,v in reversed(edits):body=body[:a]+v+body[b:]
ts=tokenize(body);parts=[]
for t in ts:
 if t.kind=='name'and t.text in {'local','if','for','while','repeat','return','elseif'}:parts.append('\n')
 parts.append(t.text)
 parts.append('\n'if t.text==';'or(t.kind=='name'and t.text in {'then','do','else','end'})else' ')
pretty=''.join(parts)
assert [(x.kind,x.text)for x in tokenize(pretty)]==[(x.kind,x.text)for x in ts]
result=prefix+pretty
(W/'helio-dueling-grounds-source.lua').write_text(result)
r=json.loads((W/'static_decode.json').read_text());r.update(output_bytes=len(result.encode()),output_sha256=hashlib.sha256(result.encode()).hexdigest(),literal_concatenation_and_group_folds=folds,formatting_lexical_roundtrip=True)
(W/'static_decode.json').write_text(json.dumps(r,indent=2)+'\n');print(json.dumps({k:r[k]for k in ['output_bytes','output_sha256','literal_concatenation_and_group_folds','formatting_lexical_roundtrip']},indent=2))
