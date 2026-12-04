"""Small local timing exercise; includes Lune startup, no total heap/RSS claim."""
import json,statistics,subprocess,tempfile,time
from pathlib import Path
import streaming_experiment as lab
ROOT=Path(__file__).resolve().parent


def main():
    rows=[]
    fixtures={'small':b'return 7+5','loop_5000':b'local s=0;for i=1,5000 do s+=i end;return s','string_50000':b'return "'+b'x'*50000+b'"'}
    # Driver validates without printing large results.
    for name,source in fixtures.items():
        for mode,generator in [('base_715',lab.vm.obfuscate_vm),('private_vm_lab3',lab.obfuscate_streaming)]:
            durations=[]
            with tempfile.TemporaryDirectory() as td:
                sample=Path(td)/'sample.lua';sample.write_bytes(generator(source))
                prefix=(ROOT/'execute_fixture.luau').read_text().split('local result = table.pack',1)[0]
                check={'small':'assert(f()==12)','loop_5000':'assert(f()==12502500)','string_50000':'assert(#f()==50000)'}[name]
                driver=Path(td)/'bench.luau';driver.write_text(prefix+'local f=luau.load(source,{environment=env,injectGlobals=false});'+check)
                for _ in range(3):
                    start=time.perf_counter()
                    result=subprocess.run([str(lab.BASE/'lune'),'run',str(driver),str(sample)],capture_output=True,text=True,timeout=60)
                    if result.returncode:raise RuntimeError(result.stdout+result.stderr)
                    durations.append(time.perf_counter()-start)
            rows.append({'fixture':name,'mode':mode,'harness_seconds':durations,'median_seconds':statistics.median(durations)})
    report={'measurements':rows,'scope':'3 local runs each, same output per mode during runs; process startup included; not Roblox/Delta, not statistical significance or memory benchmark'}
    (ROOT/'benchmark.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2))


if __name__=='__main__':main()
