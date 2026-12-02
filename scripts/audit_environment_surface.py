"""Inventory API method names against literal method-table assignments.

This does not execute Luau, infer class-specific dispatch correctness, or certify
Roblox compatibility. Missing-name candidates and duplicate assignments are
explicitly reported instead of being counted as working APIs.
"""
from pathlib import Path
import collections
import hashlib
import json
import sys

ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT))
from catlog.generic.lexer import tokenize


def audit(engine: str, dump: dict) -> dict:
    tokens=tokenize(engine)
    assignments=collections.defaultdict(list)
    for i in range(len(tokens)-4):
        a,b,c,d=tokens[i:i+4]
        if (a.text=='methods' and b.text=='.' and c.kind=='name' and d.text=='='):
            assignments[c.text].append(a.start)
    classes=[];declared=matched=0
    for cls in dump['Classes']:
        functions=[]
        for member in cls.get('Members',[]):
            if member.get('MemberType')!='Function': continue
            name=member['Name'];found=name in assignments
            functions.append({'name':name,'handler_name_present':found,
                              'status':'name-match-only-not-conformance' if found else 'no-explicit-named-handler',
                              'security':member.get('Security'),'tags':member.get('Tags',[])})
            declared+=1;matched+=found
        if functions: classes.append({'class':cls['Name'],'superclass':cls.get('Superclass'),'declared_methods':functions})
    return {'schema':1,'kind':'static-name-surface-inventory',
            'engine_sha256':hashlib.sha256(engine.encode()).hexdigest(),
            'runtime_conformance_verified':False,
            'warning':'Name matches do not prove implementation, receiver coverage, correct return values, privileges, or live behavior. Missing names may use aliases or other dispatch paths.',
            'summary':{'api_classes_with_declared_methods':len(classes),
                       'declared_method_entries':declared,'method_entries_with_name_match':matched,
                       'method_entries_without_name_match':declared-matched,
                       'distinct_method_table_names':len(assignments)},
            'duplicate_method_assignments':{k:v for k,v in sorted(assignments.items()) if len(v)>1},
            'explicit_method_names':sorted(assignments),'classes':classes}


def main():
    if len(sys.argv)!=2:
        print('usage: python scripts/audit_environment_surface.py output.json')
        return 2
    report=audit((ROOT/'main.luau').read_text(),json.loads((ROOT/'core/io/apidump.json').read_text()))
    Path(sys.argv[1]).write_text(json.dumps(report,indent=2)+'\n')
    print(json.dumps(report['summary'],sort_keys=True))
    return 0

if __name__=='__main__': raise SystemExit(main())
