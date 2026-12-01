import json,operator
from pathlib import Path
HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
ast=json.loads((HERE / 'bq_ast.json').read_text());source=(HERE / 'trusted_decoder.lua').read_text()
loop=next(n for n in ast['body'] if n['type']=='WhileStatement')
OPS={'<':operator.lt,'>':operator.gt,'==':operator.eq,'~=':operator.ne,'<=':operator.le,'>=':operator.ge,'+':operator.add,'-':operator.sub,'*':operator.mul,'/':operator.truediv,'%':operator.mod,'^':operator.pow}
def expr(n,op):
 t=n['type']
 if t=='Identifier' and n['name']=='pP':return op
 if t=='NumericLiteral':return n['value']
 if t=='BinaryExpression':return OPS[n['operator']](expr(n['left'],op),expr(n['right'],op))
 if t=='UnaryExpression' and n['operator']=='-':return -expr(n['argument'],op)
 raise ValueError(t)
def select(op):
 body=loop['body'][:1]
 while len(body)==1 and body[0]['type']=='IfStatement':
  found=False
  for clause in body[0]['clauses']:
   try: condition = clause.get('condition') is None or expr(clause['condition'],op)
   except ValueError: return body
   if condition:body=clause['body'];found=True;break
  if not found:return []
 return body
handlers={op:select(op) for op in range(256)}
def code(op):return '\n'.join(source[n['range'][0]:n['range'][1]] for n in handlers[op])
if __name__=='__main__':
 for op in (76,1,2,253,90):print('HANDLER',op,code(op)[:3000])
