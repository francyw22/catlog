#!/data/data/com.termux/files/usr/bin/sh
# Experimental native Android ARM64 setup. Does not install or use Debian/proot.
# The pinned Lune binary is a THIRD-PARTY fork, not an official Lune release.
set -eu

if [ "${1:-}" != "--accept-third-party-lune" ]; then
    echo "This installer uses yanlvl99's third-party Lune 0.10.9 Android build."
    echo "Review https://github.com/yanlvl99/lune-custom-build before continuing."
    echo "To consent, run: sh scripts/install_termux_native.sh --accept-third-party-lune"
    exit 1
fi
ROOT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
PREFIX_=${PREFIX:-/data/data/com.termux/files/usr}
URL=https://github.com/yanlvl99/lune-custom-build/releases/download/v0.10.9/lune-android-aarch64.tar.gz
SHA=36b0e16ba19091ec0406b70251af660a85b20c4bbb957e0217c0bcbcf28b27c9
command -v pkg >/dev/null 2>&1 || { echo 'Run this in Termux on Android.' >&2; exit 1; }
[ "$(uname -m)" = aarch64 ] || { echo 'This build requires an ARM64 (aarch64) device.' >&2; exit 1; }
[ -f /system/bin/linker64 ] || { echo 'Android 64-bit linker is missing.' >&2; exit 1; }
if command -v getprop >/dev/null 2>&1; then
    sdk=$(getprop ro.build.version.sdk)
    case "$sdk" in ''|*[!0-9]*) ;; *)
        [ "$sdk" -ge 28 ] || { echo 'The selected Lune build requires Android 9 (API 28) or later.' >&2; exit 1; };;
    esac
fi

echo 'Installing Termux dependencies (Python, Node.js and Android runtime libraries)...'
pkg install -y python python-pip nodejs-lts clang libffi openssl libc++ zlib curl tar coreutils diffutils
cd "$ROOT"
python -m pip install -r requirements.txt
(cd v1sexy && npm ci --omit=dev --no-audit --no-fund)
(cd v1sexy && node -e 'import("luau-web").then(async m => { await m.LuauState.createAsync(); console.log("luau-web OK") }).catch(e => { console.error(e); process.exit(1) })')

tmp=$(mktemp -d "${TMPDIR:-$PREFIX_/tmp}/catlog-native.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT HUP INT TERM
curl -fL --retry 2 "$URL" -o "$tmp/lune.tar.gz"
printf '%s  %s\n' "$SHA" "$tmp/lune.tar.gz" | sha256sum -c -
# Extract the one expected path only, not arbitrary archive paths.
tar -xzf "$tmp/lune.tar.gz" -C "$tmp" lune
chmod 700 "$tmp/lune"
export LD_LIBRARY_PATH="$PREFIX_/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export LUNE_LUAU_JIT=0
"$tmp/lune" --version
printf 'assert(11 * 4 == 44)\nprint("catlog_native_probe")\n' > "$tmp/probe.lua"
"$tmp/lune" run "$ROOT/main.luau" "$tmp/probe.lua" "$tmp/out.lua" > "$tmp/probe.log" 2>&1 || {
    cat "$tmp/probe.log" >&2; echo 'Lune engine smoke test failed.' >&2; exit 1;
}
if grep -Eq 'COROUTINE ERROR|run status: script compilation failed|failed check error output' "$tmp/probe.log"; then
    cat "$tmp/probe.log" >&2; echo 'Lune engine smoke test failed.' >&2; exit 1
fi
grep -F 'print("catlog_native_probe")' "$tmp/out.lua" >/dev/null || { echo 'Expected trace marker missing during smoke test.' >&2; exit 1; }
mkdir -p "$PREFIX_/bin"
mv "$tmp/lune" "$PREFIX_/bin/catlog-lune"
chmod 700 "$PREFIX_/bin/catlog-lune"
echo ''
echo 'Native Lune engine smoke test passed on this device.'
echo 'To start the Discord bot directly in Termux:'
echo '  sh scripts/start_termux_bot.sh'
echo 'Configure DISCORD_TOKEN and CHANNEL_ID in .env first. No Debian/proot is used.'
