"""Original, limited Luau program VM. No loadstring/source-loader fallback.

This is inspectable client-side bytecode, not unbreakable encryption. The
compiler fails closed on unsupported syntax; native calls retain host powers.
"""
from __future__ import annotations

import base64
import json
import math
import re
import secrets
import struct
import zlib
from dataclasses import dataclass, field

from catlog.generic.lexer import tokenize, Token, ProfileMismatch
from catlog.obfuscator import validate_source, MAX_OUTPUT
from catlog.output import BANNER

MAX_VM_INPUT = 512 * 1024
MAX_TOKENS = 100000
MAX_INSTRUCTIONS = 50000
MAX_REGISTERS = 8192
MAX_CONSTANTS = 8192
STEP_LIMIT = 1000000
MAX_PROTOTYPES = 512
MAX_CALL_DEPTH = 64
MAX_VM_BLOB = 2 * 1024 * 1024
ENGINE_REVISION = "7.15"
# User-approved minimum-size presentation profile, not a security parameter.
MIN_REFERENCE_OUTPUT = 278043
MIN_REFERENCE_BASE85 = 176570
MIN_REFERENCE_BLOB = (MIN_REFERENCE_BASE85 * 4 + 4) // 5
_SIZE_JUNK_MARKER = '[11111111]=nil'


class VMCompileError(ValueError):
    pass


RESERVED=set('and break continue do else elseif end false for function if in local nil not or repeat return then true until while'.split())
PRECEDENCE={'or':10,'and':20,'==':30,'~=':30,'<':30,'<=':30,'>':30,'>=':30,'..':40,'+':50,'-':50,'*':60,'/':60,'//':60,'%':60,'^':80}
BINOPS={'+':'ADD','-':'SUB','*':'MUL','/':'DIV','//':'IDIV','%':'MOD','^':'POW','..':'CONCAT','==':'EQ','~=':'NE','<':'LT','<=':'LE','>':'GT','>=':'GE'}


_VM_NUMBER=re.compile(
    r"(?:0[xX][0-9a-fA-F_]+|0[bB][01_]+|(?:[0-9][0-9_]*(?:\.[0-9_]*)?|\.[0-9][0-9_]*)(?:[eE][+-]?[0-9_]+)?)"
)


def tokenize_vm(source: str) -> list[Token]:
    # Merge only adjacent numeric fragments at original lexer token boundaries.
    # Strings/comments/template tokens remain opaque; original source offsets stay intact.
    tokens=tokenize(source);result=[];i=0
    while i<len(tokens):
        token=tokens[i]
        match=_VM_NUMBER.match(source,token.start) if token.kind=='number' else None
        if match and match.end()>=token.end:
            j=i
            while j<len(tokens) and tokens[j].end<match.end():j+=1
            if j<len(tokens) and tokens[j].end==match.end():
                result.append(Token('number',match[0],token.start,match.end()));i=j+1;continue
        result.append(token);i+=1
    return result


def number_value(raw: str) -> float:
    value=raw.replace('_','')
    if value.lower().startswith(('0x','0b')):
        base=16 if value[1].lower()=='x' else 2
        digits=value[2:].lstrip('0')
        if not value[2:]:raise ValueError('missing numeric digits')
        # Luau parses these literals as saturating uint64, then converts to double.
        limit=16 if base==16 else 64
        integer=(2**64-1) if len(digits)>limit else min(int(digits or '0',base),2**64-1)
        return float(integer)
    return float(value)


def used_opcodes(program: Program) -> set[str]:
    used={instruction[0] for instruction in program.instructions}
    for child in program.children:used.update(used_opcodes(child))
    return used


class Parser:
    def __init__(self,source: str):
        self.source=source
        self.tokens=tokenize_vm(source)
        if len(self.tokens)>MAX_TOKENS: raise VMCompileError('VM compiler limit reached')
        self.tokens.append(Token('eof','<eof>',len(source),len(source)))
        self.i=0; self.depth=0; self.varargs=[True]

    def error(self):
        line=1+self.source.count('\n',0,self.tokens[self.i].start)
        raise VMCompileError(f'VM subset unsupported at line {line}')

    def peek(self,offset=0): return self.tokens[min(self.i+offset,len(self.tokens)-1)].text
    def take(self,text=None):
        if text is not None and self.peek()!=text: self.error()
        t=self.tokens[self.i];self.i+=1;return t
    def accept(self,text):
        if self.peek()==text:self.i+=1;return True
        return False
    def name(self):
        t=self.tokens[self.i]
        if t.kind!='name' or t.text in RESERVED:self.error()
        return self.take().text

    def block(self,stops):
        self.depth+=1
        if self.depth>80:raise VMCompileError('VM compiler limit reached')
        body=[]
        while self.peek() not in stops:
            if self.peek()=='<eof>':self.error()
            if self.accept(';'):continue
            body.append(self.statement())
            self.accept(';')
            if body[-1][0] in ('return','break','continue') and self.peek() not in stops:
                # Luau's compiler also validates control-flow placement.
                self.error()
        self.depth-=1
        return body

    def exprs(self):
        values=[self.expr()]
        while self.accept(','):values.append(self.expr())
        return values

    def statement(self):
        if self.accept('local'):
            if self.accept('function'):
                name=self.name();return ('localfunc',name,self.function_body())
            names=[self.name()]
            while self.accept(','):names.append(self.name())
            values=self.exprs() if self.accept('=') else []
            return ('local',names,values)
        if self.accept('function'):
            target=('var',self.name());method=False
            while self.accept('.'):
                target=('idx',target,('str',self.name().encode()))
            if self.accept(':'):
                target=('idx',target,('str',self.name().encode()));method=True
            return ('assign',[target],[self.function_body(method)])
        if self.accept('if'):
            arms=[]
            condition=self.expr();self.take('then')
            arms.append((condition,self.block({'elseif','else','end'})))
            while self.accept('elseif'):
                condition=self.expr();self.take('then')
                arms.append((condition,self.block({'elseif','else','end'})))
            other=self.block({'end'}) if self.accept('else') else []
            self.take('end');return ('if',arms,other)
        if self.accept('while'):
            condition=self.expr();self.take('do');body=self.block({'end'});self.take('end')
            return ('while',condition,body)
        if self.accept('repeat'):
            body=self.block({'until'});self.take('until')
            return ('repeat',body,self.expr())
        if self.accept('for'):
            name=self.name()
            if self.peek() in (',','in'):
                names=[name]
                while self.accept(','):names.append(self.name())
                self.take('in');values=self.exprs();self.take('do')
                body=self.block({'end'});self.take('end')
                return ('genericfor',names,values,body)
            self.take('=')
            start=self.expr();self.take(',');limit=self.expr()
            step=self.expr() if self.accept(',') else ('num',1.0)
            self.take('do');body=self.block({'end'});self.take('end')
            return ('for',name,start,limit,step,body)
        if self.accept('do'):
            body=self.block({'end'});self.take('end');return ('do',body)
        for kind in ('return','break','continue'):
            if self.accept(kind):
                if kind=='return':
                    values=[] if self.peek() in ('<eof>','end','else','elseif','until',';') else self.exprs()
                    return ('return',values)
                return (kind,)
        value=self.expr()
        if self.peek() in ('=',',','+=','-=','*=','/=','//=','%=','^=','..='):
            left=[value]
            while self.accept(','):left.append(self.expr())
            operator=self.take().text
            if operator not in ('=','+=','-=','*=','/=','//=','%=','^=','..='):self.error()
            if any(v[0] not in ('var','idx') for v in left):self.error()
            if operator!='=':
                if len(left)!=1:self.error()
                return ('compound',left[0],operator[:-1],self.expr())
            return ('assign',left,self.exprs())
        if value[0] not in ('call','method'):self.error()
        return ('callstmt',value)

    def expr(self,minimum=0,allow_suffix=True):
        self.depth+=1
        if self.depth>80:raise VMCompileError('VM compiler limit reached')
        t=self.tokens[self.i]
        if self.peek() in ('-','not','#'):
            op=self.take().text;left=('unary',op,self.expr(70))
        elif t.kind=='number':
            raw=self.take().text
            try:
                value=number_value(raw)
            except ValueError:self.error()
            left=('num',value)
        elif t.kind=='string':left=('str',self.take().value)
        elif self.accept('nil'):left=('nil',)
        elif self.accept('true'):left=('bool',True)
        elif self.accept('false'):left=('bool',False)
        elif self.peek()=='...':
            if not self.varargs[-1]:self.error()
            self.take();left=('vararg',)
        elif self.accept('function'):left=self.function_body()
        elif self.accept('if'):
            arms=[];condition=self.expr();self.take('then');arms.append((condition,self.expr()))
            while self.accept('elseif'):
                condition=self.expr();self.take('then');arms.append((condition,self.expr()))
            self.take('else');left=('conditional',arms,self.expr())
        elif self.accept('('):
            left=('paren',self.expr());self.take(')')
        elif self.accept('{'):
            fields=[]
            while self.peek()!='}':
                if self.accept('['):
                    key=self.expr();self.take(']');self.take('=');field=('key',key,self.expr());kind='key'
                elif self.tokens[self.i].kind=='name' and self.peek(1)=='=':
                    key=self.name();self.take('=');field=('key',('str',key.encode()),self.expr());kind='key'
                else:field=('list',self.expr());kind='list'
                fields.append(field)
                if not (self.accept(',') or self.accept(';')):break
            self.take('}');left=('table',fields)
        elif t.kind=='name' and t.text not in RESERVED:left=('var',self.take().text)
        else:self.error()
        while allow_suffix and left[0] in ('var','paren','idx','call','method'):
            if self.accept('.'):
                left=('idx',left,('str',self.name().encode()))
            elif self.accept('['):
                key=self.expr();self.take(']');left=('idx',left,key)
            elif self.accept(':'):
                name=self.name();left=('method',left,name,self.arguments())
            elif self.peek() in ('(','{') or self.tokens[self.i].kind=='string':
                left=('call',left,self.arguments())
            else:break
        while self.peek() in PRECEDENCE and PRECEDENCE[self.peek()]>=minimum:
            op=self.take().text;power=PRECEDENCE[op]
            right=self.expr(power if op in ('^','..') else power+1)
            left=('binary',op,left,right)
        self.depth-=1
        return left

    def function_body(self,method=False):
        self.take('(');params=['self'] if method else [];vararg=False
        if self.peek()!=')':
            while True:
                if self.accept('...'):
                    vararg=True;break
                params.append(self.name())
                if not self.accept(','):break
        self.take(')');self.varargs.append(vararg)
        body=self.block({'end'});self.take('end');self.varargs.pop()
        return ('function',params,vararg,body)

    def arguments(self):
        if self.accept('('):
            values=[] if self.peek()==')' else self.exprs();self.take(')');return values
        if self.peek()=='{' or self.tokens[self.i].kind=='string':return [self.expr(90,allow_suffix=False)]
        self.error()


# Operand roles: register, constant, jump target, or immediate. Randomizing
# slots/constants must never rewrite an immediate count or program counter.
ROLES={
 'CONST':'rk-','MOVE':'rr-','GGET':'rk-','GSET':'kr-',
 'GET':'rrr','SET':'rrr','NEW':'r--',
 'CELL':'rr-','CGET':'rr-','CSET':'rr-',
 'UCELL':'rx-','UGET':'rx-','USET':'xr-',
 'ARG':'rx-','CLOSURE':'rxk',
 'ITERPREP':'rr-','ITERNEXT':'rr-','ISNIL':'rr-',
 'NEG':'rr-','NOT':'rr-','LEN':'rr-',
 **{v:'rrr' for v in BINOPS.values()},
 **{v+'RK':'rrk' for v in BINOPS.values()},
 **{v+'KR':'rkr' for v in BINOPS.values()},
 'JMP':'j--','JF':'rj-','JT':'rj-',
 'CALL':'rrr','FIRST':'rr-','PACK':'rkx','PGET':'rrx','VARARG':'r--',
 'APPEND':'rrx','RETURN':'r--','FORTEST':'rrk','KPACK':'rkr',
}


@dataclass
class Program:
    instructions: list
    constants: list
    registers: int
    children: list = field(default_factory=list)
    parameters: int = 0
    vararg: bool = True


class Compiler:
    def __init__(self,parent=None,params=(),vararg=True):
        self.code=[];self.pool=[];self.pool_index={};self.regs=0
        self.scopes=[{}];self.loops=[];self.parent=parent
        self.children=[];self.captures=[];self.upvalues={}
        self.parameters=len(params);self.vararg=vararg
        self.budget=parent.budget if parent else {'instructions':0,'registers':0,'constants':0,'prototypes':1}
        for i,name in enumerate(params,1):
            value=self.register();self.emit('ARG',value,i)
            cell=self.register();self.emit('CELL',cell,value);self.scopes[0][name]=cell
    def consume(self,kind,limit):
        self.budget[kind]+=1
        if self.budget[kind]>limit:raise VMCompileError('VM compiler limit reached')
    def finish(self):
        self.emit('RETURN',self.values([]))
        return Program(self.code,self.pool,self.regs,self.children,self.parameters,self.vararg)
    def register(self):
        self.consume('registers',MAX_REGISTERS)
        self.regs+=1
        if self.regs>MAX_REGISTERS:raise VMCompileError('VM compiler limit reached')
        return self.regs
    def constant(self,kind,value=None):
        if kind=='refs':key=(kind,tuple(value))
        else:key=(kind,value)
        if key not in self.pool_index:
            self.consume('constants',MAX_CONSTANTS)
            if len(self.pool)>=MAX_CONSTANTS:raise VMCompileError('VM compiler limit reached')
            self.pool.append([kind,value]);self.pool_index[key]=len(self.pool)
        return self.pool_index[key]
    def emit(self,op,a=0,b=0,c=0):
        self.consume('instructions',MAX_INSTRUCTIONS)
        if len(self.code)>=MAX_INSTRUCTIONS:raise VMCompileError('VM compiler limit reached')
        self.code.append([op,a,b,c]);return len(self.code)-1
    def patch(self,at,field,target):self.code[at][field]=target
    def pc(self):return len(self.code)+1
    def lookup(self,name):
        for scope in reversed(self.scopes):
            if name in scope:return ('local',scope[name])
        if name in self.upvalues:return ('up',self.upvalues[name])
        inherited=self.parent.lookup(name) if self.parent else None
        if inherited is None:return None
        self.captures.append(inherited);index=len(self.captures);self.upvalues[name]=index
        return ('up',index)
    def read(self,address,dest):
        if address[0]=='local':self.emit('CGET',dest,address[1])
        elif address[0]=='up':self.emit('UGET',dest,address[1])
        elif address[0]=='global':self.emit('GGET',dest,address[1])
        else:self.emit('GET',dest,address[1],address[2])
    def block(self,body,scoped=True):
        if scoped:self.scopes.append({})
        for node in body:self.statement(node)
        if scoped:self.scopes.pop()
    def values(self,nodes):
        regs=[];expand=bool(nodes and nodes[-1][0] in ('call','method','vararg'))
        for i,node in enumerate(nodes):regs.append(self.expression(node,multi=expand and i==len(nodes)-1))
        dest=self.register();self.emit('PACK',dest,self.constant('refs',regs),int(expand));return dest
    def address(self,node):
        if node[0]=='var':
            local=self.lookup(node[1])
            return local if local is not None else ('global',self.constant('str',node[1].encode()))
        return ('index',self.expression(node[1]),self.expression(node[2]))
    def store(self,address,value):
        if address[0]=='local':self.emit('CSET',address[1],value)
        elif address[0]=='up':self.emit('USET',address[1],value)
        elif address[0]=='global':self.emit('GSET',address[1],value)
        else:self.emit('SET',address[1],address[2],value)
    def statement(self,node):
        kind=node[0]
        if kind=='local':
            values=self.values(node[2]);new=[]
            for name in node[1]:
                r=self.register();new.append(r);self.scopes[-1][name]=r
            for i,r in enumerate(new):
                value=self.register();self.emit('PGET',value,values,i+1);self.emit('CELL',r,value)
        elif kind=='localfunc':
            cell=self.register();self.scopes[-1][node[1]]=cell;self.emit('CELL',cell)
            self.emit('CSET',cell,self.expression(node[2]))
        elif kind=='assign':
            addresses=[self.address(v) for v in node[1]];values=self.values(node[2])
            for i,address in enumerate(addresses):
                r=self.register();self.emit('PGET',r,values,i+1);self.store(address,r)
        elif kind=='compound':
            address=self.address(node[1]);old=self.register()
            self.read(address,old)
            right=self.expression(node[3]);dest=self.register();self.emit(BINOPS[node[2]],dest,old,right);self.store(address,dest)
        elif kind=='callstmt':self.expression(node[1],multi=True)
        elif kind=='return':self.emit('RETURN',self.values(node[1]))
        elif kind=='do':self.block(node[1])
        elif kind=='if':
            ends=[]
            for condition,body in node[1]:
                test=self.expression(condition);skip=self.emit('JF',test)
                self.block(body);ends.append(self.emit('JMP'));self.patch(skip,2,self.pc())
            self.block(node[2])
            for at in ends:self.patch(at,1,self.pc())
        elif kind=='while':
            start=self.pc();test=self.expression(node[1]);exit_=self.emit('JF',test)
            loop={'break':[],'continue':[]};self.loops.append(loop);self.block(node[2]);self.loops.pop()
            self.emit('JMP',start);end=self.pc();self.patch(exit_,2,end)
            for at in loop['break']:self.patch(at,1,end)
            for at in loop['continue']:self.patch(at,1,start)
        elif kind=='repeat':
            self.scopes.append({});start=self.pc()
            loop={'break':[],'continue':[]};self.loops.append(loop)
            self.block(node[1],scoped=False);self.loops.pop()
            condition=self.pc();test=self.expression(node[2]);self.emit('JF',test,start)
            end=self.pc()
            for at in loop['break']:self.patch(at,1,end)
            for at in loop['continue']:self.patch(at,1,condition)
            self.scopes.pop()
        elif kind=='genericfor':
            values=self.values(node[2]);iterator=self.register();self.emit('ITERPREP',iterator,values)
            self.scopes.append({});cells=[]
            for name in node[1]:
                cell=self.register();cells.append(cell);self.scopes[-1][name]=cell
            top=self.pc();results=self.register();self.emit('ITERNEXT',results,iterator)
            first=self.register();self.emit('PGET',first,results,1)
            finished=self.register();self.emit('ISNIL',finished,first);exit_=self.emit('JT',finished)
            for i,cell in enumerate(cells,1):
                value=self.register();self.emit('PGET',value,results,i);self.emit('CELL',cell,value)
            loop={'break':[],'continue':[]};self.loops.append(loop);self.block(node[3]);self.loops.pop()
            self.emit('JMP',top);end=self.pc();self.patch(exit_,2,end)
            for at in loop['break']:self.patch(at,1,end)
            for at in loop['continue']:self.patch(at,1,top)
            self.scopes.pop()
        elif kind=='for':
            start,limit,step=[self.expression(v) for v in node[2:5]]
            control=self.register();self.emit('MOVE',control,start)
            self.scopes.append({});index=self.register();self.scopes[-1][node[1]]=index
            top=self.pc();test=self.register();self.emit('FORTEST',test,control,self.constant('refs',[limit,step]))
            exit_=self.emit('JF',test);self.emit('CELL',index,control)
            loop={'break':[],'continue':[]};self.loops.append(loop);self.block(node[5]);self.loops.pop()
            advance=self.pc();self.emit('ADD',control,control,step);self.emit('JMP',top)
            end=self.pc();self.patch(exit_,2,end)
            for at in loop['break']:self.patch(at,1,end)
            for at in loop['continue']:self.patch(at,1,advance)
            self.scopes.pop()
        elif kind in ('break','continue'):
            if not self.loops:raise VMCompileError('VM subset unsupported at line 1')
            self.loops[-1][kind].append(self.emit('JMP'))
        else:raise VMCompileError('VM subset unsupported at line 1')
    def expression(self,node,multi=False):
        kind=node[0];dest=self.register()
        if kind in ('num','str','nil','bool'):
            self.emit('CONST',dest,self.constant(kind,node[1] if len(node)>1 else None))
        elif kind=='var':
            self.read(self.address(node),dest)
        elif kind=='function':
            self.consume('prototypes',MAX_PROTOTYPES)
            child=Compiler(self,node[1],node[2]);child.block(node[3],scoped=False)
            self.children.append(child.finish());captures=[]
            for kind_,index in child.captures:
                if kind_=='local':captures.append(index)
                else:
                    cell=self.register();self.emit('UCELL',cell,index);captures.append(cell)
            self.emit('CLOSURE',dest,len(self.children),self.constant('refs',captures))
        elif kind=='conditional':
            ends=[]
            for condition,value in node[1]:
                test=self.expression(condition);skip=self.emit('JF',test)
                self.emit('MOVE',dest,self.expression(value));ends.append(self.emit('JMP'))
                self.patch(skip,2,self.pc())
            self.emit('MOVE',dest,self.expression(node[2]))
            for at in ends:self.patch(at,1,self.pc())
        elif kind=='paren':self.emit('MOVE',dest,self.expression(node[1]))
        elif kind=='idx':self.emit('GET',dest,self.expression(node[1]),self.expression(node[2]))
        elif kind=='unary':self.emit({'-':'NEG','not':'NOT','#':'LEN'}[node[1]],dest,self.expression(node[2]))
        elif kind=='binary':
            op,left,right=node[1:]
            # Specialize literal operands without creating a dead scalar register.
            # Only source literals qualify: never fold calls, indexing, or arithmetic.
            # Keep the register expression's evaluation and metamethod order intact.
            literal_kinds=('num','str','nil','bool')
            if op in BINOPS and right[0] in literal_kinds:
                a=self.expression(left)
                k=self.constant(right[0],right[1] if len(right)>1 else None)
                self.emit(BINOPS[op]+'RK',dest,a,k)
                return dest
            if op in BINOPS and left[0] in literal_kinds:
                k=self.constant(left[0],left[1] if len(left)>1 else None)
                b=self.expression(right)
                self.emit(BINOPS[op]+'KR',dest,k,b)
                return dest
            a=self.expression(left)
            if op in ('and','or'):
                self.emit('MOVE',dest,a);skip=self.emit('JF' if op=='and' else 'JT',a)
                self.emit('MOVE',dest,self.expression(right));self.patch(skip,2,self.pc())
            else:self.emit(BINOPS[op],dest,a,self.expression(right))
        elif kind in ('call','method'):
            if kind=='call':fn=self.expression(node[1]);args=self.values(node[2])
            else:
                receiver=self.expression(node[1]);fn=self.register();key=self.register()
                self.emit('CONST',key,self.constant('str',node[2].encode()));self.emit('GET',fn,receiver,key)
                rest=node[3];regs=[receiver];expand=bool(rest and rest[-1][0] in ('call','method','vararg'))
                for i,v in enumerate(rest):regs.append(self.expression(v,multi=expand and i==len(rest)-1))
                args=self.register();self.emit('PACK',args,self.constant('refs',regs),int(expand))
            packed=self.register();self.emit('CALL',packed,fn,args)
            self.emit('MOVE',dest,packed) if multi else self.emit('FIRST',dest,packed)
        elif kind=='vararg':
            packed=self.register();self.emit('VARARG',packed)
            self.emit('MOVE',dest,packed) if multi else self.emit('FIRST',dest,packed)
        elif kind=='table':
            self.emit('NEW',dest);position=1
            for i,field in enumerate(node[1]):
                if field[0]=='key':self.emit('SET',dest,self.expression(field[1]),self.expression(field[2]))
                elif i==len(node[1])-1 and field[1][0] in ('call','method','vararg'):
                    self.emit('APPEND',dest,self.expression(field[1],multi=True),position)
                else:
                    key=self.register();self.emit('CONST',key,self.constant('num',float(position)))
                    self.emit('SET',dest,key,self.expression(field[1]));position+=1
        else:raise VMCompileError('VM subset unsupported at line 1')
        return dest


def compile_program(source: bytes) -> Program:
    validate_source(source)
    if len(source)>MAX_VM_INPUT:raise VMCompileError('VM input exceeds 512 KiB')
    try:
        parser=Parser(source.decode('utf-8'));tree=parser.block({'<eof>'})
        compiler=Compiler();compiler.block(tree,scoped=False)
        return compiler.finish()
    except ProfileMismatch:
        raise VMCompileError('VM subset unsupported at line 1') from None
    except RecursionError:
        raise VMCompileError('VM compiler limit reached') from None




def fuse_program(program: Program) -> Program:
    """Fuse CONST + singleton PACK without discarding either register write.

    Never consume a second instruction that is a jump destination. Metadata
    stays in the pool; fusion hides boundaries, not the constant values.
    """
    code=program.instructions;n=len(code);targets=set()
    for op,*args in code:
        for value,role in zip(args,ROLES[op]):
            if role=='j':
                if not 1<=value<=n:raise VMCompileError('VM compiler limit reached')
                targets.add(value)
    result=[];positions={};pc=1
    while pc<=n:
        instruction=code[pc-1];positions[pc]=len(result)+1
        if instruction[0]=='CONST' and pc<n and pc+1 not in targets:
            following=code[pc]
            if following[0]=='PACK' and following[3]==0:
                kind,refs=program.constants[following[2]-1]
                if kind=='refs' and refs==[instruction[1]]:
                    result.append(['KPACK',following[1],instruction[2],instruction[1]])
                    pc+=2;continue
        result.append(list(instruction));pc+=1
    for instruction in result:
        for field,role in enumerate(ROLES[instruction[0]],1):
            if role=='j':instruction[field]=positions[instruction[field]]
    children=[fuse_program(child) for child in program.children]
    return Program(result,program.constants,program.registers,children,program.parameters,program.vararg)


def instruction_cost(op: str) -> int:
    return 2 if op=='KPACK' or op in {v+suffix for v in BINOPS.values() for suffix in ('RK','KR')} else 1


def scatter_program(program: Program, _budget=None) -> Program:
    """Permute short basic blocks, preserving edges via explicit jumps.

    This disrupts physical linear-order recovery, not CFG reconstruction. Input
    IR is unchanged. Synthetic jumps count towards the existing VM step limit.
    """
    budget=_budget if _budget is not None else {'instructions':0}
    code=program.instructions;n=len(code);rng=secrets.SystemRandom()
    if not n:raise VMCompileError('VM compiler limit reached')
    cuts={1};pc=1
    while pc<=n:
        cuts.add(pc);pc+=rng.randrange(2,6)
    for pc,instruction in enumerate(code,1):
        op=instruction[0]
        for value,role in zip(instruction[1:],ROLES[op]):
            if role=='j':
                if not 1<=value<=n:raise VMCompileError('VM compiler limit reached')
                cuts.add(value)
        if op in ('JMP','JF','JT','RETURN') and pc<n:cuts.add(pc+1)
    starts=sorted(cuts);blocks=[]
    for i,start in enumerate(starts):
        stop=starts[i+1] if i+1<len(starts) else n+1
        body=[list(ins) for ins in code[start-1:stop-1]]
        if body[-1][0] not in ('JMP','RETURN'):
            if stop>n:raise VMCompileError('VM compiler limit reached')
            body.append(['JMP',stop,0,0])
        blocks.append((start,stop,body))
    rng.shuffle(blocks)
    if len(blocks)>1 and [b[0] for b in blocks]==starts:blocks.reverse()
    result=[['JMP',1,0,0]];positions={}
    for start,stop,body in blocks:
        for pc in range(start,stop):positions[pc]=len(result)+(pc-start)+1
        result.extend(body)
    for instruction in result:
        for field,role in enumerate(ROLES[instruction[0]],1):
            if role=='j':instruction[field]=positions[instruction[field]]
    budget['instructions']+=len(result)
    if budget['instructions']>MAX_INSTRUCTIONS:raise VMCompileError('VM compiler limit reached')
    children=[scatter_program(child,budget) for child in program.children]
    return Program(result,program.constants,program.registers,children,program.parameters,program.vararg)


def xtea_block(v0: int, v1: int, key) -> tuple[int, int]:
    """32-round XTEA block, words modulo 2**32; embedded keys are recoverable."""
    mask=0xffffffff;total=0
    for _ in range(32):
        v0=(v0+((((v1<<4)^(v1>>5))+v1)^(total+key[total&3])))&mask
        total=(total+0x9e3779b9)&mask
        v1=(v1+((((v0<<4)^(v0>>5))+v0)^(total+key[(total>>11)&3])))&mask
    return v0,v1


def mask_string(raw: bytes, index: int, keys, mixing_key: int, salt: int) -> bytes:
    """CTR-style per-slot representation, not confidentiality from the client."""
    key=(*keys,mixing_key);out=bytearray()
    for offset in range(0,len(raw),8):
        stream=struct.pack('<II',*xtea_block(index^salt,offset//8,key))
        out.extend(a^b for a,b in zip(raw[offset:offset+8],stream))
    return bytes(out)


def make_vm_manifest(program: Program, _opcodes=None) -> dict:
    rng=secrets.SystemRandom()
    opcodes=_opcodes if _opcodes is not None else dict(zip(ROLES,rng.sample(range(1,256),len(ROLES))))
    registers=list(range(1,program.registers+1));rng.shuffle(registers);registers=[0]+registers
    indices=list(range(len(program.constants)));rng.shuffle(indices)
    pool_map={old+1:new+1 for new,old in enumerate(indices)}
    keys=[secrets.randbits(32) for _ in range(3)];string_key=secrets.randbelow(255)+1
    mixing=[secrets.randbelow(65535)+1,secrets.randbits(32),secrets.randbelow(256)]
    constants=[]
    for index in indices:
        kind,value=program.constants[index]
        if kind=='str':value=base64.b64encode(mask_string(value,len(constants)+1,keys,mixing[1],string_key)).decode();kind='s'
        elif kind=='refs':value=[registers[r] for r in value];kind='r'
        elif kind=='num':
            if math.isfinite(value):value=base64.b64encode(struct.pack('<d',value)).decode();kind='d'
            else:value='inf' if value>0 else '-inf';kind='f'
        constants.append([kind,value])
    layout_order=list(range(4));rng.shuffle(layout_order);layout=[0]*4;offset=0
    for index in layout_order:
        layout[index]=offset;offset+=1 if index==0 else 4
    data=bytearray()
    for position,(op,*args) in enumerate(program.instructions,1):
        mask=(position*mixing[0]+mixing[1])&0xffffffff
        values=[]
        for value,role,key in zip(args,ROLES[op],keys):
            if role=='r':value=registers[value]
            elif role=='k':value=pool_map[value]
            values.append(value^key^mask)
        chunks=[bytes([opcodes[op]^((position+mixing[2])%256)])]+[struct.pack('<I',v) for v in values]
        for index in layout_order:data.extend(chunks[index])
    result=dict(v=7,p=base64.b64encode(data).decode(),k=constants,x=keys,s=string_key,
                n=program.registers,h=zlib.adler32(data)&0xffffffff,l=STEP_LIMIT,y=layout,q=mixing,
                d=program.parameters,w=program.vararg,f=[make_vm_manifest(child,opcodes) for child in program.children])
    if _opcodes is None:result['o']=opcodes
    return result


_HANDLERS={
 'CONST':'__cm_r[__cm_a]=__cm_constant(__cm_b)',
 'KPACK':'local __cm_value=__cm_constant(__cm_b);__cm_r[__cm_c]=__cm_value;__cm_r[__cm_a]={n=1,[1]=__cm_value}',
 'MOVE':'__cm_r[__cm_a]=__cm_r[__cm_b]',
 'GGET':'__cm_r[__cm_a]=__cm_env[__cm_constant(__cm_b)]',
 'GSET':'__cm_env[__cm_constant(__cm_a)]=__cm_r[__cm_b]',
 'GET':'__cm_r[__cm_a]=__cm_r[__cm_b][__cm_r[__cm_c]]',
 'SET':'__cm_r[__cm_a][__cm_r[__cm_b]]=__cm_r[__cm_c]',
 'NEW':'__cm_r[__cm_a]={}',
 'CELL':'__cm_r[__cm_a]={__cm_r[__cm_b]}',
 'CGET':'__cm_r[__cm_a]=__cm_r[__cm_b][1]',
 'CSET':'__cm_r[__cm_a][1]=__cm_r[__cm_b]',
 'UCELL':'__cm_r[__cm_a]=__cm_up[__cm_b]',
 'UGET':'__cm_r[__cm_a]=__cm_up[__cm_b][1]',
 'USET':'__cm_up[__cm_a][1]=__cm_r[__cm_b]',
 'ARG':'__cm_r[__cm_a]=__cm_args[__cm_b]',
 'ITERPREP':'''local __cm_q=__cm_r[__cm_b];
 if __cm_type(__cm_q[1])~="function" then
  __cm_error("Catmio VM: generalized or non-function iteration unsupported",0)
 end;
 __cm_r[__cm_a]={__cm_q[1],__cm_q[2],__cm_q[3]}''',
 'ITERNEXT':'''local __cm_q=__cm_r[__cm_b];
 local __cm_values=__cm_pack(__cm_q[1](__cm_q[2],__cm_q[3]));
 __cm_q[3]=__cm_values[1];__cm_r[__cm_a]=__cm_values''',
 'ISNIL':'__cm_r[__cm_a]=__cm_r[__cm_b]==nil',
 'CLOSURE':'''local __cm_ids=__cm_k[__cm_c];local __cm_cells={};
 for __cm_i=1,#__cm_ids do __cm_cells[__cm_i]=__cm_r[__cm_ids[__cm_i]] end;
 __cm_freeze(__cm_cells);
 local __cm_child=__cm_m.f[__cm_b];if __cm_child==nil then __cm_bad() end;
 __cm_r[__cm_a]=function(...) return __cm_invoke(__cm_child,__cm_cells,...) end''',
 'NEG':'__cm_r[__cm_a]=-__cm_r[__cm_b]',
 'NOT':'__cm_r[__cm_a]=not __cm_r[__cm_b]',
 'LEN':'__cm_r[__cm_a]=#__cm_r[__cm_b]',
 'JMP':'__cm_pc=(__cm_a-1)*13',
 'JF':'if not __cm_r[__cm_a] then __cm_pc=(__cm_b-1)*13 end',
 'JT':'if __cm_r[__cm_a] then __cm_pc=(__cm_b-1)*13 end',
 'CALL':'local __cm_q=__cm_r[__cm_c];__cm_r[__cm_a]=__cm_pack(__cm_r[__cm_b](__cm_unpack(__cm_q,1,__cm_q.n)))',
 'FIRST':'__cm_r[__cm_a]=__cm_r[__cm_b][1]',
 'PGET':'__cm_r[__cm_a]=__cm_r[__cm_b][__cm_c]',
 'VARARG':'__cm_r[__cm_a]=__cm_incoming',
 'PACK':'''local __cm_ids=__cm_k[__cm_b];local __cm_q={n=0};
 for __cm_i=1,#__cm_ids do
  if __cm_c==1 and __cm_i==#__cm_ids then
   local __cm_tail=__cm_r[__cm_ids[__cm_i]];
   for __cm_j=1,__cm_tail.n do __cm_q.n+=1;__cm_q[__cm_q.n]=__cm_tail[__cm_j] end
  else __cm_q.n+=1;__cm_q[__cm_q.n]=__cm_r[__cm_ids[__cm_i]] end
 end;__cm_r[__cm_a]=__cm_q''',
 'APPEND':'local __cm_q=__cm_r[__cm_b];for __cm_i=1,__cm_q.n do __cm_r[__cm_a][__cm_c+__cm_i-1]=__cm_q[__cm_i] end',
 'RETURN':'__cm_result=__cm_r[__cm_a];__cm_done=true',
 'FORTEST':'''local __cm_q=__cm_k[__cm_c];local __cm_index=__cm_r[__cm_b];
 local __cm_limit=__cm_r[__cm_q[1]];local __cm_step=__cm_r[__cm_q[2]];
 if __cm_type(__cm_index)~="number" or __cm_type(__cm_limit)~="number" or __cm_type(__cm_step)~="number" then
  __cm_error("Catmio VM: numeric for requires numbers",0)
 end;
 if __cm_step==0 then __cm_error("Catmio VM: zero for-step is unsupported",0) end;
 __cm_r[__cm_a]=if __cm_step>0 then __cm_index<=__cm_limit else __cm_index>=__cm_limit''',
}
for _operator,_opcode in BINOPS.items():
    _HANDLERS[_opcode]=f'__cm_r[__cm_a]=__cm_r[__cm_b] {_operator} __cm_r[__cm_c]'
    _HANDLERS[_opcode+'RK']=f'local __cm_value=__cm_constant(__cm_c);__cm_r[__cm_a]=__cm_r[__cm_b] {_operator} __cm_value'
    _HANDLERS[_opcode+'KR']=f'local __cm_value=__cm_constant(__cm_b);__cm_r[__cm_a]=__cm_value {_operator} __cm_r[__cm_c]'

_RUNTIME='''return getfenv(1)["setmetatable"]({@METHODS@,@ENTRY@=function(__cm_host)
 local __cm_env=getfenv(1);
 local __cm_freeze=table.freeze;
 if type(__cm_freeze)~="function" then error("Catmio VM: table.freeze required",0) end;
 local __cm_native_write=buffer.writeu8;local __cm_memory_xor=bit32.bxor;
 local function __cm_memory_key(__cm_pos) return (__cm_pos*@MEM_MUL@+@MEM_SEED@)%256 end;
 local function __cm_store(__cm_target,__cm_pos,__cm_value)
  __cm_native_write(__cm_target,__cm_pos,__cm_memory_xor(__cm_value,__cm_memory_key(__cm_pos)));
 end;
 local __cm_api=__cm_freeze({read=buffer.readu8,read32=buffer.readu32,write=__cm_store,xor=bit32.bxor,byte=string.byte,create=buffer.create,floor=math.floor,tostring=buffer.tostring,freeze=__cm_freeze,clear=buffer.fill,protected=pcall});
 __cm_freeze(__cm_host);
 local __cm_pack=table.pack;local __cm_unpack=table.unpack or unpack;
 local __cm_type=type;local __cm_error=error;local __cm_pcall=pcall;
 local __cm_running=coroutine.running;local __cm_states=setmetatable({}, {__mode="k"});local __cm_main={};
 local __cm_byte=string.byte;local __cm_char=string.char;local __cm_sub=string.sub;
 local __cm_concat=table.concat;local __cm_floor=math.floor;
 local __cm_lshift=bit32.lshift;local __cm_rshift=bit32.rshift;local __cm_band=bit32.band;
 local __cm_xor=bit32.bxor;local __cm_read8=buffer.readu8;local __cm_read32=buffer.readu32;
 local __cm_from=buffer.fromstring;local __cm_readf64=buffer.readf64;local __cm_fill=buffer.fill;
 if type(__cm_fill)~="function" then error("Catmio VM: buffer.fill required",0) end;
 local function __cm_bad() __cm_error("Catmio VM: invalid bytecode",0) end;
 @JUNK_BRANCHES@
 local __cm_blob,__cm_aa,__cm_zz,__cm_fnv=__cm_host:__cm_transport_boot(__cm_api,"@BLOB@","@PROFILE@",@LENGTH@,@SEED@,@STRIDE@,@HASH@,@FNV@,__cm_bad);
 local __cm_size=buffer.len(__cm_blob);local __cm_content_size=@CONTENT_LENGTH@;
 if __cm_size~=@LENGTH@ or __cm_size>2097152 or __cm_content_size<1 or __cm_content_size>__cm_size then __cm_bad() end;
 if __cm_zz*65536+__cm_aa~=@HASH@ or __cm_fnv~=@FNV@ then __cm_bad() end;
 local __cm_at=0;
 local function __cm_need(__cm_n)
  if __cm_n<0 or __cm_at+__cm_n>__cm_content_size then __cm_bad() end;
  local __cm_start=__cm_at;__cm_at+=__cm_n;return __cm_start;
 end;
 local function __cm_readmasked(__cm_pos)
  return __cm_xor(__cm_read8(__cm_blob,__cm_pos),__cm_memory_key(__cm_pos));
 end;
 local function __cm_u8()
  local __cm_pos=__cm_need(1);local __cm_value=__cm_readmasked(__cm_pos);__cm_fill(__cm_blob,__cm_pos,0,1);return __cm_value;
 end;
 local function __cm_u16()
  local __cm_pos=__cm_need(2);local __cm_value=__cm_readmasked(__cm_pos)+__cm_readmasked(__cm_pos+1)*256;__cm_fill(__cm_blob,__cm_pos,0,2);return __cm_value;
 end;
 local function __cm_u32()
  local __cm_pos=__cm_need(4);local __cm_value=__cm_readmasked(__cm_pos)+__cm_readmasked(__cm_pos+1)*256+__cm_readmasked(__cm_pos+2)*65536+__cm_readmasked(__cm_pos+3)*16777216;__cm_fill(__cm_blob,__cm_pos,0,4);return __cm_value;
 end;
 local function __cm_number()
  local __cm_pos=__cm_need(8);local __cm_temp=buffer.create(8);
  for __cm_i=0,7 do __cm_native_write(__cm_temp,__cm_i,__cm_readmasked(__cm_pos+__cm_i)) end;
  local __cm_value=__cm_readf64(__cm_temp,0);__cm_fill(__cm_temp,0,0,8);__cm_fill(__cm_blob,__cm_pos,0,8);return __cm_value;
 end;
 local function __cm_string(__cm_n)
  local __cm_pos=__cm_need(__cm_n);if __cm_n==0 then return __cm_char() end;local __cm_parts={};
  for __cm_i=0,__cm_n-1 do
   __cm_parts[__cm_i+1]=__cm_char(__cm_readmasked(__cm_pos+__cm_i));
   __cm_fill(__cm_blob,__cm_pos+__cm_i,0,1);
  end;
  local __cm_value=__cm_concat(__cm_parts);return __cm_value;
 end;
 local function __cm_parse()
 if __cm_u8()~=7 then __cm_bad() end;
 local __cm_proto_count=0;local __cm_total_code=0;local __cm_total_regs=0;local __cm_total_constants=0;
 local function __cm_tree(__cm_depth)
  __cm_proto_count+=1;if __cm_proto_count>512 or __cm_depth>80 then __cm_bad() end;
  local __cm_m={n=__cm_u16(),d=__cm_u16()};local __cm_vararg=__cm_u8();
  if __cm_m.n<1 or __cm_m.n>8192 or __cm_m.d>__cm_m.n or __cm_vararg>1 then __cm_bad() end;
  __cm_m.w=__cm_vararg==1;__cm_total_regs+=__cm_m.n;
  if __cm_total_regs>8192 then __cm_bad() end;
  __cm_m.x={__cm_u32(),__cm_u32(),__cm_u32()};local __cm_skey=__cm_u8();
  __cm_m.y={__cm_u8(),__cm_u8(),__cm_u8(),__cm_u8()};local __cm_slots={};
  for __cm_i=1,4 do
   local __cm_off=__cm_m.y[__cm_i];local __cm_width=if __cm_i==1 then 1 else 4;
   if __cm_off+__cm_width>13 then __cm_bad() end;
   for __cm_j=__cm_off,__cm_off+__cm_width-1 do
    if __cm_slots[__cm_j] then __cm_bad() end;__cm_slots[__cm_j]=true;
   end;
  end;
  __cm_m.q={__cm_u32(),__cm_u32(),__cm_u8()};
  local __cm_length=__cm_u32();local __cm_hash=__cm_u32();local __cm_count=__cm_u16();
  __cm_total_code+=__cm_length;__cm_total_constants+=__cm_count;
  if __cm_length<13 or __cm_length%13~=0 or __cm_total_code>650000 or __cm_total_constants>8192 then __cm_bad() end;
  __cm_m.length=__cm_length;__cm_m.program=__cm_from(__cm_string(__cm_length));
  local __cm_aa=1;local __cm_zz=0;
  for __cm_i=0,__cm_length-1 do
   __cm_aa=(__cm_aa+__cm_read8(__cm_m.program,__cm_i))%65521;__cm_zz=(__cm_zz+__cm_aa)%65521;
  end;
  if __cm_zz*65536+__cm_aa~=__cm_hash then __cm_bad() end;
  local __cm_k={};__cm_m.constants=__cm_k;__cm_m.tags={};__cm_m.count=__cm_count;__cm_m.strings={};__cm_m.skey=__cm_skey;
  for __cm_i=1,__cm_count do
   local __cm_tag=__cm_u8();__cm_m.tags[__cm_i]=__cm_tag;
   if __cm_tag==0 then __cm_k[__cm_i]=nil;
   elseif __cm_tag==1 then __cm_k[__cm_i]=false;
   elseif __cm_tag==2 then __cm_k[__cm_i]=true;
   elseif __cm_tag==3 then __cm_k[__cm_i]=__cm_number();
   elseif __cm_tag==4 then
    __cm_m.strings[__cm_i]=__cm_string(__cm_u32());
   elseif __cm_tag==5 then
    local __cm_sign=__cm_u8();if __cm_sign>1 then __cm_bad() end;
    __cm_k[__cm_i]=if __cm_sign==1 then math.huge else -math.huge;
   elseif __cm_tag==6 then
    local __cm_n=__cm_u16();local __cm_refs={};if __cm_n>8192 then __cm_bad() end;
    for __cm_j=1,__cm_n do
     local __cm_reg=__cm_u16();if __cm_reg<1 or __cm_reg>__cm_m.n then __cm_bad() end;
     __cm_refs[__cm_j]=__cm_reg;
    end;__cm_k[__cm_i]=__cm_refs;
   else __cm_bad() end;
  end;
  local __cm_children=__cm_u16();if __cm_children>512 then __cm_bad() end;__cm_m.f={};
  for __cm_i=1,__cm_children do __cm_m.f[__cm_i]=__cm_tree(__cm_depth+1) end;
  return __cm_m;
 end;
 local __cm_m=__cm_tree(1);if __cm_at~=__cm_content_size then __cm_bad() end;
 return __cm_m;
 end;
 local __cm_ok,__cm_m=__cm_pcall(__cm_parse);
 __cm_fill(__cm_blob,0,0,__cm_size);__cm_blob=nil;
 if not __cm_ok then __cm_error(__cm_m,0) end;
 local __cm_checks=__cm_freeze({@CHECKS@});
 local __cm_costs=__cm_freeze({@COSTS@});
 local function __cm_verify(__cm_m)
  __cm_m.upcount=0;
  for __cm_i=1,#__cm_m.f do __cm_verify(__cm_m.f[__cm_i]) end;
  for __cm_pc=0,__cm_m.length-13,13 do
   local __cm_position=__cm_pc/13+1;
   local __cm_mask=(__cm_position*__cm_m.q[1]+__cm_m.q[2])%4294967296;
   local __cm_op=__cm_xor(__cm_read8(__cm_m.program,__cm_pc+__cm_m.y[1]),(__cm_position+__cm_m.q[3])%256);
   local __cm_a=__cm_xor(__cm_read32(__cm_m.program,__cm_pc+__cm_m.y[2]),__cm_m.x[1],__cm_mask);
   local __cm_b=__cm_xor(__cm_read32(__cm_m.program,__cm_pc+__cm_m.y[3]),__cm_m.x[2],__cm_mask);
   local __cm_c=__cm_xor(__cm_read32(__cm_m.program,__cm_pc+__cm_m.y[4]),__cm_m.x[3],__cm_mask);
   local __cm_check=__cm_checks[__cm_op];if __cm_check==nil then __cm_bad() end;
   local __cm_terminal=__cm_check(__cm_m,__cm_a,__cm_b,__cm_c);
   if __cm_pc+13==__cm_m.length and not __cm_terminal then __cm_bad() end;
  end;
  __cm_m.tags=nil;
 end;
 __cm_verify(__cm_m);if __cm_m.upcount~=0 then __cm_bad() end;
 local function __cm_lock(__cm_m)
  for __cm_i=1,#__cm_m.f do __cm_lock(__cm_m.f[__cm_i]) end;
  for __cm_i=1,__cm_m.count do
   if __cm_type(__cm_m.constants[__cm_i])=="table" then __cm_freeze(__cm_m.constants[__cm_i]) end;
  end;
  __cm_m.image=buffer.tostring(__cm_m.program);
  __cm_freeze(__cm_m.x);__cm_freeze(__cm_m.y);__cm_freeze(__cm_m.q);
  __cm_freeze(__cm_m.constants);__cm_freeze(__cm_m.strings);__cm_freeze(__cm_m.f);__cm_freeze(__cm_m);
 end;
 __cm_lock(__cm_m);
 __cm_checks=nil;
 local __cm_invoke;
 local function __cm_execute(__cm_m,__cm_up,__cm_state,...)
 local __cm_k=__cm_m.constants;local __cm_program=__cm_m.program;local __cm_length=__cm_m.length;
 local __cm_cache={};
 local function __cm_constant(__cm_index)
  local __cm_value=__cm_cache[__cm_index];if __cm_value~=nil then return __cm_value end;
  local __cm_cipher=__cm_m.strings[__cm_index];
  if __cm_cipher==nil then return __cm_k[__cm_index] end;
  local __cm_out={};
  local __cm_key={__cm_m.x[1],__cm_m.x[2],__cm_m.x[3],__cm_m.q[2]};
  for __cm_start=1,#__cm_cipher,8 do
   local __cm_v0=__cm_xor(__cm_index,__cm_m.skey);local __cm_v1=(__cm_start-1)/8;local __cm_sum=0;
   for __cm_round=1,32 do
    local __cm_mix=(__cm_xor(__cm_lshift(__cm_v1,4),__cm_rshift(__cm_v1,5))+__cm_v1)%4294967296;
    __cm_v0=(__cm_v0+__cm_xor(__cm_mix,(__cm_sum+__cm_key[__cm_band(__cm_sum,3)+1])%4294967296))%4294967296;
    __cm_sum=(__cm_sum+2654435769)%4294967296;
    __cm_mix=(__cm_xor(__cm_lshift(__cm_v0,4),__cm_rshift(__cm_v0,5))+__cm_v0)%4294967296;
    __cm_v1=(__cm_v1+__cm_xor(__cm_mix,(__cm_sum+__cm_key[__cm_band(__cm_rshift(__cm_sum,11),3)+1])%4294967296))%4294967296;
   end;
   for __cm_j=0,7 do
    local __cm_i=__cm_start+__cm_j;if __cm_i>#__cm_cipher then break end;
    local __cm_word=if __cm_j<4 then __cm_v0 else __cm_v1;
    local __cm_mask=__cm_band(__cm_rshift(__cm_word,(__cm_j%4)*8),255);
    __cm_out[__cm_i]=__cm_char(__cm_xor(__cm_byte(__cm_cipher,__cm_i),__cm_mask));
   end;
  end;
  __cm_value=__cm_concat(__cm_out);__cm_cache[__cm_index]=__cm_value;return __cm_value;
 end;
 local __cm_r={};local __cm_pc=0;local __cm_done=false;local __cm_result=nil;
 local __cm_args=__cm_pack(...);
 local __cm_incoming=if __cm_m.w then __cm_pack(__cm_unpack(__cm_args,__cm_m.d+1,__cm_args.n)) else {n=0};
 @DISPATCH_SETUP@
 local function __cm_dispatch(__cm_op,__cm_a,__cm_b,__cm_c) @DISPATCH@ end;
 while not __cm_done do
  if __cm_state.exhausted or __cm_state.steps>=@STEP_LIMIT@ then
   __cm_state.exhausted=true;__cm_error("Catmio VM: instruction budget exceeded",0)
  end;
  if __cm_pc<0 or __cm_pc%13~=0 or __cm_pc+13>__cm_length then __cm_bad() end;
  if not __cm_host:__cm_same(__cm_api,__cm_program,__cm_m.image,__cm_pc,__cm_pc+13) then __cm_bad() end;
  local __cm_op,__cm_a,__cm_b,__cm_c=__cm_host:__cm_decode(__cm_api,__cm_m,__cm_pc);
  local __cm_cost=__cm_costs[__cm_op];if __cm_cost==nil then __cm_bad() end;
  __cm_state.steps+=__cm_cost;
  if __cm_state.steps>@STEP_LIMIT@ then __cm_state.exhausted=true;__cm_error("Catmio VM: instruction budget exceeded",0) end;
  __cm_pc+=13;__cm_dispatch(__cm_op,__cm_a,__cm_b,__cm_c);
 end;
 return __cm_unpack(__cm_result,1,__cm_result.n);
 end;
 __cm_invoke=function(__cm_m,__cm_up,...)
 if #__cm_up~=__cm_m.upcount then __cm_bad() end;
 if not __cm_host:__cm_same(__cm_api,__cm_m.program,__cm_m.image,0,__cm_m.length) then __cm_bad() end;
 local __cm_thread=__cm_running() or __cm_main;local __cm_state=__cm_states[__cm_thread];
 if __cm_state==nil then __cm_state={depth=0,steps=0};__cm_states[__cm_thread]=__cm_state end;
 if __cm_state.depth>=64 then __cm_error("Catmio VM: call depth exceeded",0) end;
 __cm_state.depth+=1;
 local __cm_returns=__cm_pack(__cm_pcall(__cm_execute,__cm_m,__cm_up,__cm_state,...));
 __cm_state.depth-=1;if __cm_state.depth==0 then __cm_states[__cm_thread]=nil end;
 if not __cm_returns[1] then __cm_error(__cm_returns[2],0) end;
 return __cm_unpack(__cm_returns,2,__cm_returns.n);
 end;
 return function(...) return __cm_invoke(__cm_m,{},...) end;
end},{}):@ENTRY@()(...);'''



def pack_vm_manifest(manifest: dict) -> bytes:
    """Binary transport; checksums detect accidents, not malicious rewriting."""
    data=bytearray([7])
    def write(node,depth=1):
        if depth>80:raise VMCompileError('VM compiler limit reached')
        data.extend(struct.pack('<HHBIIIB',node['n'],node['d'],int(node['w']),*node['x'],node['s']))
        data.extend(bytes(node['y']))
        data.extend(struct.pack('<IIB',*node['q']))
        code=base64.b64decode(node['p'],validate=True)
        data.extend(struct.pack('<IIH',len(code),node['h'],len(node['k'])))
        data.extend(code)
        for kind,value in node['k']:
            if kind=='nil':data.append(0)
            elif kind=='bool':data.append(2 if value else 1)
            elif kind=='d':
                raw=base64.b64decode(value,validate=True)
                if len(raw)!=8:raise VMCompileError('VM compiler limit reached')
                data.append(3);data.extend(raw)
            elif kind=='s':
                raw=base64.b64decode(value,validate=True)
                data.append(4);data.extend(struct.pack('<I',len(raw)));data.extend(raw)
            elif kind=='f':data.extend([5,int(value=='inf')])
            elif kind=='r':
                data.append(6);data.extend(struct.pack('<H',len(value)))
                for reg in value:data.extend(struct.pack('<H',reg))
            else:raise VMCompileError('VM compiler limit reached')
        data.extend(struct.pack('<H',len(node['f'])))
        for child in node['f']:write(child,depth+1)
        if len(data)>MAX_VM_BLOB:raise VMCompileError('VM compiler limit reached')
    write(manifest)
    return bytes(data)



def fnv1a32(raw: bytes, initial: int = 2166136261) -> int:
    """Non-cryptographic checksum, independent of Adler; not a MAC/signature."""
    value=initial & 0xffffffff
    for byte in raw:value=((value ^ byte)*16777619) & 0xffffffff
    return value


def seal_vm_blob(raw: bytes, seed: int, stride: int) -> bytes:
    result=bytearray();previous=0
    for i,byte in enumerate(raw):
        cipher=byte^((seed+i*stride)%256)^previous
        result.append(cipher);previous=cipher
    return bytes(result)



BASE85_ALPHABET=b"0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz!#$%&()*+-;<=>?@^_`{|}~"


def encode_base85(raw: bytes) -> str:
    if len(raw)>MAX_VM_BLOB:raise VMCompileError('VM compiler limit reached')
    return base64.b85encode(raw).decode('ascii')


def decode_base85(text: str) -> bytes:
    """Strict canonical RFC-1924-alphabet transport, without padding characters."""
    if len(text)>MAX_VM_BLOB+(MAX_VM_BLOB+3)//4:raise ValueError('invalid base85')
    try:
        raw=base64.b85decode(text.encode('ascii'))
    except (ValueError,UnicodeError):raise ValueError('invalid base85') from None
    if len(raw)>MAX_VM_BLOB or encode_base85(raw)!=text:raise ValueError('invalid base85')
    return raw


def new_transport_profile(expected: int) -> bytes:
    if not 0<=expected<=MAX_VM_BLOB:raise ValueError('invalid transport length')
    rng=secrets.SystemRandom()
    alphabet=bytes(rng.sample(list(BASE85_ALPHABET),85))
    order=bytes(rng.sample(range(5),5))
    return alphabet+order+struct.pack('<IIII',secrets.randbits(32),rng.randrange(1,65536,2),secrets.randbits(32),expected)


def transport_parameters(profile: bytes):
    if not isinstance(profile,bytes) or len(profile)!=106:raise ValueError('invalid transport profile')
    alphabet=profile[:85];order=profile[85:90]
    state,multiplier,add,expected=struct.unpack('<IIII',profile[90:])
    if set(alphabet)!=set(BASE85_ALPHABET) or sorted(order)!=list(range(5)) or not 1<=multiplier<=65535 or multiplier%2!=1 or expected>MAX_VM_BLOB:
        raise ValueError('invalid transport profile')
    return alphabet,order,state,multiplier,add,expected


def encode_custom_transport(raw: bytes, profile: bytes) -> str:
    """Per-build, stateful radix85. Diversification only, not secret encryption."""
    alphabet,order,state,multiplier,add,expected=transport_parameters(profile)
    if len(raw)!=expected:raise ValueError('invalid transport length')
    result=bytearray()
    for offset in range(0,len(raw),4):
        word=int.from_bytes(raw[offset:offset+4].ljust(4,b'\0'),'little')^state
        digits=[0]*5;value=word
        for index in reversed(order):digits[index]=alphabet[value%85];value//=85
        result.extend(digits);state=(state*multiplier+word+add)&0xffffffff
    return result.decode('ascii')


def decode_custom_transport(text: str, profile: bytes) -> bytes:
    alphabet,order,state,multiplier,add,expected=transport_parameters(profile)
    if len(text)!=((expected+3)//4)*5:raise ValueError('invalid custom transport')
    try:encoded=text.encode('ascii')
    except (UnicodeError,AttributeError):raise ValueError('invalid custom transport') from None
    lookup={char:index for index,char in enumerate(alphabet)};result=bytearray()
    for offset in range(0,len(encoded),5):
        word=0
        for index in order:
            digit=lookup.get(encoded[offset+index])
            if digit is None:raise ValueError('invalid custom transport')
            word=word*85+digit
        if word>0xffffffff:raise ValueError('invalid custom transport')
        result.extend((word^state).to_bytes(4,'little'));state=(state*multiplier+word+add)&0xffffffff
    if any(result[expected:]):raise ValueError('noncanonical custom tail')
    return bytes(result[:expected])


def junk_code():
    """Larger but bounded cosmetic dead code; never a security boundary."""
    methods=[];branches=[];rng=secrets.SystemRandom()
    count=secrets.randbelow(5)+8
    numeric_keys=rng.sample(range(100000,10000000),count)
    shapes=list(range(5))*3;rng.shuffle(shapes)
    for i in range(count):
        a=secrets.randbelow(60000)+1;b=secrets.randbelow(60000)+1
        key=f'__cm_noise_{i}' if i%2 else f'[{numeric_keys[i]}]'
        body=f'local __cm_v=(__cm_v or {a})%65521;'
        shape=shapes[i]
        if shape==0:body+=f'if __cm_v<{a} then return (__cm_v*{b}+{a})%65521 else return (__cm_v+{b})%65521 end;'
        elif shape==1:body+=f'local __cm_t={{__cm_v,{a},{b}}};return (__cm_t[1]+__cm_t[2]*__cm_t[3])%65521;'
        elif shape==2:body+=f'local __cm_z={a};for __cm_j=1,3 do __cm_z=(__cm_z+__cm_v+{b})%65521 end;return __cm_z;'
        elif shape==3:body+=f'local __cm_t={{{a},{b},__cm_v}};local __cm_z=0;for __cm_j=3,1,-1 do __cm_z=(__cm_z*17+__cm_t[__cm_j])%65521 end;return __cm_z;'
        else:body+=f'local __cm_z=(__cm_v+{a})%4;if __cm_z<=1 then return (__cm_v+{b}+__cm_z)%65521 elseif __cm_z==2 then return (__cm_v*3+{a})%65521 else return (__cm_v+{a}+{b})%65521 end;'
        methods.append(f'{key}=function(__cm_self,__cm_v) {body} end')
    for i in range(secrets.randbelow(3)+3):
        value=secrets.randbelow(100000)+1;name=f'__cm_cold_{i}'
        condition=f'{name}<0' if i%2==0 else f'{name}%2==2'
        branches.append(f'do local {name}={value};if {condition} then {name}=({name}*17+31)%65521 end end;')
    return ','.join(methods),''.join(branches)


def reference_size_junk(minimum_chars: int) -> str:
    """Unused bounded functions to meet the requested source-length floor.

    Keys use a disjoint numeric range; function scopes share no runtime names.
    This filler is removable and has no authenticity/security significance.
    """
    if not 0<=minimum_chars<=MAX_OUTPUT:raise VMCompileError('VM compiler limit reached')
    if not minimum_chars:return '[11111111]=nil'
    chunks=[];size=0
    while size<minimum_chars:
        used=set();names=[]
        for _ in range(5):
            name=short_identifier(used);used.add(name);names.append(name)
        host,value,table,acc,index=names
        numbers=','.join(str(secrets.randbits(32)) for _ in range(secrets.randbelow(33)+32))
        item=(f'[{100000000+len(chunks)}]=function({host},{value})'
              f'local {table}={{{numbers}}};local {acc}=({value} or {secrets.randbelow(65521)})%65521;'
              f'for {index}=1,#{table} do {acc}=({acc}+{table}[{index}])%65521 end;return {acc} end')
        if chunks:size+=1
        chunks.append(item);size+=len(item)
    return ','.join(chunks)

def decimal_literal(raw: bytes) -> str:
    return '"'+''.join('\\'+str(byte).zfill(3) for byte in raw)+'"'


_GLOBALS=set('table unpack type error pcall coroutine setmetatable string math bit32 buffer'.split())
_LUA_KEYWORDS=set('and break continue do else elseif end false for function if in local nil not or repeat return then true until while'.split())



_OWN_FIELDS=set('d w x y q length program constants strings skey count tags f upcount image read read32 write xor byte create floor tostring freeze clear protected depth steps exhausted'.split())


def short_identifier(used):
    alphabet='abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ'
    for _ in range(10000):
        name=''.join(secrets.choice(alphabet) for _ in range(secrets.choice((2,3,3,4))))
        if name not in used and name not in _LUA_KEYWORDS|_GLOBALS|_OWN_FIELDS|{'getfenv'}:return name
    raise VMCompileError('VM compiler limit reached')


def compact_tokens(parts):
    # Do not merge identifiers/numbers or punctuation into a different lexer token.
    result=[];previous=''
    merged={'--','..','//','<=','>=','==','~=','+=','-=','*=','/=','%=','^=','::','->','<<','>>'}
    for current in parts:
        word=lambda c:c.isalnum() or c=='_'
        separator=bool(previous and (word(previous[-1]) and word(current[0]) or previous[-1:]+current[:1] in merged or previous[-1:].isdigit() and current.startswith('.')))
        if separator:result.append(' ')
        result.append(current);previous=current
    return ''.join(result)


_CUSTOM_METHODS='''__cm_transport_init=function(__cm_host,__cm_api,__cm_text,__cm_profile,__cm_expected,__cm_bad)
 if #__cm_profile~=106 or __cm_expected<0 or __cm_expected>2097152 or #__cm_text~=__cm_api.floor((__cm_expected+3)/4)*5 then __cm_bad() end;
 local __cm_allowed={};local __cm_alphabet="@CANONICAL@";
 for __cm_i=1,85 do __cm_allowed[__cm_api.byte(__cm_alphabet,__cm_i)]=true end;
 local __cm_map={};local __cm_order={};local __cm_seen={};
 for __cm_i=1,85 do
  local __cm_char=__cm_api.byte(__cm_profile,__cm_i);
  if not __cm_allowed[__cm_char] or __cm_map[__cm_char]~=nil then __cm_bad() end;
  __cm_map[__cm_char]=__cm_i-1;
 end;
 for __cm_i=1,5 do
  local __cm_value=__cm_api.byte(__cm_profile,85+__cm_i);
  if __cm_value>4 or __cm_seen[__cm_value] then __cm_bad() end;
  __cm_seen[__cm_value]=true;__cm_order[__cm_i]=__cm_value;
 end;
 local function __cm_word(__cm_at)
  return __cm_api.byte(__cm_profile,__cm_at)+__cm_api.byte(__cm_profile,__cm_at+1)*256+__cm_api.byte(__cm_profile,__cm_at+2)*65536+__cm_api.byte(__cm_profile,__cm_at+3)*16777216;
 end;
 local __cm_initial=__cm_word(91);local __cm_multiplier=__cm_word(95);local __cm_add=__cm_word(99);
 if __cm_word(103)~=__cm_expected or __cm_multiplier<1 or __cm_multiplier>65535 or __cm_multiplier%2~=1 then __cm_bad() end;
 __cm_api.freeze(__cm_map);__cm_api.freeze(__cm_order);
 return {1,0,__cm_initial,0,1,0,2166136261,__cm_map,__cm_order,__cm_multiplier,__cm_add,__cm_api.create(__cm_expected),__cm_expected};
end,
__cm_transport_chunk=function(__cm_host,__cm_api,__cm_text,__cm_s,__cm_groups,__cm_seed,__cm_stride,__cm_bad)
 local __cm_stop=__cm_s[1]+__cm_groups*5;if __cm_stop>#__cm_text+1 then __cm_stop=#__cm_text+1 end;
 while __cm_s[1]<__cm_stop do
  local __cm_word=0;
  for __cm_i=1,5 do
   local __cm_digit=__cm_s[8][__cm_api.byte(__cm_text,__cm_s[1]+__cm_s[9][__cm_i])];
   if __cm_digit==nil then __cm_bad() end;__cm_word=__cm_word*85+__cm_digit;
  end;
  if __cm_word>4294967295 then __cm_bad() end;
  local __cm_value=__cm_api.xor(__cm_word,__cm_s[3]);
  __cm_s[3]=(__cm_s[3]*__cm_s[10]+__cm_word+__cm_s[11])%4294967296;
  for __cm_i=0,3 do
   local __cm_cipher=__cm_value%256;__cm_value=__cm_api.floor(__cm_value/256);
   if __cm_s[2]<__cm_s[13] then
    local __cm_plain=__cm_api.xor(__cm_cipher,(__cm_seed+__cm_s[2]*__cm_stride)%256,__cm_s[4]);
    __cm_api.write(__cm_s[12],__cm_s[2],__cm_plain);__cm_s[4]=__cm_cipher;__cm_s[2]+=1;
    __cm_s[5]=(__cm_s[5]+__cm_plain)%65521;__cm_s[6]=(__cm_s[6]+__cm_s[5])%65521;
    local __cm_hash=__cm_api.xor(__cm_s[7],__cm_plain);__cm_s[7]=(__cm_hash*403+(__cm_hash%256)*16777216)%4294967296;
   elseif __cm_cipher~=0 then __cm_bad() end;
  end;
  __cm_s[1]+=5;
 end;
end'''


def custom_bootstrap_method() -> str:
    """Real bounded init/decode/verify state graph; random IDs/layout per build."""
    rng=secrets.SystemRandom();init,decode,verify,done=rng.sample(range(1024,65536),4)
    groups=rng.randrange(64,257)
    entries=[
        f'[{init}]=function() __cm_s=__cm_host:__cm_transport_init(__cm_api,__cm_text,__cm_profile,__cm_expected,__cm_bad);return {decode} end',
        f'[{decode}]=function() __cm_host:__cm_transport_chunk(__cm_api,__cm_text,__cm_s,{groups},__cm_seed,__cm_stride,__cm_bad);return if __cm_s[2]==__cm_expected then {verify} else {decode} end',
        f'[{verify}]=function() if __cm_s[1]~=#__cm_text+1 or __cm_s[2]~=__cm_expected or __cm_s[6]*65536+__cm_s[5]~=__cm_adler or __cm_s[7]~=__cm_fnv then __cm_bad() end;return {done} end',
    ];rng.shuffle(entries)
    return ('__cm_transport_boot=function(__cm_host,__cm_api,__cm_text,__cm_profile,__cm_expected,__cm_seed,__cm_stride,__cm_adler,__cm_fnv,__cm_bad) '
            'local __cm_s;local function __cm_load() local __cm_stages=__cm_api.freeze({'+','.join(entries)+'});'
            f'local __cm_phase={init};local __cm_ticks=0;while __cm_phase~={done} do '
            '__cm_ticks+=1;if __cm_ticks>__cm_api.floor((__cm_expected+3)/4)+3 then __cm_bad() end;'
            'local __cm_fn=__cm_stages[__cm_phase];if __cm_fn==nil then __cm_bad() end;__cm_phase=__cm_fn();end;'
            'return __cm_s[12],__cm_s[5],__cm_s[6],__cm_s[7];end;'
            'local __cm_ok,__cm_blob,__cm_a,__cm_z,__cm_h=__cm_api.protected(__cm_load);'
            'if not __cm_ok then if __cm_s~=nil then __cm_api.clear(__cm_s[12],0,0,__cm_s[13]) end;__cm_bad() end;'
            'return __cm_blob,__cm_a,__cm_z,__cm_h;end')


_TABLE_METHODS='''__cm_base85=function(__cm_host,__cm_api,__cm_text,__cm_alphabet,__cm_expected,__cm_bad)
 if __cm_expected<0 or __cm_expected>2097152 or #__cm_text~=__cm_expected+__cm_api.floor((__cm_expected+3)/4) or #__cm_text%5==1 then __cm_bad() end;
 local __cm_map={};for __cm_i=1,85 do __cm_map[__cm_api.byte(__cm_alphabet,__cm_i)]=__cm_i-1 end;
 local __cm_out=__cm_api.create(__cm_expected);local __cm_at=0;
 for __cm_start=1,#__cm_text,5 do
  local __cm_count=#__cm_text-__cm_start+1;if __cm_count>5 then __cm_count=5 end;
  local __cm_value=0;
  for __cm_j=0,4 do
   local __cm_digit=84;
   if __cm_j<__cm_count then __cm_digit=__cm_map[__cm_api.byte(__cm_text,__cm_start+__cm_j)];if __cm_digit==nil then __cm_bad() end end;
   __cm_value=__cm_value*85+__cm_digit;
  end;
  if __cm_value>4294967295 then __cm_bad() end;
  local __cm_keep=if __cm_count==5 then 4 else __cm_count-1;
  if __cm_count<5 then
   local __cm_scale=256^(4-__cm_keep);local __cm_canonical=__cm_api.floor(__cm_value/__cm_scale)*__cm_scale;
   local __cm_digits={};for __cm_j=5,1,-1 do __cm_digits[__cm_j]=__cm_canonical%85;__cm_canonical=__cm_api.floor(__cm_canonical/85) end;
   for __cm_j=1,__cm_count do if __cm_digits[__cm_j]~=__cm_map[__cm_api.byte(__cm_text,__cm_start+__cm_j-1)] then __cm_bad() end end;
  end;
  for __cm_j=0,__cm_keep-1 do
   if __cm_at>=__cm_expected then __cm_bad() end;
   __cm_api.write(__cm_out,__cm_at,__cm_api.floor(__cm_value/256^(3-__cm_j))%256);__cm_at+=1;
  end;
 end;
 if __cm_at~=__cm_expected then __cm_bad() end;return __cm_api.tostring(__cm_out);
end,
__cm_unseal=function(__cm_host,__cm_api,__cm_blob,__cm_start,__cm_stop,__cm_seed,__cm_stride,__cm_prev,__cm_aa,__cm_zz,__cm_fnv)
 for __cm_i=__cm_start,__cm_stop-1 do
  local __cm_cipher=__cm_api.read(__cm_blob,__cm_i);
  local __cm_plain=__cm_api.xor(__cm_cipher,(__cm_seed+__cm_i*__cm_stride)%256,__cm_prev);
  __cm_api.write(__cm_blob,__cm_i,__cm_plain);__cm_prev=__cm_cipher;
  __cm_aa=(__cm_aa+__cm_plain)%65521;__cm_zz=(__cm_zz+__cm_aa)%65521;
  __cm_fnv=__cm_api.xor(__cm_fnv,__cm_plain);__cm_fnv=(__cm_fnv*403+(__cm_fnv%256)*16777216)%4294967296;
 end;
 return __cm_stop,__cm_prev,__cm_aa,__cm_zz,__cm_fnv;
end,
__cm_same=function(__cm_host,__cm_api,__cm_program,__cm_image,__cm_start,__cm_stop)
 for __cm_i=__cm_start,__cm_stop-1 do
  if __cm_api.read(__cm_program,__cm_i)~=__cm_api.byte(__cm_image,__cm_i+1) then return false end;
 end;return true;
end,
__cm_decode=function(__cm_host,__cm_api,__cm_m,__cm_pc)
 local __cm_position=__cm_pc/13+1;
 local __cm_mask=(__cm_position*__cm_m.q[1]+__cm_m.q[2])%4294967296;
 return __cm_api.xor(__cm_api.read(__cm_m.program,__cm_pc+__cm_m.y[1]),(__cm_position+__cm_m.q[3])%256),
 __cm_api.xor(__cm_api.read32(__cm_m.program,__cm_pc+__cm_m.y[2]),__cm_m.x[1],__cm_mask),
 __cm_api.xor(__cm_api.read32(__cm_m.program,__cm_pc+__cm_m.y[3]),__cm_m.x[2],__cm_mask),
 __cm_api.xor(__cm_api.read32(__cm_m.program,__cm_pc+__cm_m.y[4]),__cm_m.x[3],__cm_mask);
end'''


def dispatch_tree(order,mapping):
    ordered=sorted(order,key=mapping.__getitem__)
    def branch(ops):
        if len(ops)==1:
            op=ops[0]
            return f'if __cm_op=={mapping[op]} then {_HANDLERS[op]} else __cm_bad() end;'
        midpoint=len(ops)//2
        return f'if __cm_op<={mapping[ops[midpoint-1]]} then {branch(ops[:midpoint])} else {branch(ops[midpoint:])} end;'
    return branch(ordered)


def dispatch_routes(order,mapping):
    """Frozen indirect routes with a per-build operand ABI and local parameters.

    Slot mixing and parameter names are recoverable from the runtime. This is
    diversification, not authorization or confidentiality from the client.
    """
    rng=secrets.SystemRandom();multiplier=rng.randrange(1,256,2);salt=rng.randrange(256)
    permutation=rng.sample(range(3),3);operands=('__cm_a','__cm_b','__cm_c');entries=[]
    for index,op in enumerate(order):
        names=[f'__cm_route_{index}_{i}' for i in range(3)]
        replacements=dict(zip(operands,names))
        body=re.sub(r'\b__cm_[abc]\b',lambda m:replacements[m[0]],_HANDLERS[op])
        params=','.join(names[i] for i in permutation)
        slot=(mapping[op]*multiplier+salt)%256+1
        entries.append(f'[{slot}]=function({params}) {body} end')
    setup='local __cm_routes=__cm_freeze({'+','.join(entries)+'});'
    arguments=','.join(operands[i] for i in permutation)
    body=f'local __cm_handler=__cm_routes[(__cm_op*{multiplier}+{salt})%256+1];if __cm_handler==nil then __cm_bad() end;return __cm_handler({arguments});'
    return setup,body


def opaque_runtime(code: str) -> str:
    """Only getfenv is a plaintext bootstrap API; strings are decimal escapes.

    Internal names and record keys are randomized, not user code identifiers.
    This is reversible representation hiding, not secret-key encryption.
    """
    tokens=tokenize(code);names={};parts=[];fields={}
    for i,token in enumerate(tokens):
        text=token.text
        if token.kind=='string':text=token.text if token.value==b'@BLOB@' else decimal_literal(token.value)
        elif token.kind=='name' and text.startswith('__cm_'):
            if text not in names:names[text]=short_identifier(set(names.values())|set(fields.values()))
            text=names[text]
        elif token.kind=='name' and text in _GLOBALS:
            # All global names except the one bootstrap primitive are looked up opaquely.
            if i and tokens[i-1].text=='.':
                parts.pop();text='['+decimal_literal(text.encode())+']'
            else:
                env=names.setdefault('__cm_env',short_identifier(set(names.values())|set(fields.values())))
                text=env+'['+decimal_literal(text.encode())+']'
        elif token.kind=='name' and text in _OWN_FIELDS and not (i>=2 and tokens[i-1].text=='.' and tokens[i-2].text in _GLOBALS):
            if text not in fields:fields[text]=short_identifier(set(names.values())|set(fields.values()))
            text=fields[text]
        elif token.kind=='name' and text not in _LUA_KEYWORDS and text!='getfenv':
            if i and tokens[i-1].text=='.':
                parts.pop();text='['+decimal_literal(text.encode())+']'
            elif i+1<len(tokens) and tokens[i+1].text=='=' and i and tokens[i-1].text in ('{',',',';'):
                text='['+decimal_literal(text.encode())+']'
            else:raise RuntimeError('unexpected public identifier in VM runtime')
        parts.append(text)
    return compact_tokens(parts)



def validation_body(op: str) -> str:
    """Static well-formedness only, not program authenticity or type safety."""
    predicates=[];after=[]
    for index,role in enumerate(ROLES[op]):
        value=('__cm_a','__cm_b','__cm_c')[index]
        if role=='r':
            minimum=0 if op=='CELL' and index==1 else 1
            predicates.append(f'({value}<{minimum} or {value}>__cm_m.n)')
        elif role=='k':predicates.append(f'({value}<1 or {value}>__cm_m.count)')
        elif role=='j':predicates.append(f'({value}<1 or {value}>__cm_m.length/13)')
        elif role=='-':predicates.append(f'{value}~=0')
    # Run range predicates first, so later tag/shape checks cannot index an invalid slot.
    body='if '+' or '.join(predicates)+' then __cm_bad() end;'
    extra={
        'CONST':'__cm_m.tags[__cm_b]==6',
        'KPACK':'__cm_m.tags[__cm_b]==6',
        'GGET':'__cm_m.tags[__cm_b]~=4',
        'GSET':'__cm_m.tags[__cm_a]~=4',
        'PACK':'__cm_m.tags[__cm_b]~=6 or (__cm_c~=0 and __cm_c~=1) or (__cm_c==1 and #__cm_m.constants[__cm_b]<1)',
        'FORTEST':'__cm_m.tags[__cm_c]~=6 or #__cm_m.constants[__cm_c]~=2',
        'CLOSURE':'__cm_b<1 or __cm_b>#__cm_m.f or __cm_m.tags[__cm_c]~=6 or #__cm_m.constants[__cm_c]~=__cm_m.f[__cm_b].upcount',
        'ARG':'__cm_b<1 or __cm_b>__cm_m.d',
        'PGET':'__cm_c<1 or __cm_c>8192',
        'APPEND':'__cm_c<1 or __cm_c>8192',
    }.get(op)
    if op in {v+suffix for v in BINOPS.values() for suffix in ('RK','KR')}:
        constant='__cm_c' if op.endswith('RK') else '__cm_b'
        extra=f'__cm_m.tags[{constant}]==6'
    if extra:body+='if '+extra+' then __cm_bad() end;'
    if op in ('UGET','UCELL','USET'):
        value='__cm_a' if op=='USET' else '__cm_b'
        body+=f'if {value}<1 or {value}>8192 then __cm_bad() end;'
        body+=f'if {value}>__cm_m.upcount then __cm_m.upcount={value} end;'
    if op=='VARARG':body+='if not __cm_m.w then __cm_bad() end;'
    body+='return '+('true' if op in ('RETURN','JMP') else 'false')
    return body

def obfuscate_vm(source: bytes, *, max_output: int = MAX_OUTPUT) -> bytes:
    try:
        program=scatter_program(fuse_program(compile_program(source)))
        if min(MAX_OUTPUT,max_output)<MIN_REFERENCE_OUTPUT:
            from catlog.obfuscator import ObfuscationError
            raise ObfuscationError('output exceeds the configured limit')
        manifest=make_vm_manifest(program)
        mapping=manifest.pop('o');used=used_opcodes(program)
        order=[op for op in mapping if op in used];secrets.SystemRandom().shuffle(order)
        dispatch_setup,dispatch=dispatch_routes(order,mapping)
        checks=','.join(f'[{mapping[op]}]=function(__cm_m,__cm_a,__cm_b,__cm_c) {validation_body(op)} end' for op in order)
        costs=','.join(f'[{mapping[op]}]={instruction_cost(op)}' for op in order)
        raw=pack_vm_manifest(manifest);content_length=len(raw)
        raw+=secrets.token_bytes(max(0,MIN_REFERENCE_BLOB-content_length))
        seed=secrets.randbelow(256);stride=secrets.randbelow(128)*2+1
        blob=seal_vm_blob(raw,seed,stride)
        profile=new_transport_profile(len(blob));encoded=encode_custom_transport(blob,profile)
        noise,cold=junk_code()
        # The generated body never contains JSON or a table of string API names.
        code=_RUNTIME.replace('@DISPATCH_SETUP@',dispatch_setup).replace('@DISPATCH@',dispatch).replace('@CHECKS@',checks).replace('@COSTS@',costs).replace('@STEP_LIMIT@',str(STEP_LIMIT)).replace('@METHODS@',_CUSTOM_METHODS+','+custom_bootstrap_method()+',__cm_same='+_TABLE_METHODS.split(',\n__cm_same=',1)[1]+','+noise+','+_SIZE_JUNK_MARKER).replace('@JUNK_BRANCHES@',cold).replace('@CANONICAL@',BASE85_ALPHABET.decode('ascii')).replace('@ENTRY@','__cm_entry').replace('@CHUNK@',str(secrets.randbelow(193)+64))
        for name,value in [('MEM_MUL',secrets.randbelow(128)*2+1),('MEM_SEED',secrets.randbelow(255)+1),('CONTENT_LENGTH',content_length),('LENGTH',len(raw)),('SEED',seed),('STRIDE',stride),('HASH',zlib.adler32(raw)&0xffffffff),('FNV',fnv1a32(raw))]:
            code=code.replace('@'+name+'@',str(value))
        code=code.replace('"@PROFILE@"',decimal_literal(profile))
        code=opaque_runtime(code).replace('"@BLOB@"','"'+encoded+'"')
        banner='--[[ '+BANNER.removeprefix('-- ')+' ]] '
        needed=max(0,MIN_REFERENCE_OUTPUT-len(banner)-len(code)+len(_SIZE_JUNK_MARKER))
        code=code.replace(_SIZE_JUNK_MARKER,reference_size_junk(needed),1)
        output=(banner+code).encode('ascii')
        if len(output)>min(MAX_OUTPUT,max_output):
            from catlog.obfuscator import ObfuscationError
            raise ObfuscationError('output exceeds the configured limit')
        return output
    except (RecursionError,OverflowError):
        raise VMCompileError('VM compiler limit reached') from None
