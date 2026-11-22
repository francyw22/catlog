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

say ""
say "if any probe printed TRAP: that library is the layer dying on this host."
say "re-run it directly for a closer look:"
say "    $lune run $out/<name>.luau"
say "probe scripts and outputs were left in $out/"
