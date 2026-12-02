"""CLI worker for static-only extraction; no uploaded code is ever invoked."""
from pathlib import Path
import json
import sys
if __package__ in (None, ''):
    sys.path.insert(0,str(Path(__file__).resolve().parents[2]))
from catlog.generic.backend import analyze, StaticLimit


def main():
    if len(sys.argv)!=3: return 2
    inp,out=map(Path,sys.argv[1:])
    try:
        if inp.stat().st_size>4*1024*1024: raise StaticLimit('input size limit')
        result=analyze(inp.read_bytes())
        if result.output: out.write_bytes(result.output)
        directory=out.parent/'static_artifacts';directory.mkdir()
        for name,data in result.artifacts:
            (directory/name).write_bytes(data)
        (directory/'static_report.json').write_text(json.dumps(result.report,indent=2)+'\n')
        print('CATLOG_GENERIC_RESULT '+json.dumps({'schema':1,'payload_executed':False,
              'complete_devirtualization':False,'artifacts':len(result.artifacts),
              'normalized_literals':result.report['normalized_literals']},separators=(',',':')))
        return 0
    except (StaticLimit,UnicodeError,MemoryError,RecursionError,ValueError):
        print('CATLOG_GENERIC_INVALID: static syntax or resource limit; no input executed')
        return 3
    except Exception:
        print('CATLOG_GENERIC_ERROR: static analysis failed; no input executed')
        return 4

if __name__=='__main__': raise SystemExit(main())
