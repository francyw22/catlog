"""Static handler evaluator. No payload function is invoked."""
import json,operator,math,sys
from pathlib import Path
HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
from dataclasses import dataclass
from decode_blocks import decode_all,const_key,macros
from handlers import handlers
from extract_vm import lua

@dataclass(frozen=True)
class Expr:
    text:str
    def __str__(self):return self.text

def render(v):
    if isinstance(v,Expr):return v.text
    if v is None:return 'nil'
    if isinstance(v,bool):return 'true' if v else 'false'
    if isinstance(v,bytes):
        return '"'+''.join(chr(b) if 32<=b<127 and b not in (34,92) else '\\%03d'%b for b in v)+'"'
    if isinstance(v,(int,float)):return str(int(v)) if int(v)==v else repr(v)
    raise TypeError(v)
def truth(v):
    if isinstance(v,Expr):raise ValueError('symbolic truth '+str(v))
    return v is not None and v is not False
OPS={'+':operator.add,'-':operator.sub,'*':operator.mul,'/':operator.truediv,'%':operator.mod,'^':operator.pow,'==':operator.eq,'~=':operator.ne,'<':operator.lt,'<=':operator.le,'>':operator.gt,'>=':operator.ge,'..':operator.add}
def binary(op,a,b):
    if op=='and':return b if truth(a) else a
    if op=='or':return a if truth(a) else b
    if isinstance(a,Expr) or isinstance(b,Expr):return Expr('('+render(a)+' '+op+' '+render(b)+')')
    return OPS[op](a,b)
class Map:
    def __init__(self,get,setter=None):self.get=get;self.setter=setter
    def __getitem__(self,k):return self.get(k)
    def __setitem__(self,k,v):self.setter(k,v)

class Lift:
    def __init__(self,d):
        self.d=d;self.lines=[];self.reg={};self.consts={};self.returned=False
        self.e={'pH':d['pc'],'pM':d['pc']+4,'pP':d['words'][0],'pG':d['words'][1],'pd':d['words'][2],'py':d['words'][3],'pI':0,'pJ':0,'pr':0,'pl':0,'pQ':0,'pz':0}
        self.e.update(dict(zip(('pi','pR','pE','pw','xV','xB','xb','xp','xx','xA','xU','xm','xv','xh','xu','xD'),(9,6,14,7,1,13,26,42,34,2,4,25,41,33,3,10))))
        self.e.update({'pj':Map(lambda k:k),'BW':Map(lambda k:0),'pL':Map(self.getreg,self.setreg),'pm':Map(self.constant),'pT':Map(lambda k:Expr('_ENV['+render(k)+']')),'pS':self.macro,'pN':lambda *a:None})
    def getreg(self,k):return self.reg.get(k,Expr('r'+str(k)))
    def setreg(self,k,v):
        self.lines.append('r'+str(k)+' = '+render(v))
        self.reg[k]=Expr('r'+str(k))
    def constant(self,k):
        if k not in self.consts:
            i,key=const_key(self.d,k);v=lua.globals()[b'__volt_constant'](i,key)
            assert isinstance(v,(int,float,bool,bytes)) or v is None,(i,type(v))
            self.consts[k]=(i,v)
        return self.consts[k][1]
    def macro(self,token,slot,data=None):
        schema=macros[str(self.d['words'][0])]['3'][str(slot)]
        if schema.get('1')==-3:
            env={'IY':self.d['words'][0],'Iq':None,'IJ':data.get(1),'Il':data.get(2),'IS':{5:self.d['pc']}}
            self.branch(env)
            data.clear();data[3]=env['Iq'];return 0
        assert schema.get('1')!=-1
        if not schema:return dict(enumerate(self.d['words'][:4],1))
        return {int(k):self.d['words'][int(v)-1] for k,v in schema.items()}
    def branch(self,env):
        ast=json.loads((HERE / 'branch_ast.json').read_text())
        chain=next(n for n in ast['body'] if n['type']=='IfStatement' and any(c.get('condition',{}).get('type')=='BinaryExpression' and c['condition'].get('left',{}).get('name')=='IY' for c in n['clauses']))
        selected=next(c for c in chain['clauses'] if c.get('condition') is not None and truth(self.ev(c['condition'],env)))
        def run(body,e):
            for n in body:
                if n['type']=='AssignmentStatement':
                    assert len(n['variables'])==1 and n['variables'][0]['name']=='Iq'
                    e['Iq']=self.ev(n['init'][0],e)
                elif n['type']=='IfStatement':
                    cs=n['clauses'];cond=self.ev(cs[0]['condition'],e)
                    if isinstance(cond,Expr):
                        yes=e.copy();no=e.copy();run(cs[0]['body'],yes)
                        if len(cs)>1:run(cs[1]['body'],no)
                        e['Iq']=('branch',cond,yes['Iq'],no['Iq'])
                    elif truth(cond):run(cs[0]['body'],e)
                    elif len(cs)>1:run(cs[1]['body'],e)
                else:raise ValueError(n['type'])
        run(selected['body'],env)
    def ev(self,n,e=None):
        e=self.e if e is None else e;t=n['type']
        if t in ('NumericLiteral','BooleanLiteral','StringLiteral'):return n['value']
        if t=='NilLiteral':return None
        if t=='Identifier':return e[n['name']]
        if t=='IndexExpression':
            obj=self.ev(n['base'],e);k=self.ev(n['index'],e)
            if isinstance(obj,Expr):return Expr(render(obj)+'['+render(k)+']')
            return obj.get(k) if isinstance(obj,dict) else obj[k]
        if t=='BinaryExpression':return binary(n['operator'],self.ev(n['left'],e),self.ev(n['right'],e))
        if t=='UnaryExpression':
            a=self.ev(n['argument'],e);op=n['operator']
            if isinstance(a,Expr):return Expr('('+op+' '+render(a)+')')
            if op=='not':return not truth(a)
            if op=='-':return -a
            raise ValueError(op)
        if t=='TableConstructorExpression':return {i+1:self.ev(f['value'],e) for i,f in enumerate(n['fields'])}
        if t=='CallExpression':
            f=self.ev(n['base'],e);args=[self.ev(a,e) for a in n['arguments']]
            if isinstance(f,Expr):
                raise ValueError('Payload call result cannot be statically evaluated')
            return f(*args)
        raise ValueError(t)
    def statements(self,body):
        for n in body:
            t=n['type']
            if t in ('LocalStatement','AssignmentStatement'):
                vs=[self.ev(v) for v in n['init']];vs += [None]*max(0,len(n['variables'])-len(vs))
                for dest,val in zip(n['variables'],vs):
                    if dest['type']=='Identifier':self.e[dest['name']]=val
                    elif dest['type']=='IndexExpression':self.ev(dest['base'])[self.ev(dest['index'])]=val
                    else:raise ValueError(dest['type'])
            elif t=='DoStatement':self.statements(n['body'])
            elif t=='IfStatement':
                for c in n['clauses']:
                    if c.get('condition') is None or truth(self.ev(c['condition'])):
                        self.statements(c['body']);break
            elif t=='CallStatement':
                call=n['expression'];f=self.ev(call['base']);args=[self.ev(a) for a in call['arguments']]
                if isinstance(f,Expr):self.lines.append(render(f)+'('+', '.join(map(render,args))+')')
                else:f(*args)
            elif t=='ReturnStatement':self.returned=True
            else:raise ValueError(t)
    def run(self):
        self.statements(handlers[self.d['words'][0]])
        dest=None if self.returned else self.e['pM']
        targets=[] if dest is None else [dest[2],dest[3]] if isinstance(dest,tuple) else [dest]
        assert set(targets)<=set(self.d['targets']),('edge mismatch',self.d['pc'],targets,self.d['targets'])
        return {'pc':self.d['pc'],'op':self.d['words'][0],'lines':self.lines,'exit':([dest[0],render(dest[1]),dest[2],dest[3]] if isinstance(dest,tuple) else dest),'constants':{str(k):{'index':i,'literal':render(v)} for k,(i,v) in self.consts.items()}}

if __name__=='__main__':
    result={};errors=[]
    for pc,d in decode_all().items():
        try:result[pc]=Lift(d).run()
        except Exception as ex:errors.append((pc,d['words'][0],repr(ex)))
    (HERE / 'lifted_blocks.json').write_text(json.dumps(result,indent=2))
    print('lifted',len(result),'errors',errors)
    if errors:
        raise SystemExit(1)
