#!/bin/sh
# Build the Luau CLI tools on THIS machine and install them where the engine
# looks for them.
#
#   scripts/build_luau.sh
#
# Why a build and not a download: the official releases only ship x86-64
# (luau-ubuntu.zip is x86-64, windows is x86-64, macos is universal). On
# aarch64/arm64 - a Raspberry Pi, an ARM VPS, a Graviton box - there is nothing
# to download, and an x86-64 binary copied from elsewhere dies with
# "Exec format error". Building takes a few minutes and produces a binary that
# actually matches the CPU.
#
# Needs: git, cmake, make (or ninja) and a C++ compiler.
set -e

root="$(cd "$(dirname "$0")/.." && pwd)"
dest="$root/.luau-local"
work="${TMPDIR:-/tmp}/catlog-luau-build"
arch="$(uname -m)"
jobs="$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 2)"

say() { printf '%s\n' "$*"; }

for tool in git cmake; do
    command -v "$tool" >/dev/null 2>&1 || {
        say "missing $tool."
        say "  Debian/Ubuntu: sudo apt-get install -y build-essential cmake git"
        say "  Fedora:        sudo dnf install -y gcc-c++ make cmake git"
        say "  Alpine:        sudo apk add build-base cmake git"
        exit 1
    }
done
if ! command -v make >/dev/null 2>&1 && ! command -v ninja >/dev/null 2>&1; then
    say "missing make (or ninja)"; exit 1
fi
if ! command -v cc >/dev/null 2>&1 && ! command -v gcc >/dev/null 2>&1 \
   && ! command -v clang >/dev/null 2>&1 && ! command -v clang++ >/dev/null 2>&1; then
    say "missing a C++ compiler (g++ or clang++)"; exit 1
fi

say "building Luau for $arch into $dest"
rm -rf "$work"
git clone --depth 1 https://github.com/luau-lang/luau.git "$work"
cd "$work"

# -DLUAU_BUILD_TESTS=OFF keeps the build small and fast; the CLI targets are
# what we need (Luau.Repl.CLI = luau, Luau.Compile.CLI = luau-compile).
cmake -B build -DCMAKE_BUILD_TYPE=Release \
      -DLUAU_BUILD_TESTS=OFF -DLUAU_BUILD_WEB=OFF ${CMAKE_ARGS:-} >/dev/null
cmake --build build --target Luau.Repl.CLI Luau.Compile.CLI -j "$jobs"

mkdir -p "$dest"
found=0
for exe in luau luau-compile; do
    for candidate in "build/$exe" "build/CMakeFiles/$exe" "build/$(find build -name "$exe" -type f 2>/dev/null | head -1)"; do
        if [ -f "$candidate" ]; then
            cp "$candidate" "$dest/$exe"
            chmod +x "$dest/$exe"
            found=$((found + 1))
            break
        fi
    done
done
if [ "$found" -ne 2 ]; then
    say "the build finished but luau/luau-compile were not where expected."
    say "look in $work/build and copy them to $dest"
    exit 1
fi

cd "$root"
rm -rf "$work"
say ""
say "installed:"
"$dest/luau" --version 2>&1 | head -2 || true
say "  $dest/luau"
say "  $dest/luau-compile"
say ""
say "check: python3 run.py   (it now reports the engine as ready)"
