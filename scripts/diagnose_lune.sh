#!/bin/sh
# Bisect a silent lune crash on this host, one std library at a time.
#
#   sh scripts/diagnose_lune.sh
#
# Why this exists: `lune --version` works but `lune run <script>` dies
# with a signal (SIGTRAP/-5, SIGILL, ...) and no stderr. A Rust panic
# always prints, so a silent trap is native code hitting a brk/ud2 —
# and the only way to find which of lune's std libraries does it is to
# run each one in isolation. Each probe is a tiny script that exercises
# exactly one library; the first one that traps names the culprit, and
# the minimal repro script it prints narrows it to a single call.
#
# The probes are ordered so the cheap, common ones run first. Every
# probe script is left in .diagnose-lune/ for manual re-running with
# a debugger or `logcat` when one fails:
#
#   adb logcat -s crash 64  (or Termux's `logcat` if available)
#
# Each probe exits 0 (healthy), prints the signal death (suspicious), or
# the script error (an API bug in the probe itself, not a crash).
set -u

root="$(cd "$(dirname "$0")/.." && pwd)"
lune="${LUNE_BIN:-$root/.lune/bin/lune}"
out="$root/.diagnose-lune"
mkdir -p "$out"

say() { printf '%s\n' "$*"; }

if ! command -v "$lune" >/dev/null 2>&1; then
    say "lune not found at $lune (or LUNE_BIN set wrong); run scripts/install_termux.sh first"
    exit 1
fi

# The engine (4sp3ct.luau) requires exactly these libraries; everything
# else in lune's std is exercised through the ones it layers on.
# --script argument style keeps argv identical to the bot's runner:
# `lune run <file> <args...>`
run_probe() {
    name="$1"; script="$2"
    printf '%s\n' "$script" > "$out/$name.luau"
    # The exit status is the only honest classifier. In POSIX sh a child
    # killed by a signal n reports 128+n (dash may also print an
    # announcement line on its own stderr — that is not lune's stderr;
    # the native trap itself stays silent, which is what made the real
    # crash so cryptic). A Lua message with a normal exit is a probe bug,
    # not a crash.
    rc=0
    "$lune" run "$out/$name.luau" > "$out/$name.out" 2> "$out/$name.err" || rc=$?
    if [ "$rc" -eq 0 ]; then
        say "ok       $name"
    elif [ "$rc" -gt 128 ]; then
        sig=$((rc - 128))
        say "TRAP     $name — died with signal $sig (this is the culprit layer)"
    elif [ -s "$out/$name.err" ]; then
        say "ERROR    $name — script error (not a crash):"
        sed 's/^/           /' "$out/$name.err"
    else
        say "FAIL     $name — exit $rc with no stderr (see $out/$name.out)"
    fi
}

say "lune: $($lune --version)"
say "host: $(uname -m) / $(uname -r)"
say "bisecting lune's std libraries, one probe per library:"
say ""

run_probe stdio   'local s = require("@lune/stdio"); print("p")'
run_probe fs      'local fs = require("@lune/fs"); print(#fs.readDir("."), "p")'
run_probe serde   'local serde = require("@lune/serde"); print(#serde.decode("json", "{}"), "p")'
run_probe process 'local proc = require("@lune/process"); print(proc.args[1] ~= nil, "p")'
run_probe luau    'local Luau = require("@lune/luau"); local b = Luau.compile("return 1"); print(#b > 0, "p")'
run_probe net     'local net = require("@lune/net"); print(type(net.request) == "function", "p")'
run_probe task    'local task = require("@lune/task"); print(type(task.wait) == "function", "p")'
run_probe datetime 'local dt = require("@lune/datetime"); print(type(dt.now) == "function", "p")'
run_probe regex   'local re = require("@lune/regex"); print(re.new("a+"):isMatch("aa"), "p")'
run_probe roblox  'local roblox = require("@lune/roblox"); print(type(roblox) == "table", "p")'

# ---------------------------------------------------------------------------
# Phase 2: the real engine under the runner's exact conditions. Phase 1
# said the std libraries are healthy; whatever kills the preflight lives
# in one of the three things the probes did NOT do: compile+run the full
# 16k-line engine (Luau's native codegen is ON by default in `lune run`
# and emits brk traps on some aarch64 hosts), decode the real 6.8 MB
# apidump, or run under the runner's stripped environment (only PATH).
# The matrix below runs the engine once per condition pair, so one run
# names the culprit — and the last line always reports the answer.
# ---------------------------------------------------------------------------
say ""
say "phase 2: the real engine under the runner's exact conditions"
say ""

eng="$root/catlog/4sp3ct.luau"
apid="$root/catlog/core/io/apidump.json"
w2="$out/preflight-replica"
mkdir -p "$w2/core/io" "$w2/core/misc"
[ -f "$apid" ] && ln -sf "$apid" "$w2/core/io/apidump.json"
printf 'local p=Instance.new("Part"); p.Name="catlog_preflight"; print(p.Name)\n' > "$w2/check.lua"

# run_engine <label> <jit-mode> — jit-mode: on | off
run_engine() {
    label="$1"; jit="$2"
    jitenv=""
    if [ "$jit" = off ]; then jitenv="LUNE_LUAU_JIT=0"; fi
    # exactly what bot/runner.py builds: PATH plus the JIT decision, HOME
    # and everything else stripped (rust's directories crate resolves home
    # through HOME, and lune's startup touches that path).
    rc=0
    (cd "$w2" && env -i PATH="$PATH" $jitenv \
        "$lune" run "$eng" check.lua result.lua \
        > "$out/$label.out" 2> "$out/$label.err") || rc=$?
    if [ "$rc" -eq 0 ] && [ -f "$w2/result.lua" ] \
       && grep -q catlog_preflight "$w2/result.lua" 2>/dev/null; then
        say "ok       $label"
    elif [ "$rc" -gt 128 ]; then
        say "TRAP     $label — signal $((rc - 128))"
    elif [ -s "$out/$label.err" ]; then
        say "ERROR    $label — $(head -1 "$out/$label.err")"
    else
        say "FAIL     $label — exit $rc, no stderr"
    fi
    rm -f "$w2/result.lua"
}

# The differential matrix. jit-on is the preflight's own shape (what
# crashed); jit-off is the same run with the codegen disabled — the exact
# condition the fix puts in place. Comparing those two lines is the
# verdict on the JIT hypothesis.
run_engine "engine-jit-on"  on
run_engine "engine-jit-off" off

say ""
say "verdict:"
say "  - jit-on TRAPs and jit-off is ok -> the Luau native codegen traps"
say "    on this host; the LUNE_LUAU_JIT=0 the runner and preflight now"
say "    pass IS the fix (git pull and .l works)."
say "  - both TRAP -> not the codegen: paste this whole output back and"
say "    the next probe will bisect the engine itself (half the file at"
say "    a time)."
say "  - both ok -> the preflight crash was environmental (HOME etc.);"
say "    the runner and preflight now pass the same env, so it is fixed"
say "    either way — paste the output if .l still fails."

say ""
say "probe scripts and outputs were left in $out/"
