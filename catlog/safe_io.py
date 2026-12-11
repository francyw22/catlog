"""Bounded regular-file reads without following a final symlink or a FIFO."""
import os
import stat


def read_regular(path, maximum):
    if not isinstance(maximum, int) or maximum < 0:
        raise ValueError('invalid byte budget')
    flags = os.O_RDONLY | getattr(os, 'O_NOFOLLOW', 0) | getattr(os, 'O_NONBLOCK', 0)
    # Platforms without O_NOFOLLOW still refuse visible symlinks. This fallback
    # is not an atomic symlink guarantee; Linux hosting uses O_NOFOLLOW.
    if not hasattr(os, 'O_NOFOLLOW') and os.path.islink(path):
        return None
    try:
        fd = os.open(path, flags)
    except FileNotFoundError:
        return b''
    except OSError:
        return None
    try:
        info = os.fstat(fd)
        if not stat.S_ISREG(info.st_mode) or info.st_size > maximum:
            return None
        with os.fdopen(fd, 'rb', closefd=False) as stream:
            value = stream.read(maximum + 1)
        return value if len(value) <= maximum else None
    except OSError:
        return None
    finally:
        os.close(fd)
