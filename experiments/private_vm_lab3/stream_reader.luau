local function __cm_stream_open(__cm_api,__cm_text,__cm_profile,__cm_expected,__cm_seed,__cm_stride,__cm_adler,__cm_fnv,__cm_content,__cm_bad)
 local __cm_nibbles={0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,1,0,3,2,5,4,7,6,9,8,11,10,13,12,15,14,2,3,0,1,6,7,4,5,10,11,8,9,14,15,12,13,3,2,1,0,7,6,5,4,11,10,9,8,15,14,13,12,4,5,6,7,0,1,2,3,12,13,14,15,8,9,10,11,5,4,7,6,1,0,3,2,13,12,15,14,9,8,11,10,6,7,4,5,2,3,0,1,14,15,12,13,10,11,8,9,7,6,5,4,3,2,1,0,15,14,13,12,11,10,9,8,8,9,10,11,12,13,14,15,0,1,2,3,4,5,6,7,9,8,11,10,13,12,15,14,1,0,3,2,5,4,7,6,10,11,8,9,14,15,12,13,2,3,0,1,6,7,4,5,11,10,9,8,15,14,13,12,3,2,1,0,7,6,5,4,12,13,14,15,8,9,10,11,4,5,6,7,0,1,2,3,13,12,15,14,9,8,11,10,5,4,7,6,1,0,3,2,14,15,12,13,10,11,8,9,6,7,4,5,2,3,0,1,15,14,13,12,11,10,9,8,7,6,5,4,3,2,1,0};
 local function __cm_xorbyte(__cm_a,__cm_b)
  return __cm_nibbles[(__cm_a%16)*16+(__cm_b%16)+1]+16*__cm_nibbles[(__cm_a//16)*16+(__cm_b//16)+1];
 end;
 local function __cm_xorword(__cm_a,__cm_b)
  local __cm_result=0;local __cm_scale=1;
  for __cm_i=1,8 do
   __cm_result+=__cm_nibbles[(__cm_a%16)*16+(__cm_b%16)+1]*__cm_scale;
   __cm_a=__cm_a//16;__cm_b=__cm_b//16;__cm_scale*=16;
  end;return __cm_result;
 end;
 local function __cm_integer(__cm_n,__cm_min,__cm_max)
  return __cm_api.kind(__cm_n)=="number" and __cm_n==__cm_api.floor(__cm_n) and __cm_n>=__cm_min and __cm_n<=__cm_max;
 end;
 if __cm_api.kind(__cm_text)~="string" or __cm_api.kind(__cm_profile)~="string" or #__cm_profile~=106 or not __cm_integer(__cm_expected,0,2097152) or not __cm_integer(__cm_content,0,__cm_expected) or not __cm_integer(__cm_seed,0,255) or not __cm_integer(__cm_stride,1,255) or __cm_stride%2~=1 or not __cm_integer(__cm_adler,0,4294967295) or not __cm_integer(__cm_fnv,0,4294967295) then __cm_bad() end;
 if #__cm_text~=__cm_api.floor((__cm_expected+3)/4)*5 then __cm_bad() end;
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
 if __cm_word(103)~=__cm_expected or not __cm_integer(__cm_multiplier,1,65535) or __cm_multiplier%2~=1 then __cm_bad() end;
 __cm_api.freeze(__cm_map);__cm_api.freeze(__cm_order);
 local __cm_active=true;
 local function __cm_cursor()
  local __cm_pos=0;local __cm_start=1;local __cm_feedback=__cm_initial;local __cm_previous=0;local __cm_group=0;local __cm_left=0;
  local function __cm_closecursor()
   __cm_pos=0;__cm_start=0;__cm_feedback=0;__cm_previous=0;__cm_group=0;__cm_left=0;
  end;
  local function __cm_next()
   if not __cm_active or __cm_pos>=__cm_expected then __cm_bad() end;
   if __cm_left==0 then
    local __cm_value=0;
    for __cm_i=1,5 do
     local __cm_digit=__cm_map[__cm_api.byte(__cm_text,__cm_start+__cm_order[__cm_i])];
     if __cm_digit==nil then __cm_bad() end;__cm_value=__cm_value*85+__cm_digit;
    end;
    if __cm_value>4294967295 then __cm_bad() end;
    __cm_group=__cm_xorword(__cm_value,__cm_feedback);
    __cm_feedback=(__cm_feedback*__cm_multiplier+__cm_value+__cm_add)%4294967296;
    __cm_left=4;__cm_start+=5;
   end;
   local __cm_cipher=__cm_group%256;__cm_group=__cm_api.floor(__cm_group/256);__cm_left-=1;
   local __cm_plain=__cm_xorbyte(__cm_xorbyte(__cm_cipher,(__cm_seed+__cm_pos*__cm_stride)%256),__cm_previous);
   __cm_previous=__cm_cipher;__cm_pos+=1;
   if __cm_pos==__cm_expected and (__cm_group~=0 or __cm_start~=#__cm_text+1) then __cm_bad() end;
   return __cm_plain;
  end;
  return __cm_next,__cm_closecursor;
 end;
 local __cm_check,__cm_closecheck=__cm_cursor();local __cm_aa=1;local __cm_zz=0;local __cm_hash=2166136261;
 for __cm_i=1,__cm_expected do
  local __cm_plain=__cm_check();__cm_aa=(__cm_aa+__cm_plain)%65521;__cm_zz=(__cm_zz+__cm_aa)%65521;
  __cm_hash=__cm_hash-__cm_hash%256+__cm_xorbyte(__cm_hash%256,__cm_plain);__cm_hash=(__cm_hash*403+(__cm_hash%256)*16777216)%4294967296;
 end;
 __cm_closecheck();__cm_check=nil;__cm_closecheck=nil;
 if __cm_zz*65536+__cm_aa~=__cm_adler or __cm_hash~=__cm_fnv then __cm_bad() end;
 local __cm_next,__cm_closecursor=__cm_cursor();local __cm_consumed=0;
 local function __cm_close()
  if __cm_active then __cm_closecursor();__cm_consumed=0;__cm_active=false;__cm_text=nil;__cm_profile=nil;__cm_map=nil;__cm_order=nil end;
 end;
 local function __cm_need(__cm_n)
  if not __cm_active or not __cm_integer(__cm_n,0,__cm_content) or __cm_consumed+__cm_n>__cm_content then __cm_close();__cm_bad() end;
 end;
 local function __cm_read()
  __cm_need(1);local __cm_value=__cm_next();__cm_consumed+=1;return __cm_value;
 end;
 local function __cm_string(__cm_n)
  __cm_need(__cm_n);if __cm_n==0 then return __cm_api.char() end;
  local __cm_parts={};
  for __cm_i=1,__cm_n do __cm_parts[__cm_i]=__cm_api.char(__cm_read()) end;
  return __cm_api.concat(__cm_parts);
 end;
 local function __cm_number()
  __cm_need(8);
  local __cm_b0=__cm_read();local __cm_b1=__cm_read();local __cm_b2=__cm_read();local __cm_b3=__cm_read();
  local __cm_b4=__cm_read();local __cm_b5=__cm_read();local __cm_b6=__cm_read();local __cm_b7=__cm_read();
  local __cm_sign=if __cm_b7>=128 then -1 else 1;
  local __cm_exponent=(__cm_b7%128)*16+__cm_b6//16;
  local __cm_fraction=__cm_b0+__cm_b1*256+__cm_b2*65536+__cm_b3*16777216+__cm_b4*4294967296+__cm_b5*1099511627776+(__cm_b6%16)*281474976710656;
  if __cm_exponent==2047 then
   if __cm_fraction==0 then return __cm_sign/0 end;return 0/0;
  elseif __cm_exponent==0 then return __cm_sign*(__cm_fraction*2^(-1074));
  end;
  return __cm_sign*((1+__cm_fraction/4503599627370496)*2^(__cm_exponent-1023));
 end;
 return __cm_read,__cm_string,__cm_number,__cm_close,__cm_aa,__cm_zz,__cm_hash;
end
