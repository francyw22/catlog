# Envlog output and failures

The CLI and bot use the Lune logger through `tools/run_lune_isolated.sh`. It
records supported operations from one execution, not original source or untaken
branches. The sandbox-like Linux restrictions are defense in depth, not a
security guarantee; use a separate disposable, locked-down container or VM.

Script errors, pending tasks, callback errors, resource limits, and incomplete
or invalid driver output are not reported as successful runs. Partial traces may
be returned with a failure status; an empty trace is not a successful dump.
Captured `loadstring` arguments are raw bytes and are not necessarily valid code.
The mock does not expose host filesystem or networking APIs; it is incomplete,
and host isolation remains essential.
