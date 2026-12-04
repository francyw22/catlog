"""Differential stack checks against native Lune/Luau, no network required."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT=Path(__file__).resolve().parents[1]
LUNE=Path(os.environ.get('CATLOG_TEST_LUNE', ROOT/'lune'))

SCRIPT = '''if not loadstring then loadstring = function(s, name) return require("@lune/luau").load(s, {debugName=name or "loadstring"}) end end
local function show(tag, thread)
 for i=0,10 do
  local s,l,n
  if thread then s,l,n=debug.info(thread,i,"sln") else s,l,n=debug.info(i,"sln") end
  local val = s and ((s=="[C]" and "C" or "Lua")..":"..tostring(n)..":"..tostring(l)) or "nil"
  print("DIFF|"..tag.."|"..i.."|"..val)
 end
end
local function a() show("direct") end
a()
local function b() show("pcall") end
pcall(b)
local function handler() show("xpcall") end
xpcall(function() error("fail") end, handler)
local suspended=coroutine.create(function() coroutine.yield() end)
coroutine.resume(suspended)
show("suspended",suspended)
local current=coroutine.create(function() show("current",coroutine.running()) end)
coroutine.resume(current)
local f=assert(loadstring([[return function()
 for i=0,8 do
  local s,l,n=debug.info(i,"sln")
  local val=s and ((s=="[C]" and "C" or "Lua")..":"..tostring(n)..":"..tostring(l)) or "nil"
  print("DIFF|dynamic|"..i.."|"..val)
 end
end]], "main"))()
local function d() f() end
pcall(d)
local function deep(n)
 if n == 0 then
  for _,level in ipairs({1,50,100,120,130,140}) do
   local src=debug.info(level,"s")
   print("DIFF|deep|"..level.."|"..(src and (src=="[C]" and "C" or "Lua") or "nil"))
  end
  return
 end
 deep(n-1)
end
deep(130)
local function values(...)
 local t=table.pack(...)
 local result={}
 for i=1,t.n do
  local v=t[i]
  if type(v)=="function" then v=(v==debug.info and "same-info" or "other-function") end
  table.insert(result,tostring(v))
 end
 return table.concat(result,"|")
end
for _,opt in ipairs({"s","n","l","f","a","sln","fa","asnl"}) do
 print("DIFF|zero|"..opt.."|"..values(debug.info(0,opt)))
end
'''

class DebugStackCompatibilityTests(unittest.TestCase):
 def test_native_stack_levels_threads_options_and_dynamic_chunk(self):
  with tempfile.TemporaryDirectory() as td:
   src,out=Path(td)/'case.luau',Path(td)/'result.lua'
   src.write_text(SCRIPT)
   env={**os.environ, 'CATLOG_HTTP':'off'}
   def execute(args):
    p=subprocess.run([str(LUNE),'run',*args],cwd=ROOT,env=env,capture_output=True,text=True,timeout=30)
    log=p.stdout+p.stderr
    self.assertEqual(p.returncode,0,log)
    self.assertNotIn('COROUTINE ERROR',log,log)
    return [line for line in log.splitlines() if line.startswith('DIFF|')]
   reference=execute([str(src)])
   actual=execute([str(ROOT/'main.luau'),str(src),str(out)])
   self.assertEqual(len(reference),78,reference)
   self.assertEqual(actual,reference)
