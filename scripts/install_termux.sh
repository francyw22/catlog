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
# vendored C). luau-compile has no official aarch64 release either, so the
# Luau CLI is built from source with the same patches build_luau.sh
# applies on any other host.
#
# Needs (from the Termux repos): git, cmake, ninja or make, clang, rust.
# Expect roughly 2-4 GB of disk for the builds and an hour or two on a
# phone, depending on CPU. Termux sessions die with the terminal app:
# run this inside tmux if you want it to survive the phone.
set -e

root="$(cd "$(dirname "$0")/.." && pwd)"

say() { printf '%s\n' "$*"; }

for tool in git cmake cargo rustc python3; do
    command -v "$tool" >/dev/null 2>&1 || { say "missing $tool (pkg install $tool)"; exit 1; }
done
if ! command -v make >/dev/null 2>&1 && ! command -v ninja >/dev/null 2>&1; then
    say "missing make or ninja (pkg install ninja)"; exit 1
fi
if ! command -v clang >/dev/null 2>&1 && ! command -v cc >/dev/null 2>&1; then
    say "missing a C compiler (pkg install clang)"; exit 1
fi

say "[1/3] building Lune 0.11.1 with cargo (this is the long part)"
cargo install --version 0.11.1 --locked --root "$root/.lune" lune
"$root/.lune/bin/lune" --version

say "[2/3] building the Luau CLI (luau, luau-compile, luau-ast)"
sh "$root/scripts/build_luau.sh"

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
