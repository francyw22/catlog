"""The three documented Workspace access paths denote the same service."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT=Path(__file__).resolve().parents[1]
LUNE=Path(os.environ.get('CATLOG_TEST_LUNE', ROOT/'lune'))

class ServiceIdentityTests(unittest.TestCase):
 def test_workspace_service_and_child_identity(self):
  script='''local by_service=game:GetService("Workspace")
assert(rawequal(by_service,workspace))
assert(rawequal(game.Workspace,workspace))
assert(rawequal(game:FindFirstChild("Workspace"),workspace))
assert(rawequal(game:GetService("Workspace"),workspace))
assert(rawequal(by_service.Parent,game))
local part=Instance.new("Part")
part.Name="IdentityTest"
part.Parent=by_service
assert(rawequal(workspace:FindFirstChild("IdentityTest"),part))
part:Destroy()
print("WORKSPACE_IDENTITY_OK")'''
  with tempfile.TemporaryDirectory() as td:
   src,out=Path(td)/'input.luau',Path(td)/'out.lua'
   src.write_text(script)
   p=subprocess.run([str(LUNE),'run',str(ROOT/'main.luau'),str(src),str(out)],cwd=ROOT,
     env={**os.environ,'CATLOG_HTTP':'off'},capture_output=True,text=True,timeout=30)
   log=p.stdout+p.stderr
   self.assertEqual(p.returncode,0,log)
   self.assertNotIn('COROUTINE ERROR',log,log)
   self.assertIn('WORKSPACE_IDENTITY_OK',log)
   self.assertIn('game:GetService("Workspace")',out.read_text())
