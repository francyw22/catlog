"""Fail-closed Linux isolation launcher for untrusted Luau jobs.

It is a defense in depth boundary, not a substitute for a dedicated hardened VM.
Only a private work directory and dynamic runtime libraries are readable; no
network sockets are available. The parent must remove secrets from the env.
"""
from __future__ import annotations
import ctypes
import errno
import os
import resource
import sys


def main():
    if sys.platform != 'linux' or len(sys.argv) < 5 or sys.argv[3] != '--':
        raise RuntimeError('secure Linux sandbox unavailable')
    work = os.path.realpath(sys.argv[1]); runtime = os.path.realpath(sys.argv[2])
    if os.path.realpath(os.getcwd()) != work or not os.path.isdir(work) or not os.path.isfile(runtime):
        raise RuntimeError('invalid sandbox paths')
    libc = ctypes.CDLL(None, use_errno=True)
    abi = libc.syscall(444, 0, 0, 1)
    if abi < 2:
        raise RuntimeError('Landlock ABI 2 or later required')
    handled = (1 << 14) - 1
    if abi >= 3: handled |= 1 << 14
    class Ruleset(ctypes.Structure):
        _fields_ = [('access', ctypes.c_uint64)]
    class PathRule(ctypes.Structure):
        _fields_ = [('allowed', ctypes.c_uint64), ('parent', ctypes.c_int32)]
    rule = Ruleset(handled)
    fd = libc.syscall(444, ctypes.byref(rule), ctypes.sizeof(rule), 0)
    if fd < 0: raise OSError(ctypes.get_errno(), 'Landlock ruleset')
    def allow(path, rights):
        if not os.path.exists(path): return
        p = os.open(path, os.O_PATH | os.O_CLOEXEC)
        try:
            r = PathRule(rights, p)
            if libc.syscall(445, fd, 1, ctypes.byref(r), 0) < 0:
                raise OSError(ctypes.get_errno(), 'Landlock path rule')
        finally: os.close(p)
    # Execute is allowed for the selected runtime only, not for workdir or
    # libraries. User input cannot execute a program it has written.
    read_file, read_dir, execute = 1 << 2, 1 << 3, 1 << 0
    allow(work, handled & ~execute)
    allow(runtime, read_file | execute)
    for path in ['/lib', '/lib64', '/usr/lib', '/usr/lib64']:
        allow(path, read_file | read_dir)
    # Dynamic ELF startup also requires executing the platform loader.
    for path in ['/lib64/ld-linux-x86-64.so.2', '/lib/ld-linux-aarch64.so.1',
                 '/lib/ld-linux.so.3']:
        allow(path, read_file | execute)
    for path in ['/etc/ld.so.cache', '/dev/null', '/dev/urandom']:
        allow(path, read_file)
    sec = ctypes.CDLL('libseccomp.so.2', use_errno=True)
    sec.seccomp_init.argtypes = [ctypes.c_uint32]; sec.seccomp_init.restype = ctypes.c_void_p
    sec.seccomp_syscall_resolve_name.argtypes = [ctypes.c_char_p]; sec.seccomp_syscall_resolve_name.restype = ctypes.c_int
    sec.seccomp_rule_add.argtypes = [ctypes.c_void_p, ctypes.c_uint32, ctypes.c_int, ctypes.c_uint]
    sec.seccomp_load.argtypes = [ctypes.c_void_p]
    ctx = sec.seccomp_init(0x7fff0000)
    if not ctx: raise RuntimeError('seccomp initialization failed')
    denied = ('socket','connect','bind','listen','accept','accept4',
              'ptrace','process_vm_readv','process_vm_writev','pidfd_getfd',
              'kill','tkill','tgkill','pidfd_send_signal','mount','umount2',
              'unshare','setns','bpf','perf_event_open','keyctl','add_key',
              'request_key','open_by_handle_at','name_to_handle_at','io_uring_setup',
              'userfaultfd','fork','vfork','truncate','ftruncate','setsid','setpgid',
              'prlimit64','setrlimit')
    for name in denied:
        nr = sec.seccomp_syscall_resolve_name(name.encode())
        if nr >= 0 and sec.seccomp_rule_add(ctx, 0x00050000 | errno.EPERM, nr, 0) != 0:
            raise RuntimeError('seccomp rule failed')
    # Threads are needed by Tokio; processes without CLONE_THREAD are not.
    class Cmp(ctypes.Structure):
        _fields_ = [('arg', ctypes.c_uint), ('op', ctypes.c_int),
                    ('datum_a', ctypes.c_uint64), ('datum_b', ctypes.c_uint64)]
    sec.seccomp_rule_add_array.argtypes = [ctypes.c_void_p, ctypes.c_uint32, ctypes.c_int,
                                           ctypes.c_uint, ctypes.POINTER(Cmp)]
    clone = sec.seccomp_syscall_resolve_name(b'clone')
    if clone >= 0:
        cmp = Cmp(0, 7, 0x10000, 0)  # masked equality, no CLONE_THREAD
        if sec.seccomp_rule_add_array(ctx, 0x00050000 | errno.EPERM, clone, 1, ctypes.byref(cmp)) != 0:
            raise RuntimeError('seccomp clone rule failed')
    clone3 = sec.seccomp_syscall_resolve_name(b'clone3')
    if clone3 >= 0 and sec.seccomp_rule_add(ctx, 0x00050000 | errno.ENOSYS, clone3, 0) != 0:
        raise RuntimeError('seccomp clone3 rule failed')
    cpu = max(1, min(int(os.environ.get('CATLOG_SANDBOX_CPU', '180')), 600))
    resource.setrlimit(resource.RLIMIT_CPU, (cpu, cpu))
    resource.setrlimit(resource.RLIMIT_FSIZE, (20 * 1024 * 1024, 20 * 1024 * 1024))
    resource.setrlimit(resource.RLIMIT_NOFILE, (128, 128))
    resource.setrlimit(resource.RLIMIT_AS, (4 * 1024**3, 4 * 1024**3))
    resource.setrlimit(resource.RLIMIT_NPROC, (64, 64))
    resource.setrlimit(resource.RLIMIT_CORE, (0, 0))
    if libc.prctl(38, 1, 0, 0, 0) != 0:
        raise OSError(ctypes.get_errno(), 'no_new_privs')
    if libc.syscall(446, fd, 0) != 0:
        raise OSError(ctypes.get_errno(), 'Landlock restrict')
    os.close(fd)
    if sec.seccomp_load(ctx) != 0: raise RuntimeError('seccomp load failed')
    os.execv(runtime, [runtime, *sys.argv[4:]])


if __name__ == '__main__':
    try: main()
    except Exception:
        print('SECURE SANDBOX UNAVAILABLE: execution refused', file=sys.stderr)
        sys.exit(189)
