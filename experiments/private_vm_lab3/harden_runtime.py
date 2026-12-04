"""Specific native-observer hardening. Not static confidentiality/authentication."""
from pathlib import Path
ROOT=Path(__file__).resolve().parent


def once(text,old,new):
    if text.count(old)!=1:raise RuntimeError('incompatible runtime anchor: '+old[:90])
    return text.replace(old,new,1)


def harden(code):
    # Local XOR implementation: never pass operands/results to native bxor.
    reader=(ROOT/'stream_reader.luau').read_text()
    helpers=reader[reader.index(' local __cm_nibbles='):reader.index(' local function __cm_integer(')]
    helpers+='''
 local function __cm_xor(__cm_a,__cm_b,__cm_c)
  local __cm_value=__cm_xorword(__cm_a,__cm_b);
  if __cm_c~=nil then __cm_value=__cm_xorword(__cm_value,__cm_c) end;
  return __cm_value;
 end;
 local __cm_private={};
 local function __cm_private_word(__cm_v,__cm_at)
  return __cm_v[__cm_at]+__cm_v[__cm_at+1]*256+__cm_v[__cm_at+2]*65536+__cm_v[__cm_at+3]*16777216;
 end;
 local function __cm_decode_private(__cm_m,__cm_pc)
  local __cm_p=__cm_private[__cm_m];
  if __cm_p==nil or __cm_pc<0 or __cm_pc%13~=0 or __cm_pc+13>__cm_m.length then __cm_bad() end;
  local __cm_position=__cm_pc/13+1;
  local __cm_mask=(__cm_position*__cm_p.__cm_q[1]+__cm_p.__cm_q[2])%4294967296;
  return __cm_xorbyte(__cm_p.__cm_bytes[__cm_pc+__cm_p.__cm_y[1]+1],(__cm_position+__cm_p.__cm_q[3])%256),
   __cm_xor(__cm_private_word(__cm_p.__cm_bytes,__cm_pc+__cm_p.__cm_y[2]+1),__cm_p.__cm_x[1],__cm_mask),
   __cm_xor(__cm_private_word(__cm_p.__cm_bytes,__cm_pc+__cm_p.__cm_y[3]+1),__cm_p.__cm_x[2],__cm_mask),
   __cm_xor(__cm_private_word(__cm_p.__cm_bytes,__cm_pc+__cm_p.__cm_y[4]+1),__cm_p.__cm_x[3],__cm_mask);
 end;
'''
    code=once(code,' local __cm_xor=bit32.bxor;local __cm_read8=buffer.readu8;local __cm_read32=buffer.readu32;','')
    code=once(code,'xor=bit32.bxor,','')
    code=once(code,' local __cm_api=__cm_freeze({',' local __cm_api={')
    code=once(code,'kind=type});','kind=type};')
    code=once(code,' __cm_freeze(__cm_host);','')
    code=once(code,' local __cm_checks=__cm_freeze({@CHECKS@});',' local __cm_checks={@CHECKS@};')
    code=once(code,' local __cm_costs=__cm_freeze({@COSTS@});',' local __cm_costs={@COSTS@};')
    anchor=' local function __cm_bad() __cm_error("Catmio VM: invalid bytecode",0) end;'
    code=once(code,anchor,anchor+'\n'+helpers)
    code=once(code,'  __cm_m.image=buffer.tostring(__cm_m.program);\n','')
    code=once(code,'  __cm_freeze(__cm_m.x);__cm_freeze(__cm_m.y);__cm_freeze(__cm_m.q);\n','')
    anchor='  local __cm_m={n=__cm_u16(),d=__cm_u16()};local __cm_vararg=__cm_u8();'
    code=once(code,anchor,anchor+'\n  __cm_private[__cm_m]={};')
    code=once(code,'  __cm_m.length=__cm_length;__cm_m.program=__cm_from(__cm_string(__cm_length));','''  __cm_m.length=__cm_length;local __cm_bytes={};
  for __cm_i=1,__cm_length do __cm_bytes[__cm_i]=__cm_u8() end;
  __cm_private[__cm_m].__cm_bytes=__cm_bytes;''')
    code=once(code,'__cm_read8(__cm_m.program,__cm_i)','__cm_bytes[__cm_i+1]')
    start=code.index('   local __cm_position=__cm_pc/13+1;',code.index(' local function __cm_verify('))
    end=code.index('   local __cm_check=',start)
    code=code[:start]+'   local __cm_op,__cm_a,__cm_b,__cm_c=__cm_decode_private(__cm_m,__cm_pc);\n'+code[end:]
    code=once(code,'local __cm_program=__cm_m.program;','')
    code=once(code,'  if not __cm_host:__cm_same(__cm_api,__cm_program,__cm_m.image,__cm_pc,__cm_pc+13) then __cm_bad() end;\n','')
    code=once(code,'__cm_host:__cm_decode(__cm_api,__cm_m,__cm_pc)','__cm_decode_private(__cm_m,__cm_pc)')
    code=once(code,' if not __cm_host:__cm_same(__cm_api,__cm_m.program,__cm_m.image,0,__cm_m.length) then __cm_bad() end;\n','')
    start=code.index(' local function __cm_lock(');end=code.index(' __cm_checks=nil;',start)
    code=code[:start]+code[end:]
    # Metadata used to decode instructions is private too, not handed to freeze.
    for name in ('x','y','q','skey'):
        code=code.replace('__cm_m.'+name, '__cm_private[__cm_m].__cm_'+name)
    for residue in ('__cm_m.program','__cm_m.image','__cm_host:__cm_decode','__cm_host:__cm_same','bit32.bxor'):
        if residue in code:raise RuntimeError('unexpected exposed runtime residue: '+residue)
    return code
