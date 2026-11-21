# CatLog dynamic envlog

CatLog and the bot execute input through the independent Lune logger. The trace
contains supported operations observed during one execution, not original source,
untaken branches or code that never ran.

## Runtime path

1. `catlog/deob.py` and `catlog/engine.py` invoke `catlog/lune_engine.py`.
2. `catlog/lune_engine.py` spawns Lune directly (exec, never a shell) with a
   reduced environment, the job's private working directory, hard resource
   limits and a wall-clock timeout.
3. `lune_envlogger/run.luau` runs the independent partial Roblox/executor mock and
   returns hex-encoded events, captured loadstring arguments and run status.
4. The Python bridge formats observed events and reports incomplete executions.
   The bot uses the same CLI and applies its comment-cleaning step before delivery.

The limits and the mock are defense in depth, not a validated security sandbox.
Use a separate locked-down disposable container or VM for untrusted inputs. The
mock does not implement Roblox or executor APIs completely. Some traces may be
incomplete or may not compile; a successful execution does not guarantee source
recovery.
`--recover` captures only observed loadstring arguments, as raw bytes, not
arbitrary dynamically constructed strings. No payload is claimed to be original
source. The logger does not fetch HTTP requests made by the script.
