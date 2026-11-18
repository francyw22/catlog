# Environment logger failures

If CatLog cannot extract a complete `ENVLOG-BEGIN` / `ENVLOG-END` trace, it
writes one valid Lua comment to the result instead of returning raw harness
output or a traceback:

```lua
-- [ERROR] Stopped due to: Environment logger did not return a complete trace.
```

The CLI status also identifies the logger failure. A missing or truncated
logger block is not reported as a successful script dump. The regression is in
`tests/test_envlog_error.py`.
