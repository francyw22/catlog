from pathlib import Path
HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
import sys,json
sys.path.insert(0, str(ROOT))
from catlog.volt.backend import unpack
from lupa.lua51 import LuaRuntime
from catlog.volt.recovered import INPUT_SHA256
import hashlib
import argparse
parser = argparse.ArgumentParser(description='Audit an explicitly supplied, hash-verified Volt specimen')
parser.add_argument('source', type=Path)
raw = parser.parse_args().source.read_bytes()
if hashlib.sha256(raw).hexdigest() != INPUT_SHA256:
 raise ValueError('Audit only accepts the exact reviewed fixture')
s,_=unpack(raw.decode('utf-8'))
a=s.index('                    bq = function(');b=s.index('                    bt =',s.index('                        pN(pz);',a))
s=s[:a]+s[b:]
s=s.replace('return bq(bd, bQ, nil, {}, 0, 0X30, true, bp);','return {entry=bd,lookup=bQ,key=by,BW=BW};')
s=s.replace('return function(Id, Iy, II, Ir, IK)','__volt_macros=yF; return function(Id, Iy, II, Ir, IK)')
s=s.replace('return Xa, ys(Nc, rk, nil, nil, nil, nil, yO), nil;', '__volt_descriptors=XV; return Xa, ys(Nc, rk, nil, nil, nil, nil, yO), nil;')
s=s.replace('return Xr(NF, Ne, NO);','__volt_records=__volt_records or {}; __volt_records[Nt]=NF; return Xr(NF, Ne, NO);')
s=s.replace('local XZ = ry;', '__volt_constant=function(index,key) local value=KH(XK[1][index],key,XC); if type(value)=="string" or type(value)=="table" then local wrap={value,_index=index+XK[8]}; bh(wrap); bK(wrap); value=wrap[1] end; return value end; __volt_aliases=ry; local XZ = ry;')
(HERE / 'vm_export.lua').write_text(s)
lua=LuaRuntime(encoding=None,unpack_returned_tuples=True,max_memory=384*1024*1024,register_eval=False,register_builtins=False)
lua.execute(b'os=nil;io=nil;package=nil;require=nil;dofile=nil;loadfile=nil;python=nil')
root=lua.execute(s.encode());root[b'lookup'](root[b'entry'],lua.eval(b'function()end'),True,root[b'key'])
lt=lua.eval(b'type')
def convert(v):
 if isinstance(v,bytes):return {'bytes_hex':v.hex()}
 if lt(v)==b'table':return {str(k):convert(value) for k,value in v.items()}
 if lt(v)==b'function':return '<function>'
 return v
proto=lua.globals()[b'__volt_records'][root[b'entry']];desc=lua.globals()[b'__volt_descriptors'][root[b'entry']]
if __name__=='__main__':
 for key in ('__volt_macros','__volt_aliases'):(HERE / (key+'.json')).write_text(json.dumps(convert(lua.globals()[key.encode()]),indent=2))
 (HERE / 'entry_proto.json').write_text(json.dumps(convert(proto),indent=2))
 print('descriptor',convert(desc))
 print('proto fields',[(k,lt(v),len(v) if lt(v)==b'table' else v if not isinstance(v,bytes) else len(v)) for k,v in proto.items()])
 print('blocks',len(list(proto[2].items())),'constants',len(proto[1]))
