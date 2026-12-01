"""Compare Python decoding to the original Lua accessors; never dispatch a handler."""
import json
from pathlib import Path
HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
from lupa.lua51 import LuaRuntime
from decode_blocks import decode_all
s=(HERE / 'vm_export.lua').read_text()
old='ql = (Xk[0X8] - XK[0x14]) % BW[0x44];'
assert s.count(old)==1
s=s.replace(old,'ql = __volt_test_seed or (Xk[0X8] - XK[0x14]) % BW[0x44];')
s=s.replace('if qQ ~= 1 then','if qQ ~= 1 and not __volt_test_seed then')
needle='local function oP(oG, od)'
assert s.count(needle)==1
s=s.replace(needle,'''__volt_test_decode=function(pc,seed)
    qm[1]=nil; __volt_test_seed=seed;
    qS(pc);
    local block=qu[pc]; local values={};
    for i=1,block[3]+block[10][3] do
        values[i]=block[42](i,rK)+rI-rr;
    end;
    return values;
end;
'''+needle)
lua=LuaRuntime(encoding=None,unpack_returned_tuples=True,max_memory=384*1024*1024,register_eval=False,register_builtins=False)
lua.execute(b'os=nil;io=nil;package=nil;require=nil;dofile=nil;loadfile=nil;python=nil')
root=lua.execute(s.encode());root[b'lookup'](root[b'entry'],lua.eval(b'function()end'),True,root[b'key'])
words=0
for pc,d in decode_all().items():
    values=lua.globals()[b'__volt_test_decode'](pc,d['seed'])
    expected=d['words']+d['trailers'];actual=[values[i+1] for i in range(len(expected))]
    assert actual==expected,(pc,actual,expected)
    words+=len(expected)
print(json.dumps({'lua_python_blocks_identical':len(decode_all()),'words_and_trailers_identical':words,'payload_handlers_executed':False}))
