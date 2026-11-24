#!/data/data/com.termux/files/usr/bin/sh
# Start the Discord bot directly from Termux, using the explicitly installed
# third-party Android Lune build; do not use a stale Debian LUNE_BIN.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
PREFIX_=${PREFIX:-/data/data/com.termux/files/usr}
LUNE_BIN="$PREFIX_/bin/catlog-lune"
[ -x "$LUNE_BIN" ] || {
    echo 'Native Lune is missing. Run: sh scripts/install_termux_native.sh --accept-third-party-lune' >&2
    exit 1
}
export LUNE_BIN
export LUNE_LUAU_JIT=0
export LD_LIBRARY_PATH="$PREFIX_/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
cd "$ROOT"
exec python bot.py bot
