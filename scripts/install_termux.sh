#!/bin/sh
# Install the CatLog runtime natively on Termux (Android, Bionic libc).
#
#   scripts/install_termux.sh
#
# Why this exists: the official Lune release for linux-aarch64 is a glibc
# binary (interpreter /lib/ld-linux-aarch64.so.1), and Termux is Bionic —
# downloading that zip gives "not found" or "Exec format error" no matter
# what. The only way to run Lune here is to compile it, and Lune 0.11.1
# is buildable on Termux because its TLS stack is rustls (no OpenSSL, no
# vendored C).
#
# Three Termux quirks break this build; all are handled
# here BEFORE the hour-long compile, not after it:
#
# 1. rustc links with -nodefaultlibs and never adds compiler-rt, so the
#    Luau JIT's __clear_cache is undefined. The archive lives in the
#    libcompiler-rt package, which clang does not depend on. This script
#    installs it and routes the link through a small cc wrapper that
#    appends the archive. The wrapper shadows cc through PATH only —
#    deliberately not RUSTFLAGS or the linker env, which would change
#    cargo's fingerprints and force a full recompile.
# 2. The Luau C++ compiled during the build references
#    std::__ndk1::__hash_memory, which an older libc++_shared.so does
#    not export (Termux installs clang and libc++ independently). The
#    script upgrades libc++ when the installed one lacks the symbol.
#
# A third quirk kills the build even earlier — before any crate of Lune
# compiles — and is checked first, because it looks like a Lune bug and
# is not: an interrupted `pkg upgrade` leaves rustc and the
# rust-std-aarch64-linux-android rlibs on different versions. Every
# build script and proc-macro then dies with "crate `std` required to
# be available in rlib format, but was not found in this form"
# (termux-packages#30426). The rlibs live in the rust-std-* package,
# NOT in rust, and carry no version in their filenames — so the check
# below is behavioral: rustc must compile `fn main() {}` before we
# spend an hour building. A mismatch is fixed with `pkg upgrade`.
#
# A failed previous run is not wasted: cargo's build dir (left under
# $TMPDIR/cargo-install*) is reused, so retrying after a fix relinks in
# minutes instead of recompiling for an hour or two.
#
# Needs (from the Termux repos): git, cmake, ninja or make, clang, rust.
# Expect a few GB of disk. Termux sessions die with the terminal app:
# run this inside tmux if you want it to survive the phone.
set -e

root="$(cd "$(dirname "$0")/.." && pwd)"
prefix="${PREFIX:-/data/data/com.termux/files/usr}"
tmp="${TMPDIR:-$prefix/tmp}"

say() { printf '%s\n' "$*"; }

for tool in git cmake cargo rustc python3; do
    command -v "$tool" >/dev/null 2>&1 || { say "missing $tool (pkg install $tool)"; exit 1; }
done

# --- fix 0: the toolchain must be able to compile at all ------------------
# Checks BEFORE compiling: an interrupted `pkg upgrade` desyncs rustc from
# the rust-std-aarch64-linux-android rlibs, and every build script and
# proc-macro then dies with "crate `std` required to be available in rlib
# format" — seconds in, before any Lune code compiles (termux-packages
# #30426). The rlibs live in the rust-std-* package, NOT in rust, and
# they are named libstd-<hash>.rlib with no version in the filename, so
# neither `dpkg -L rust` nor comparing rlib names can detect the desync.
# The only reliable probe is behavioral: have rustc compile `fn main(){}`.
# A build script links std exactly like this does, so the probe failing
# means the build dies in its first seconds; the probe passing means the
# toolchain gets past the point where a desynced one fails.
probe="$tmp/catlog-rust-probe"
mkdir -p "$probe"
printf 'fn main() {}\n' > "$probe/probe.rs"
if ! rustc -o "$probe/probe" "$probe/probe.rs" >/dev/null 2>&1; then
    say "your rust toolchain cannot compile even 'fn main() {}' — this is"
    say "not a Lune problem. The error from rustc was:"
    rustc -o "$probe/probe" "$probe/probe.rs" 2>&1 | sed 's/^/    /'
    say ""
    say "on Termux, an interrupted pkg upgrade leaves rustc and the"
    say "rust-std-$(uname -m)-linux-android rlibs on different versions, so"
    say "every build script dies with:"
    say "    crate 'std' required to be available in rlib format"
    say "the rlibs are in the rust-std-* package, not in rust — do not"
    say "expect 'dpkg -L rust' to list them."
    say "fix:  pkg upgrade && pkg install rust-std-$(uname -m)-linux-android"
    say "then re-run this script; the crates already compiled are reused."
    exit 1
fi
rm -rf "$probe"
if ! command -v make >/dev/null 2>&1 && ! command -v ninja >/dev/null 2>&1; then
    say "missing make or ninja (pkg install ninja)"; exit 1
fi
if ! command -v clang >/dev/null 2>&1 && ! command -v cc >/dev/null 2>&1; then
    say "missing a C compiler (pkg install clang)"; exit 1
fi

# --- fix 1: compiler-rt builtins (__clear_cache for the Luau JIT) ------
clang_major="$(clang --version 2>/dev/null | sed -n '1s/.*version \([0-9][0-9]*\).*/\1/p')"
builtins=""
for cand in "$prefix/lib/clang/$clang_major/lib/linux/libclang_rt.builtins-aarch64-android.a" \
            "$prefix"/lib/clang/*/lib/linux/libclang_rt.builtins-aarch64-android.a; do
    [ -f "$cand" ] && { builtins="$cand"; break; }
done
if [ -z "$builtins" ]; then
    say "installing libcompiler-rt (clang does not depend on it; rustc needs its builtins)"
    pkg install -y libcompiler-rt
    for cand in "$prefix/lib/clang/$clang_major/lib/linux/libclang_rt.builtins-aarch64-android.a" \
                "$prefix"/lib/clang/*/lib/linux/libclang_rt.builtins-aarch64-android.a; do
        [ -f "$cand" ] && { builtins="$cand"; break; }
    done
fi
[ -n "$builtins" ] || { say "libcompiler-rt is still missing; run: pkg install libcompiler-rt"; exit 1; }

# --- fix 2: a libc++ as new as the clang headers (__hash_memory) --------
# The grep targets the exact mangled fragment of std::__ndk1::__hash_memory
# (what the linker resolves); a looser pattern would also match the
# std::__1:: spelling of an older, equally unusable build.
libcxx="$prefix/lib/libc++_shared.so"
need_libcxx_upgrade() { [ -f "$libcxx" ] && ! grep -aq "__ndk113__hash_memory" "$libcxx"; }
if need_libcxx_upgrade; then
    say "your libc++_shared.so is older than your clang headers; upgrading libc++"
    pkg install -y libc++
fi
if need_libcxx_upgrade; then
    say "libc++ still lacks the symbol Luau needs; run:  pkg upgrade"
    exit 1
fi

# --- reuse the artifacts of a failed run instead of recompiling ---------
reuse=""
for d in $(ls -dt "$tmp"/cargo-install* 2>/dev/null); do
    [ -d "$d/release" ] && { reuse="$d"; break; }
done
builddir="${reuse:-$tmp/catlog-lune-build}"

# --- cc wrapper: appends the builtins archive and a Termux rpath --------
# Shadowing cc through PATH leaves cargo's fingerprints untouched, so a
# retry after a link failure reuses the compiled crates and only relinks.
# The rpath lets the finished binary find libc++_shared.so at runtime even
# with the stripped environment the engine spawns it with. Compile-only
# invocations (build scripts use `cc -c`) pass through untouched: extra
# link flags there would only warn and pollute build-script output.
wrapdir="$root/.lune/cc-wrap"
mkdir -p "$wrapdir"
realcc="$(command -v cc)"
printf '#!/system/bin/sh\nfor a in "$@"; do [ "$a" = "-c" ] && exec "%s" "$@"; done\nexec "%s" "$@" -Wl,-rpath,"%s/lib" "%s"\n' \
    "$realcc" "$realcc" "$prefix" "$builtins" > "$wrapdir/cc"
chmod +x "$wrapdir/cc"

say "[1/3] building Lune 0.11.1 with cargo (the long part on a cold cache)"
if [ -n "$reuse" ]; then
    say "      reusing the crates built by the failed run: $reuse"
    say "      (only the final link is redone — minutes, not hours)"
fi
# --target-dir (all cargo versions) relocates the build cache; the cargo
# 1.100 build-dir/target-dir split makes mixing CARGO_BUILD_BUILD_DIR with
# CARGO_TARGET_DIR on the same path fragile, so the flag is what we use.
PATH="$wrapdir:$PATH" \
CARGO_TARGET_DIR="$builddir" \
    cargo install --force --version 0.11.1 --locked --root "$root/.lune" \
    --target-dir "$builddir" lune
"$root/.lune/bin/lune" --version

case "$builddir" in
    "$tmp"/cargo-install*|"$tmp"/catlog-lune-build)
        rm -rf "$builddir" && say "cleaned the cargo build dir (a few GB back)" ;;
esac

say "[2/3] building the Luau CLI (luau, luau-compile, luau-ast)"
if ! sh "$root/scripts/build_luau.sh"; then
    say ""
    say "WARNING: the Luau CLI build failed — but .l still works without it."
    say "         The engine treats those tools as optional (it skips its"
    say "         output double-check when they are absent). Retry later with:"
    say "         sh $root/scripts/build_luau.sh"
fi

say "[3/3] checking the engine the way run.py does"
cd "$root"
python3 - <<'PY'
import sys
sys.path.insert(0, 'catlog')
import lune_setup
issues = lune_setup.problems()
print('engine ready' if not issues else 'engine not ready:\n  - ' + '\n  - '.join(issues))
PY

say ""
say "done. start the bot with:  python3 run.py"
