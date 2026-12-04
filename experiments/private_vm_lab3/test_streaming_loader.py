"""Experimental loader tests. Only generated benign programs are executed."""
from pathlib import Path
import math,os,random,struct,subprocess,sys,tempfile,unittest,zlib
from unittest.mock import patch
ROOT=Path(__file__).resolve().parent
BASE=Path(os.environ.get('CATMIO_SOURCE_ROOT',ROOT/'bot_completo'))
if not BASE.exists():BASE=Path('/home/user/catlog_current')
sys.path.insert(0,str(BASE));sys.path.insert(0,str(ROOT))
from catlog import vm_obfuscator as vm
from tests import test_vm_obfuscator as vt
ADAPTER=vt.ADAPTER
import streaming_experiment as lab

API='''local api={byte=string.byte,floor=math.floor,xor=bit32.bxor,freeze=table.freeze,char=string.char,concat=table.concat,create=buffer.create,write=buffer.writeu8,clear=buffer.fill,protected=pcall,float=buffer.readf64,kind=type};local function bad()error("invalid bytecode",0)end;'''


def open_call(raw,*,content=None,profile=None,encoded=None,seed=73,stride=111,adler=None,fnv=None,expected=None):
    expected=len(raw)if expected is None else expected
    content=len(raw)if content is None else content
    profile=vm.new_transport_profile(len(raw))if profile is None else profile
    encoded=vm.encode_custom_transport(vm.seal_vm_blob(raw,seed,stride),profile)if encoded is None else encoded
    return 'host:__cm_stream_open(api,'+vm.decimal_literal(encoded.encode())+','+vm.decimal_literal(profile)+f',{expected},{seed},{stride},{zlib.adler32(raw)&0xffffffff if adler is None else adler},{vm.fnv1a32(raw)if fnv is None else fnv},{content},bad)'


class StreamingLoaderTests(unittest.TestCase):
    def lua(self,code):
        with tempfile.TemporaryDirectory()as td:
            d=Path(td)/'driver.luau';d.write_text(code)
            result=subprocess.run([str(BASE/'lune'),'run',str(d)],capture_output=True,text=True,timeout=30)
        self.assertEqual(result.returncode,0,result.stdout+result.stderr)

    def direct(self,body):
        methods=lab.stream_method().replace('@CANONICAL@',vm.BASE85_ALPHABET.decode())
        self.lua(methods+';local host={__cm_stream_open=function(self,...) local read,str,num,close,a,z,h=__cm_stream_open(...);return {__cm_stream_read=read,__cm_stream_string=str,__cm_stream_number=num,__cm_stream_close=close},a,z,h end};'+API+body)

    def payload(self,source,tail,setup=''):
        if isinstance(source,str):source=source.encode()
        payload=lab.obfuscate_streaming(source)
        self.execute_payload(payload,tail,setup);return payload

    def execute_payload(self,payload,tail,setup=''):
        with tempfile.TemporaryDirectory()as td:
            p=Path(td)/'program.lua';p.write_bytes(payload)
            d=Path(td)/'driver.luau';d.write_text(ADAPTER.replace('local f=luau.load',setup+'local f=luau.load')+tail)
            result=subprocess.run([str(BASE/'lune'),'run',str(d),str(p)],capture_output=True,text=True,timeout=30)
        self.assertEqual(result.returncode,0,result.stdout+result.stderr)

    def test_scalar_vectors_all_partial_words_and_byte_values(self):
        rng=random.Random(716);body=''
        for n in [*range(18),255,256,257,4095,65537]:
            raw=rng.randbytes(n);body+='do local r='+open_call(raw)+';local expected='+vm.decimal_literal(raw)+';for i=1,#expected do assert(r.__cm_stream_read()==string.byte(expected,i))end;r.__cm_stream_close();end;'
        self.direct(body)

    def test_all_bytes_and_zero_max_word_vectors(self):
        body=''
        for raw in (bytes(range(256)),b'\0'*17,b'\xff'*17,struct.pack('<4I',0,1,2**31,2**32-1)):
            body+='do local r='+open_call(raw)+';assert(r.__cm_stream_string('+str(len(raw))+')=='+vm.decimal_literal(raw)+');r.__cm_stream_close();end;'
        self.direct(body)

    def test_no_envelope_buffer_allocation_on_verification_or_byte_reads(self):
        raw=bytes(range(256))*300
        self.direct('api.create=function()error("unexpected allocation")end;local r='+open_call(raw)+';for i=1,'+str(len(raw))+' do assert(r.__cm_stream_read()==(i-1)%256)end;r.__cm_stream_close();')

    def test_verifies_padding_beyond_useful_content(self):
        raw=b'\x07USEFUL'+bytes(range(256))*10
        self.direct('local r='+open_call(raw,content=7)+';assert(r.__cm_stream_string(7)=="\\007USEFUL");local ok=pcall(r.__cm_stream_read);assert(not ok);')
        self.direct('local ok=pcall(function()return '+open_call(raw,content=7,adler=0)+' end);assert(not ok);')

    def test_checksums_each_independently_reject(self):
        raw=b'\x07sample'+bytes(range(32))
        self.direct('for i=1,1 do local ok=pcall(function()return '+open_call(raw,adler=(zlib.adler32(raw)+1)&0xffffffff)+' end);assert(not ok);end;local ok=pcall(function()return '+open_call(raw,fnv=vm.fnv1a32(raw)^1)+' end);assert(not ok);')

    def test_invalid_profile_shapes_rejected(self):
        raw=b'abcd';p=vm.new_transport_profile(4);encoded=vm.encode_custom_transport(vm.seal_vm_blob(raw,73,111),p)
        profiles=(b'',p[:-1],p+b'x',bytes([p[1]])+p[1:],p[:85]+bytes([p[86]])+p[86:],b'.'+p[1:],p[:94]+struct.pack('<I',2)+p[98:])
        body=''
        for q in profiles:body+='do local ok=pcall(function()return '+open_call(raw,profile=q,encoded=encoded)+' end);assert(not ok)end;'
        self.direct(body)

    def test_invalid_lengths_seed_stride_and_content_rejected(self):
        raw=b'abcd';body=''
        for kwargs in ({'expected':-1},{'expected':2097153},{'expected':3},{'content':-1},{'content':5},{'seed':256},{'stride':2}):
            body+='do local ok=pcall(function()return '+open_call(raw,**kwargs)+' end);assert(not ok)end;'
        self.direct(body)

    def test_symbols_overflow_and_truncation_rejected(self):
        raw=b'abcd';p=vm.new_transport_profile(4)
        body=''
        for text in ('.'*5,chr(p[84])*5,'0000','000000'):
            body+='do local ok=pcall(function()return '+open_call(raw,profile=p,encoded=text)+' end);assert(not ok)end;'
        self.direct(body)

    def test_noncanonical_unused_bytes_rejected(self):
        p=vm.new_transport_profile(4);text=vm.encode_custom_transport(b'abc\x01',p);p=p[:102]+struct.pack('<I',3)
        self.direct('local ok=pcall(function()return '+open_call(b'abc',profile=p,encoded=text)+' end);assert(not ok);')

    def test_zero_length_string_eof_and_use_after_close(self):
        self.direct('local r='+open_call(b'')+';assert(r.__cm_stream_string(0)=="");r.__cm_stream_close();r.__cm_stream_close();assert(not pcall(r.__cm_stream_read));assert(not pcall(r.__cm_stream_string,0));')

    def test_read_overrun_closes_reader(self):
        self.direct('local r='+open_call(b'abc')+';assert(not pcall(r.__cm_stream_string,4));assert(not pcall(r.__cm_stream_read));')

    def test_invalid_read_size_rejected_before_allocation(self):
        raw=b'abc';body=''
        for expr in ('-1','0/0','math.huge','1.5','4294967295','"1"'):
            body+='do local r='+open_call(raw)+';assert(not pcall(r.__cm_stream_string,'+expr+'));end;'
        self.direct(body)

    def test_f64_no_native_buffer_or_float_primitives_used(self):
        raw=struct.pack('<d',7.25)
        self.direct('local function deny()error("native float or buffer observed")end;api.create=deny;api.write=deny;api.float=deny;api.clear=deny;local r='+open_call(raw)+';assert(r.__cm_stream_number()==7.25);r.__cm_stream_close();')

    def test_f64_bit_patterns_match_native_including_signed_zero_subnormal_nan(self):
        rng=random.Random(718)
        words=[(sign<<63)|(exponent<<52)|rng.getrandbits(52) for sign in (0,1) for exponent in range(2048)]
        words += [0,1,2**52-1,2**52,2**63,2**63+1,0x7fefffffffffffff,0x7ff0000000000000,0xfff0000000000000,0x7ff8000000000001]
        words += [rng.getrandbits(64) for _ in range(1000)]
        raw=b''.join(struct.pack('<Q',word) for word in words)
        self.direct('local r='+open_call(raw)+';local expected=buffer.fromstring('+vm.decimal_literal(raw)+');for i=0,'+str(len(words)-1)+' do local a=r.__cm_stream_number();local b=buffer.readf64(expected,i*8);if b~=b then assert(a~=a)else assert(a==b);if b==0 then assert(1/a==1/b)end end end;r.__cm_stream_close();')

    def test_reader_factory_returns_private_closures_not_host_table(self):
        self.assertNotIn('__cm_api.freeze({__cm_stream_read',lab.stream_method())
        self.assertIn('return __cm_read,__cm_string,__cm_number,__cm_close',lab.stream_method())
        template=lab.runtime_template();self.assertIn('local function __cm_stream_open',template);self.assertNotIn('__cm_host:__cm_stream_open',template)

    def test_runtime_arithmetic_nil_false_binary_utf8_and_closures(self):
        source='local n=2;local function g(x)n+=x;return n end;return g(3),g(4),nil,false,"\\000\\255--","mañana",7.25'
        self.payload(source,'local q=table.pack(f());assert(q.n==7 and q[1]==5 and q[2]==9 and q[3]==nil and q[4]==false and q[5]=="\\000\\255--" and q[6]=="mañana" and q[7]==7.25)')

    def test_runtime_recursion_loops_and_vararg_arity(self):
        self.payload('local function fact(n)if n==0 then return 1 end;return n*fact(n-1)end;local s=0;for i=1,10 do if i==4 then continue end;s+=i end;return fact(8),s,...','local q=table.pack(f(7,nil,false));assert(q.n==5 and q[1]==40320 and q[2]==51 and q[3]==7 and q[4]==nil and q[5]==false)')

    def test_runtime_yield_resume_and_returned_closure(self):
        self.payload('local n=3;return function()n+=1;coroutine.yield(n);return n+1 end','local g=f();local c=coroutine.create(g);local ok,a=coroutine.resume(c);assert(ok and a==4);local yes,b=coroutine.resume(c);assert(yes and b==5)')

    def test_runtime_program_not_exposed_for_buffer_alias_mutation(self):
        setup='local saved={};env.buffer=table.clone(buffer);env.buffer.fromstring=function(s)local b=buffer.fromstring(s);table.insert(saved,b);return b end;env.mutate=function()assert(#saved==0)end;'
        self.payload('mutate();return 7','assert(f()==7);assert(#saved==0)',setup)

    def test_runtime_no_buffer_create_above_eight_bytes(self):
        setup='env.buffer=table.clone(buffer);env.buffer.create=function(n)assert(n<=8,"envelope allocation");return buffer.create(n)end;'
        self.payload('local x=7.25;return x+2,"streamed"','local a,b=f();assert(a==9.25 and b=="streamed")',setup)

    def test_bad_checksum_prevents_native_user_callback(self):
        original=vm.seal_vm_blob
        def corrupt(raw,seed,stride):return original(raw[:-1]+bytes([raw[-1]^1]),seed,stride)
        with patch.object(vm,'seal_vm_blob',side_effect=corrupt):payload=lab.obfuscate_streaming(b'observe();return 7')
        setup='local observed=false;env.observe=function()observed=true end;'
        self.execute_payload(payload,'local ok,e=pcall(f);assert(not ok and tostring(e):find("invalid bytecode",1,true));assert(not observed)',setup)

    def test_truncated_inner_program_with_outer_checksum_recomputed_rejected(self):
        original=vm.pack_vm_manifest
        with patch.object(vm,'pack_vm_manifest',side_effect=lambda m:original(m)[:-1]):payload=lab.obfuscate_streaming(b'_G.bad=true;return 7')
        self.execute_payload(payload,'local ok,e=pcall(f);assert(not ok and tostring(e):find("invalid bytecode",1,true));assert(env._G.bad==nil)')

    def test_unused_strings_remain_lazy(self):
        setup='local seen={};env.table=table.clone(table);env.table.concat=function(t,...)local s=table.concat(t,...);table.insert(seen,s);return s end;'
        self.payload('if ... then return "UNUSED_STREAMING_716" end;return 7','assert(f(false)==7);for _,v in seen do assert(v~="UNUSED_STREAMING_716")end;',setup)

    def test_large_field_allowed_without_envelope_buffer(self):
        setup='env.buffer=table.clone(buffer);env.buffer.create=function(n)assert(n<=8);return buffer.create(n)end;'
        self.payload(b'return "'+b'x'*150000+b'"','assert(#f()==150000)',setup)

    def test_template_does_not_keep_old_envelope_or_mask_loader(self):
        code=lab.runtime_template();self.assertNotIn('__cm_blob',code);self.assertNotIn('__cm_memory_key',code);self.assertIn('__cm_stream_open',code)

    def test_compiler_globals_and_production_revision_not_changed(self):
        original=vm._RUNTIME;self.payload('return 7','assert(f()==7)');self.assertEqual(vm._RUNTIME,original);self.assertEqual(vm.ENGINE_REVISION,'7.15')


if __name__=='__main__':unittest.main()
