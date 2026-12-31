"""Best-effort Linux isolation for untrusted probes; not a complete sandbox."""
import os,sys,ctypes,errno,shutil,tempfile,resource,subprocess,signal
from pathlib import Path
lib=ctypes.CDLL(None,use_errno=True); abi=lib.syscall(444,0,0,1)
if abi < 1: raise RuntimeError('Landlock unsupported')
rights=(1<<13)-1
if abi>=2: rights|=1<<13
if abi>=3: rights|=1<<14
class Ruleset(ctypes.Structure): _fields_=[('access',ctypes.c_uint64)]
class PathRule(ctypes.Structure): _fields_=[('allowed',ctypes.c_uint64),('parent',ctypes.c_int32)]
work=Path(tempfile.mkdtemp(prefix='catmio-isolated-'));root=Path(__file__).resolve().parents[1]
shutil.copy(Path(os.environ.get('CATMIO_RESTRICTED_LUNE',str(root/'lune'))),work/'lune');shutil.copytree(root/'engine',work/'engine');shutil.copytree(root/'core',work/'core');(work/'core/misc').mkdir(exist_ok=True)
shutil.copy(sys.argv[1],work/'input.lua')
def restrict():
 resource.setrlimit(resource.RLIMIT_AS,(4*1024**3,)*2);resource.setrlimit(resource.RLIMIT_FSIZE,(30*1024**2,)*2);resource.setrlimit(resource.RLIMIT_CPU,(45,45));os.setsid()
 r=Ruleset(rights);fd=lib.syscall(444,ctypes.byref(r),ctypes.sizeof(r),0)
 if fd<0:os._exit(190)
 def allow(path,access):
  try:p=os.open(path,os.O_PATH|os.O_CLOEXEC)
  except FileNotFoundError:return
  rule=PathRule(access,p)
  if lib.syscall(445,fd,1,ctypes.byref(rule),0)<0:os._exit(191)
  os.close(p)
 read=(1<<0)|(1<<2)|(1<<3);allow(str(work),rights)
 for p in ['/usr','/lib','/lib64','/bin']:allow(p,read)
 for p in ['/etc/ld.so.cache','/dev/null','/dev/urandom']:allow(p,1<<2)
 if lib.prctl(38,1,0,0,0)!=0 or lib.syscall(446,fd,0)!=0:os._exit(192)
 os.close(fd)
 sec=ctypes.CDLL('libseccomp.so.2');sec.seccomp_init.argtypes=[ctypes.c_uint32];sec.seccomp_init.restype=ctypes.c_void_p;sec.seccomp_syscall_resolve_name.argtypes=[ctypes.c_char_p];sec.seccomp_rule_add.argtypes=[ctypes.c_void_p,ctypes.c_uint32,ctypes.c_int,ctypes.c_uint];sec.seccomp_load.argtypes=[ctypes.c_void_p]
 ctx=sec.seccomp_init(0x7fff0000)
 for name in [b'socket',b'connect',b'bind',b'listen',b'accept',b'accept4',b'ptrace']:
  n=sec.seccomp_syscall_resolve_name(name)
  if n>=0 and sec.seccomp_rule_add(ctx,0x00050000|errno.EPERM,n,0)!=0:os._exit(193)
 if sec.seccomp_load(ctx)!=0:os._exit(194)
env={'PATH':'/usr/bin:/bin','LUNE_LUAU_JIT':'0','CATMIO_ENGINE_TIMEOUT':'35'}
p=subprocess.Popen([str(work/'lune'),'run','engine/main.luau','input.lua','output.lua'],cwd=work,env=env,preexec_fn=restrict,stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
try:out,_=p.communicate(timeout=50)
except subprocess.TimeoutExpired:
 os.killpg(p.pid,signal.SIGKILL);out,_=p.communicate();print('TIMEOUT')
Path(sys.argv[2]+'.log').write_bytes(out)
if (work/'output.lua').is_file():shutil.copyfile(work/'output.lua',sys.argv[2]+'.lua')
print('ABI',abi,'exit',p.returncode,'logbytes',len(out),'output', (work/'output.lua').stat().st_size if (work/'output.lua').exists() else 0)
print(out.decode(errors='replace')[-3000:]);shutil.rmtree(work)
