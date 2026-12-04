"""Masked serialized storage reduces a specific dump surface, not host control."""
import re,unittest
from unittest.mock import patch
from catlog import vm_obfuscator as vm
from tests import test_vm_destructive_loader as dt


def storage_parameters(payload):
    match=re.search(rb'local function ([A-Za-z]{2,4})\(([A-Za-z]{2,4})\)return\(\2\*(\d+)\+(\d+)\)%256 end',payload)
    if not match:raise ValueError('storage key function not recognized')
    mul,seed=map(int,match.group(3,4))
    if mul%2!=1 or not 1<=mul<=255 or not 1<=seed<=255:raise ValueError('invalid storage parameters')
    return mul,seed


class MaskedLoaderTests(unittest.TestCase):
    def run_payload(self,payload,setup,tail):dt.DestructiveLoaderTests().run_payload(payload,setup,tail)

    def test_snapshot_has_masked_header_but_adapted_host_can_recover_it(self):
        payload=vm.obfuscate_vm(b'return 42');mul,seed=storage_parameters(payload)
        setup=f'''local snapshot=nil;
env.buffer.fill=function(b,offset,value,count)
 if snapshot==nil and #retained>0 and b==retained[1] then snapshot=buffer.tostring(b)end;
 return buffer.fill(b,offset,value,count)
end;env.observe=function()
 assert(snapshot~=nil and string.byte(snapshot,1)~=7);
 assert(bit32.bxor(string.byte(snapshot,1),{seed})==7);
 assert(allzero(retained[1]))
end;'''
        self.run_payload(payload,setup,'assert(f()==42);env.observe()')

    def test_serialized_envelope_never_passes_through_readstring(self):
        payload=vm.obfuscate_vm(b'return "NO_ENVELOPE_READSTRING_715",3.125')
        setup='''env.buffer.readstring=function(b,offset,count)
 if #retained>0 then assert(b~=retained[1],"envelope passed to readstring")end;
 return buffer.readstring(b,offset,count)
end;'''
        self.run_payload(payload,setup,'local a,b=f();assert(a=="NO_ENVELOPE_READSTRING_715" and b==3.125);assert(allzero(retained[1]))')

    def test_first_stored_byte_is_masked_before_native_write_observer(self):
        payload=vm.obfuscate_vm(b'return 37');_,seed=storage_parameters(payload)
        setup=f'''local first=nil;env.buffer.writeu8=function(b,offset,value)
 if #retained>0 and b==retained[1] and first==nil then assert(offset==0);first=value;assert(value==bit32.bxor(7,{seed}))end;
 return buffer.writeu8(b,offset,value)
end;env.observe=function()assert(first~=nil and first~=7)end;'''
        self.run_payload(payload,setup,'assert(f()==37);env.observe()')

    def test_number_scratch_buffers_are_eight_bytes_and_erased(self):
        payload=vm.obfuscate_vm(b'return 7.25,-3.5')
        setup='''local scratch={};local create=env.buffer.create;
env.buffer.create=function(n)local b=create(n);if n==8 then table.insert(scratch,b)end;return b end;
env.observe=function()assert(#scratch>=2);for _,b in scratch do assert(allzero(b))end end;'''
        self.run_payload(payload,setup,'local a,b=f();assert(a==7.25 and b==-3.5);env.observe()')

    def test_consumed_scalar_ranges_and_fields_are_still_zeroed(self):
        payload=vm.obfuscate_vm(b'return 7.25,"binary\\000\\255",true')
        setup='''local seen=0;local frontier=0;
env.buffer.fill=function(b,offset,value,count)
 if #retained>0 and b==retained[1] and offset==frontier then
  if frontier>0 then assert(buffer.readu8(b,frontier-1)==0)end;
  frontier+=count;seen+=1
 end;return buffer.fill(b,offset,value,count)
end;env.observe=function()assert(seen>20 and frontier>40)end;'''
        self.run_payload(payload,setup,'local a,b,c=f();assert(a==7.25 and b=="binary\\000\\255" and c==true);env.observe();assert(allzero(retained[1]))')

    def test_storage_parameters_vary_between_builds(self):
        profiles={storage_parameters(vm.obfuscate_vm(b'return 7'))for _ in range(12)}
        self.assertGreater(len(profiles),1)

    def test_byte_mask_roundtrip_all_values_and_position_boundaries(self):
        for mul,seed in ((1,1),(255,255),(127,83)):
            for pos in (0,1,255,256,65535,2097151):
                for value in range(256):
                    mask=(pos*mul+seed)%256;self.assertEqual((value^mask)^mask,value)

    def test_old_plaintext_snapshot_parser_fails_and_adapted_reader_succeeds(self):
        payload=vm.obfuscate_vm(b'return 37');mul,seed=storage_parameters(payload)
        setup=f'''local snapshot=nil;
env.buffer.fill=function(b,offset,value,count)
 if snapshot==nil and #retained>0 and b==retained[1] then snapshot=buffer.tostring(b)end;
 return buffer.fill(b,offset,value,count)
end;env.observe=function()
 assert(string.byte(snapshot,1)~=7);
 local prefix={{}};for i=1,6 do prefix[i]=bit32.bxor(string.byte(snapshot,i),((i-1)*{mul}+{seed})%256)end;
 assert(prefix[1]==7 and prefix[6]<=1)
end;'''
        self.run_payload(payload,setup,'assert(f()==37);env.observe()')


if __name__=='__main__':unittest.main()
