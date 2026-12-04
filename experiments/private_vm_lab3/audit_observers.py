"""Host primitive observers on our reviewed fixture; not a blind decompiler."""
import json,os,subprocess,sys,tempfile
from pathlib import Path
ROOT=Path(__file__).resolve().parent
BASE=Path(os.environ.get('CATMIO_SOURCE_ROOT',ROOT/'bot_completo'))
if not BASE.exists():BASE=Path('/home/user/catlog_current')

SETUP='''local observation={xor_calls=0,fromstring_calls=0,readu32_calls=0,writeu8_calls=0,function_fields_frozen=0,validator_calls={},dispatch_calls={},concat_strings={}};
env.bit32=table.clone(bit32);env.buffer=table.clone(buffer);env.table=table.clone(table);
env.bit32.bxor=function(...)observation.xor_calls+=1;return bit32.bxor(...)end;
env.buffer.fromstring=function(...)observation.fromstring_calls+=1;return buffer.fromstring(...)end;
env.buffer.readu32=function(...)observation.readu32_calls+=1;return buffer.readu32(...)end;
env.buffer.writeu8=function(...)observation.writeu8_calls+=1;return buffer.writeu8(...)end;
env.table.concat=function(...)local s=table.concat(...);local h={};for i=1,#s do h[i]=string.format("%02x",string.byte(s,i))end;table.insert(observation.concat_strings,table.concat(h));return s end;
env.table.freeze=function(t)
 for key,fn in t do
  if type(fn)=="function" then
   observation.function_fields_frozen+=1;local original=fn;
   t[key]=function(...)
    local q=table.pack(...);
    if q.n==4 and type(q[1])=="table" and type(q[2])=="number" and type(q[3])=="number" and type(q[4])=="number" then table.insert(observation.validator_calls,{tostring(key),q[2],q[3],q[4]})end;
    if q.n==3 and type(q[1])=="number" and type(q[2])=="number" and type(q[3])=="number" then table.insert(observation.dispatch_calls,{tostring(key),q[1],q[2],q[3]})end;
    return original(...)
   end;
  end;
 end;
 return table.freeze(t)
end;
'''


def audit(sample,out):
    out=Path(out);out.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory() as td:
        driver=Path(td)/'observer.luau';capture=Path(td)/'capture.json'
        tail='local values=table.pack(f());observation.results={};for i=1,values.n do observation.results[i]=values[i]end;'+f'fs.writeFile({json.dumps(str(capture))},serde.encode("json",observation));'
        prefix=(ROOT/'execute_fixture.luau').read_text().split('local result = table.pack',1)[0]
        driver.write_text(prefix+SETUP+'local f=luau.load(source,{environment=env,injectGlobals=false});'+tail)
        result=subprocess.run([str(BASE/'lune'),'run',str(driver),str(Path(sample).resolve())],capture_output=True,text=True,timeout=30)
        if result.returncode:raise RuntimeError(result.stdout+result.stderr)
        captured=json.loads(capture.read_text())
    (out/'host_observations.json').write_text(json.dumps(captured,indent=2)+'\n')
    return captured


if __name__=='__main__':
    import argparse
    p=argparse.ArgumentParser();p.add_argument('sample');p.add_argument('output');a=p.parse_args();print(json.dumps(audit(a.sample,a.output),indent=2))
