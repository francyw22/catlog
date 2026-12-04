"""Experimental private-storage VM for Catmio 7.15. NOT production.

No mutation of compiler module globals, monkeypatching or execution of inputs.
Reuses the compiler/IR, with private loader, instruction storage and decode.
"""
from pathlib import Path
import secrets
import zlib
import os
import sys
ROOT=Path(__file__).resolve().parent
BASE=Path(os.environ.get('CATMIO_SOURCE_ROOT',ROOT/'bot_completo'))
if not BASE.exists():BASE=Path('/home/user/catlog_current')
sys.path.insert(0,str(BASE))
from catlog import vm_obfuscator as vm
from catlog.obfuscator import ObfuscationError

EXPERIMENT_REVISION='private-vm-lab-3 (not a production revision)'


def stream_method():
    return (ROOT/'stream_reader.luau').read_text().strip()


def replace_once(text,old,new):
    if text.count(old)!=1:raise RuntimeError('base runtime changed: expected unique loader anchor')
    return text.replace(old,new,1)


def runtime_template():
    if vm.ENGINE_REVISION!='7.15':raise RuntimeError('experimental loader requires the preserved 7.15 base')
    code=vm._RUNTIME
    start=code.index(' local __cm_native_write=');end=code.index(' local __cm_api=',start)
    code=code[:start]+code[end:]
    code=replace_once(code,'write=__cm_store,','write=buffer.writeu8,')
    code=replace_once(code,'protected=pcall});','protected=pcall,char=string.char,concat=table.concat,float=buffer.readf64,kind=type});')
    start=code.index(' local __cm_blob,__cm_aa,');end=code.index(' local function __cm_parse()',start)
    loader=''' local __cm_stream_read,__cm_stream_string,__cm_stream_number,__cm_stream_close,__cm_aa,__cm_zz,__cm_fnv=__cm_stream_open(__cm_api,"@BLOB@","@PROFILE@",@LENGTH@,@SEED@,@STRIDE@,@HASH@,@FNV@,@CONTENT_LENGTH@,__cm_bad);
 if __cm_zz*65536+__cm_aa~=@HASH@ or __cm_fnv~=@FNV@ then __cm_stream_close();__cm_bad() end;
 local __cm_at=0;local __cm_content_size=@CONTENT_LENGTH@;
 local function __cm_need(__cm_n)
  if __cm_n<0 or __cm_at+__cm_n>__cm_content_size then __cm_bad() end;
  __cm_at+=__cm_n;
 end;
 local function __cm_u8() __cm_need(1);return __cm_stream_read() end;
 local function __cm_u16() local __cm_a=__cm_u8();return __cm_a+__cm_u8()*256 end;
 local function __cm_u32() local __cm_a=__cm_u16();return __cm_a+__cm_u16()*65536 end;
 local function __cm_number() __cm_need(8);return __cm_stream_number() end;
 local function __cm_string(__cm_n) __cm_need(__cm_n);return __cm_stream_string(__cm_n) end;
'''
    code=code[:start]+stream_method()+'\n'+loader+code[end:]
    code=replace_once(code,' __cm_fill(__cm_blob,0,0,__cm_size);__cm_blob=nil;',' __cm_stream_close();__cm_stream_read=nil;__cm_stream_string=nil;__cm_stream_number=nil;__cm_stream_close=nil;')
    if '__cm_blob' in code or '__cm_memory_key' in code:raise RuntimeError('old loader residue')
    from harden_runtime import harden
    return harden(code)


def obfuscate_streaming(source: bytes, *, max_output: int=vm.MAX_OUTPUT) -> bytes:
    if min(vm.MAX_OUTPUT,max_output)<vm.MIN_REFERENCE_OUTPUT:raise ObfuscationError('output exceeds the configured limit')
    program=vm.scatter_program(vm.fuse_program(vm.compile_program(source)))
    manifest=vm.make_vm_manifest(program);mapping=manifest.pop('o');used=vm.used_opcodes(program)
    order=[op for op in mapping if op in used];secrets.SystemRandom().shuffle(order)
    setup,dispatch=vm.dispatch_routes(order,mapping)
    if not setup.startswith('local __cm_routes=__cm_freeze({') or not setup.endswith('});'):
        raise RuntimeError('incompatible private dispatch setup')
    setup=setup.replace('local __cm_routes=__cm_freeze({','local __cm_routes={',1)[:-3]+'};'
    checks=','.join(f'[{mapping[op]}]=function(__cm_m,__cm_a,__cm_b,__cm_c) {vm.validation_body(op)} end' for op in order)
    costs=','.join(f'[{mapping[op]}]={vm.instruction_cost(op)}' for op in order)
    raw=vm.pack_vm_manifest(manifest);content_length=len(raw)
    raw+=secrets.token_bytes(max(0,vm.MIN_REFERENCE_BLOB-content_length))
    seed=secrets.randbelow(256);stride=secrets.randbelow(128)*2+1
    sealed=vm.seal_vm_blob(raw,seed,stride);profile=vm.new_transport_profile(len(sealed));encoded=vm.encode_custom_transport(sealed,profile)
    noise,cold=vm.junk_code()
    methods=noise+','+vm._SIZE_JUNK_MARKER
    code=runtime_template()
    replacements={'DISPATCH_SETUP':setup,'DISPATCH':dispatch,'CHECKS':checks,'COSTS':costs,'STEP_LIMIT':str(vm.STEP_LIMIT),'METHODS':methods,'JUNK_BRANCHES':cold,'CANONICAL':vm.BASE85_ALPHABET.decode(),'ENTRY':'__cm_entry','CONTENT_LENGTH':str(content_length),'LENGTH':str(len(raw)),'SEED':str(seed),'STRIDE':str(stride),'HASH':str(zlib.adler32(raw)&0xffffffff),'FNV':str(vm.fnv1a32(raw))}
    for key,value in replacements.items():code=code.replace('@'+key+'@',value)
    code=code.replace('"@PROFILE@"',vm.decimal_literal(profile))
    code=vm.opaque_runtime(code).replace('"@BLOB@"','"'+encoded+'"')
    banner='--[[ '+vm.BANNER.removeprefix('-- ')+' ]] '
    needed=max(0,vm.MIN_REFERENCE_OUTPUT-len(banner)-len(code)+len(vm._SIZE_JUNK_MARKER))
    code=code.replace(vm._SIZE_JUNK_MARKER,vm.reference_size_junk(needed),1)
    payload=(banner+code).encode('ascii')
    if len(payload)>min(vm.MAX_OUTPUT,max_output):raise ObfuscationError('output exceeds the configured limit')
    return payload


def main():
    import argparse
    parser=argparse.ArgumentParser(description=EXPERIMENT_REVISION);parser.add_argument('input');parser.add_argument('output');args=parser.parse_args()
    src=Path(args.input).read_bytes();payload=obfuscate_streaming(src);Path(args.output).write_bytes(payload)
    print(f'Experimental output: {len(payload)} bytes; not deployed')


if __name__=='__main__':main()
