"""Controlled bytecode mutation of our reviewed root-only fixture, from sample data.
Extends the extractor written in the immediately preceding sample-only exercise.
No obfuscator/compiler, original source, or historic project decoder is used.
"""
import argparse
import hashlib
import importlib.util
import json
import re
import struct
import zlib
from pathlib import Path

ROOT=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('sample_recovery',ROOT/'sample_data.py')
r=importlib.util.module_from_spec(spec);spec.loader.exec_module(r)


def fnv(data):
    value=2166136261
    for b in data:value=((value^b)*16777619)&r.MASK
    return value


def unpack_sample(source):
    call=re.search(r'=\w+\(\w+,('+r.STR+r'),('+r.STR+r'),(\d+),(\d+),(\d+),(\d+),(\d+),(\d+),\w+\)',source)
    r.require(call is not None,'sample loader not recognized')
    wire,profile=r.lua_bytes(call[1]),r.lua_bytes(call[2])
    length,seed,step,adler,checksum,useful=map(int,call.groups()[2:])
    r.require(len(profile)==106 and len(wire)==((length+3)//4)*5,'profile sizes')
    alphabet=profile[:85];order=profile[85:90]
    r.require(len(set(alphabet))==85 and sorted(order)==list(range(5)),'alphabet/order')
    state,mult,add,declared=struct.unpack('<IIII',profile[90:])
    r.require(declared==length and length<=2097152,'envelope bound')
    digits={c:i for i,c in enumerate(alphabet)};sealed=bytearray()
    for offset in range(0,len(wire),5):
        word=0
        for position in order:word=word*85+digits[wire[offset+position]]
        r.require(word<=r.MASK,'overflow')
        sealed.extend(struct.pack('<I',word^state));state=(state*mult+word+add)&r.MASK
    r.require(not any(sealed[length:]),'tail')
    clear=bytearray();previous=0
    for i,current in enumerate(sealed[:length]):
        clear.append(current^((seed+i*step)&255)^previous);previous=current
    r.require(zlib.adler32(clear)==adler and fnv(clear)==checksum,'input checksums')
    reader=r.Reader(clear[:useful]);r.require(reader.byte()==7,'version')
    proto=r.parse_proto(reader);r.require(reader.pos==useful,'useful data bounds')
    return call,profile,clear,proto


def pack_transport(clear,profile,seed,step):
    sealed=bytearray();previous=0
    for i,plain in enumerate(clear):
        value=plain^((seed+i*step)&255)^previous
        sealed.append(value);previous=value
    sealed.extend(bytes((-len(sealed))%4))
    alphabet=profile[:85];order=profile[85:90]
    state,mult,add,declared=struct.unpack('<IIII',profile[90:])
    r.require(declared==len(clear),'changed envelope size')
    wire=bytearray()
    for offset in range(0,len(sealed),4):
        word=struct.unpack_from('<I',sealed,offset)[0]^state
        value=word;group=bytearray(5)
        for j in range(4,-1,-1):
            value,digit=divmod(value,85);group[order[j]]=alphabet[digit]
        r.require(value==0,'radix overflow')
        wire.extend(group);state=(state*mult+word+add)&r.MASK
    return bytes(wire)


def render(source,call,profile,clear,repair_envelope=True):
    wire=pack_transport(clear,profile,int(call[4]),int(call[5]))
    replacements=[(call.start(1),call.end(1),r.lua_literal(wire))]
    tail=source[call.end():]
    if repair_envelope:
        adler=zlib.adler32(clear);checksum=fnv(clear)
        replacements.extend([(call.start(6),call.end(6),str(adler)),(call.start(7),call.end(7),str(checksum))])
        check=re.search(r'if (\w+)\*65536\+(\w+)~=(\d+) or (\w+)~=(\d+) then',tail[:250])
        r.require(check is not None and int(check[3])==int(call[6]) and int(check[5])==int(call[7]),'redundant check not recognized')
        for group,value in [(3,adler),(5,checksum)]:
            replacements.append((call.end()+check.start(group),call.end()+check.end(group),str(value)))
    result=source
    for start,end,text in sorted(replacements,reverse=True):result=result[:start]+text+result[end:]
    return result


def root_program_layout(clear):
    # Walk the same header types exposed by input.lua's parser, avoiding magic offsets.
    rd=r.Reader(clear);r.require(rd.byte()==7,'version')
    rd.short();rd.short();rd.byte()
    for _ in range(3):rd.word()
    rd.byte()
    for _ in range(4):rd.byte()
    rd.word();rd.word();rd.byte()
    size=rd.word();checksum_offset=rd.pos;rd.word();rd.short()
    return rd.pos,size,checksum_offset


def create_variants(path,out):
    out=Path(out);out.mkdir(parents=True,exist_ok=True)
    source=Path(path).read_text();call,profile,clear,proto=unpack_sample(source)
    audit_spec=importlib.util.spec_from_file_location('static_audit',ROOT/'adapted_static_audit.py')
    auditor=importlib.util.module_from_spec(audit_spec);audit_spec.loader.exec_module(auditor)
    handlers=auditor.dispatcher(source)
    target=next({'pc':i,'opcode':op,'a':a,'b':b,'c':c,'semantics':'add_const'} for i,(op,a,b,c) in enumerate(proto['instructions'],1) if handlers[op]['kind']=='BINARY_RK' and handlers[op].get('operator')=='+')
    # Pick another numeric constant from the sample, without hardcoding the result.
    old_index=target['c'];old_value=proto['constants'][old_index-1]['value']
    candidates=[i for i,c in enumerate(proto['constants'],1) if c['tag']==3 and c['value']!=old_value]
    r.require(candidates,'no alternate numeric constant')
    new_index=candidates[0]
    program_start,size,program_checksum_offset=root_program_layout(clear)
    pc=target['pc'];word_offset=program_start+(pc-1)*13+proto['offsets'][3]
    mask=(pc*proto['record_mask'][0]+proto['record_mask'][1])&r.MASK
    patched=bytearray(clear)
    struct.pack_into('<I',patched,word_offset,new_index^proto['keys'][2]^mask)
    variants={}
    # Same instruction alteration, with distinct levels of repair.
    for name,repair_program,repair_outer in [
        ('unrepaired',False,False),('outer_only',False,True),('fully_repaired',True,True)]:
        data=bytearray(patched)
        if repair_program:struct.pack_into('<I',data,program_checksum_offset,zlib.adler32(data[program_start:program_start+size]))
        generated=render(source,call,profile,data,repair_outer)
        dest=out/(name+'.lua');dest.write_text(generated)
        variants[name]={'path':dest.name,'bytes':dest.stat().st_size,'sha256':hashlib.sha256(dest.read_bytes()).hexdigest(),'program_checksum_repaired':repair_program,'envelope_checksums_repaired':repair_outer}
    # All checksums repaired, but invalid A=0. The verifier must still reject it.
    invalid=bytearray(patched)
    a_offset=program_start+(pc-1)*13+proto['offsets'][1]
    struct.pack_into('<I',invalid,a_offset,proto['keys'][0]^mask)
    struct.pack_into('<I',invalid,program_checksum_offset,zlib.adler32(invalid[program_start:program_start+size]))
    generated=render(source,call,profile,invalid,True)
    dest=out/'invalid_register_repaired.lua';dest.write_text(generated)
    variants['invalid_register_repaired']={'path':dest.name,'sha256':hashlib.sha256(dest.read_bytes()).hexdigest(),'program_checksum_repaired':True,'envelope_checksums_repaired':True,'invalid_operand_a':0}
    # Repacking without changing plaintext must reproduce the literal's wire bytes.
    roundtrip=pack_transport(clear,profile,int(call[4]),int(call[5]))
    r.require(roundtrip==r.lua_bytes(call[1]),'transport roundtrip mismatch')
    report={'input_sha256':hashlib.sha256(Path(path).read_bytes()).hexdigest(),'input_only_sample_and_immediate_sample_extractor':True,'compiler_or_original_source_read':False,'production_modified':False,'pc':pc,'opcode':target['opcode'],'operation':target['semantics'],'operand_changed':'C','old_constant_index':old_index,'new_constant_index':new_index,'old_value':old_value,'new_value':proto['constants'][new_index-1]['value'],'original_useful_bytes_changed_before_checksum_repairs':sum(a!=b for a,b in zip(clear,patched)),'only_instruction_operand_changed_before_checksum_repairs':True,'transport_roundtrip_identical':True,'verifier_and_handlers_edited':False,'variants':variants,'runtime_execution_claim':False,'scope':'reviewed root-only Catmio fixture; no arbitrary code mutation guarantee'}
    (out/'mutation_report.json').write_text(json.dumps(report,indent=2)+'\n')
    print(json.dumps(report,indent=2));return report


if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('sample');p.add_argument('output');a=p.parse_args();create_variants(a.sample,a.output)
