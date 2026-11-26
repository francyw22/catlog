"""Staging and fail-closed invocation of the kernel-isolated Luau worker."""
from pathlib import Path
import os
import shutil
import sys

ROOT = Path(__file__).resolve().parent.parent
LAUNCHER = ROOT / 'catlog' / 'sandbox_exec.py'


def stage(work: Path) -> None:
    """Copy only runtime code/data; never expose the checkout or sibling jobs."""
    files = ('main.luau', 'core/io/apidump.json', 'core/io/hash/init.luau',
             'core/io/datetime/init.luau', 'core/io/graphemes/init.luau',
             'core/io/graphemes/data.luau', 'core/io/random/init.luau',
             'core/io/stellar/init.luau')
    for name in files:
        destination = work / name
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ROOT / name, destination)
    (work / 'core' / 'misc').mkdir(parents=True, exist_ok=True)


def command(work: Path, runtime: Path, input_name: str, output_name: str) -> list[str]:
    # Fixed argument names, no shell and no input-controlled interpreter flags.
    return [sys.executable, str(LAUNCHER), str(work), str(runtime.resolve()), '--',
            'run', 'main.luau', input_name, output_name]


def environment(timeout: int, stellar: bool = False) -> dict[str, str]:
    # No inherited tokens, proxies, HOME, or user-controlled loader variables.
    env = {'PATH': '/usr/bin:/bin', 'LUNE_LUAU_JIT': '0',
           'CATMIO_ENGINE_TIMEOUT': str(max(1, min(timeout - 3, 600))),
           'CATLOG_SANDBOX_CPU': str(max(1, min(timeout + 2, 600)))}
    if stellar:
        env.update(CATMIO_STELLAR_POST='1', CATMIO_STELLAR_BROKER='1')
    return env


def read_regular(path: Path, limit: int = 20 * 1024 * 1024) -> bytes | None:
    """Do not follow a result symlink or read unlimited/non-regular files."""
    import stat
    try:
        fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
        try:
            st = os.fstat(fd)
            if not stat.S_ISREG(st.st_mode) or st.st_size > limit:
                return None
            with os.fdopen(fd, 'rb') as stream:
                fd = -1
                data = stream.read(limit + 1)
                return data if len(data) <= limit else None
        finally:
            if fd != -1: os.close(fd)
    except OSError:
        return None


def read_regular_at(root: Path, relative: str, limit: int) -> bytes | None:
    """Open every component without symlinks (including intermediate dirs)."""
    import stat
    parts = Path(relative).parts
    if not parts or any(p in ('', '.', '..') or p == '/' for p in parts):
        return None
    fds = []
    try:
        current = os.open(root, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW)
        fds.append(current)
        for part in parts[:-1]:
            current = os.open(part, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW, dir_fd=current)
            fds.append(current)
        fd = os.open(parts[-1], os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK, dir_fd=current)
        fds.append(fd)
        st = os.fstat(fd)
        if not stat.S_ISREG(st.st_mode) or st.st_size > limit: return None
        chunks = []
        total = 0
        while True:
            chunk = os.read(fd, min(65536, limit + 1 - total))
            if not chunk: break
            chunks.append(chunk); total += len(chunk)
            if total > limit: return None
        return b''.join(chunks)
    except OSError:
        return None
    finally:
        for fd in reversed(fds): os.close(fd)
