#!/data/data/com.termux/files/usr/bin/sh
# Install the Crock envlogger on a phone (Android + Termux).
#
#   sh scripts/install_mobile.sh        (from the repo root, in Termux)
#
# Why proot-distro: the repo's bundled `lune` and `lute` are x86_64, and the
# official aarch64 builds of both are glibc binaries — Termux is Bionic, so
# they can never run natively no matter what. Inside a proot Debian 12
# container they run exactly as released (same binaries, same versions,
# verified by sha256) without compiling anything and without rooting the
# phone. The exact same binaries were tested end to end before this script
# was written (a real dump of a probe script came out correct).
#
# How it stays simple: the container's rootfs is an ordinary directory on
# the phone ($PREFIX/var/lib/proot-distro/installed-rootfs/debian), so repo
# files and wrappers are written straight into it from Termux. Only what
# truly needs the container (apt, ARM binaries, the self-test) goes through
# `proot-distro login debian -- ...`, with the script carried as a file —
# nothing depends on stdin surviving the login.
#
# Steps: [1] Termux packages  [2] Debian 12 container  [3] Debian packages
#        [4] official aarch64 lune+lute, sha256-verified  [5] repo placed
#        [6] self-test inside the container  [7] `crock` command + smoke test
#
# Needs: Termux from F-Droid (the Play Store build is abandoned), ~2.5 GB
# free, wifi. Expect 15-25 min (downloads: ~90 MB Debian + ~25 MB binaries).
# Termux sessions die with the terminal app: run this inside tmux to survive.
set -e

DISTRO=debian
LUNE_URL="https://github.com/lune-org/lune/releases/download/v0.8.9/lune-0.8.9-linux-aarch64.zip"
LUTE_URL="https://github.com/luau-lang/lute/releases/download/v1.0.0/lute-linux-aarch64.zip"
# sha256 of the release ZIPs (what GitHub actually serves).
LUNE_ZIP_SHA="913b07e1c42b8f8fc9e11a1f9d8b07e903e97efcf42b109d60326e85f5cc3cb7"
LUTE_ZIP_SHA="78638a2013f38e365b31272b60853eb74dc0e0e425a71d806c4930ebd004b318"

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PREFIX_="${PREFIX:-/data/data/com.termux/files/usr}"
# proot-distro >= 5 keeps containers at containers/<name>/rootfs; older
# releases used installed-rootfs/<name>. Check both: guessing only the legacy
# path made the script try to re-install an existing container ("already
# exists", exit 1 under set -e) instead of reusing it.
PD_STATE="$PREFIX_/var/lib/proot-distro"
ROOTFS="$PD_STATE/containers/$DISTRO/rootfs"
LEGACY_ROOTFS="$PD_STATE/installed-rootfs/$DISTRO"

say() { printf '%s\n' "$*"; }
die() { printf '%s\n' "$*" >&2; exit 1; }
guest() { proot-distro login "$DISTRO" -- "$@"; }

[ -f "$REPO_ROOT/main.luau" ] || die "run this from the repo root: sh scripts/install_mobile.sh"
command -v pkg >/dev/null 2>&1 || die "this script is for Termux (Android); it found no pkg."

say "[1/7] Termux packages"
pkg install -y proot-distro tar diffutils || die "pkg install failed (network?)"
command -v tar >/dev/null 2>&1 || die "tar is missing: pkg install tar"

if [ -d "$ROOTFS" ] || [ -d "$LEGACY_ROOTFS" ]; then
    say "[2/7] Debian container already present — reusing it"
else
    say "[2/7] creating the Debian 12 container (downloads ~90 MB)"
    proot-distro install "$DISTRO"
    # The new layout (containers/<name>/rootfs) is created by current
    # releases; fall back to the legacy one for older proot-distro.
    [ -d "$ROOTFS" ] || ROOTFS="$LEGACY_ROOTFS"
fi
[ -d "$ROOTFS" ] || die "container rootfs not found under $PD_STATE
check 'proot-distro list' for where it actually landed"

say "[3/7] Debian packages (python3, node, glibc 2.36)"
guest sh -c '
set -e
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq --no-install-recommends \
    python3 python3-venv wget unzip ca-certificates curl diffutils >/dev/null
# Node 20 like the repo Dockerfile; Debian 12 node 18 is the fallback.
if curl -fsSL https://deb.nodesource.com/setup_20.x -o /tmp/ns.sh 2>/dev/null \
   && sh /tmp/ns.sh >/dev/null 2>&1 \
   && apt-get install -y -qq --no-install-recommends nodejs >/dev/null 2>&1; then
    echo "node $(node --version) (nodesource)"
else
    apt-get install -y -qq --no-install-recommends nodejs npm >/dev/null 2>&1 \
      && echo "node $(node --version) (debian)" \
      || echo "node not installed: only the Prometheus engine needs it, the envlogger does not"
fi'

say "[4/7] official aarch64 binaries, verified by sha256"
guest sh -c "
set -e
mkdir -p /opt/crock-bin /tmp/crock-dl
cd /tmp/crock-dl
wget -q '$LUNE_URL' -O lune-arm.zip
wget -q '$LUTE_URL' -O lute-arm.zip
printf '%s  lune-arm.zip\n%s  lute-arm.zip\n' '$LUNE_ZIP_SHA' '$LUTE_ZIP_SHA' > SHAS.txt
sha256sum -c SHAS.txt || { echo 'checksum mismatch: the download was corrupted, run the installer again' >&2; exit 1; }
unzip -o -q lune-arm.zip lune -d /opt/crock-bin
unzip -o -q lute-arm.zip lute -d /opt/crock-bin
chmod +x /opt/crock-bin/lune /opt/crock-bin/lute
/opt/crock-bin/lune --version
/opt/crock-bin/lute --version"

say "[5/7] placing the repo and the wrappers into the container"
# Straight into the rootfs directory — no login needed for plain file copies.
# The x86_64 binaries stay out: the aarch64 ones in /opt/crock-bin are used.
# Overlay updates instead of deleting the checkout: it may contain a user's
# bot configuration and data. Never copy a host .env over the guest's .env.
mkdir -p "$ROOTFS/opt/crock/catlog" "$ROOTFS/usr/local/bin" "$ROOTFS/tmp"
tar -C "$REPO_ROOT" --exclude=.git --exclude=lune --exclude=lute \
        --exclude='./.env' --exclude=bot_tmp --exclude=__pycache__ -cf - . \
  | tar -C "$ROOTFS/opt/crock/catlog" -xf -

cat > "$ROOTFS/usr/local/bin/crock" <<'EOF'
#!/bin/sh
# crock (container): dump a script with the envlogger, from anywhere.
#   crock script.lua [out.lua]     dump (envlog engine)
#   crock -p script.lua [out.lua]  force the Prometheus engine
set -e
cd /opt/crock/catlog
export LUNE_BIN=/opt/crock-bin/lune
export HOOKOP_BIN=/opt/crock-bin/lute
case "x$1" in
    x-p) shift; exec python3 router.py "$1" "${2:-out.lua}" --prom ;;
    *)   exec python3 router.py "$1" "${2:-out.lua}" --envlog ;;
esac
EOF
chmod +x "$ROOTFS/usr/local/bin/crock"
# New name; keep the old executable as a compatibility alias.
ln -sf crock "$ROOTFS/usr/local/bin/catmio"
# `lute` and `lune` as plain commands inside the container, pointing at the
# aarch64 binaries (the repo's x86_64 ones never enter the container).
ln -sf /opt/crock-bin/lute "$ROOTFS/usr/local/bin/lute"
ln -sf /opt/crock-bin/lune "$ROOTFS/usr/local/bin/lune"

cat > "$ROOTFS/tmp/crock-selftest.sh" <<'EOF'
set -e
cd /opt/crock/catlog
export LUNE_BIN=/opt/crock-bin/lune
printf 'local m = 11\nlocal function twice(n) return n * m end\nassert(twice(4) == 44)\nprint("catlog_mobile_probe")\n' > /tmp/probe.lua
# Inspect the engine log too: a coroutine failure may still return exit 0.
/opt/crock-bin/lune run main.luau /tmp/probe.lua /tmp/probe_out.lua > /tmp/probe_engine.log 2>&1
if grep -Eq 'COROUTINE ERROR|run status: script compilation failed|failed check error output' /tmp/probe_engine.log; then
    cat /tmp/probe_engine.log >&2
    echo "self-test failed: the engine reported an error" >&2
    exit 1
fi
grep -F 'print("catlog_mobile_probe")' /tmp/probe_out.lua >/dev/null \
  || { echo "self-test failed: expected trace marker is missing" >&2; exit 1; }
echo "self-test OK: engine ran the assertion and wrote an execution trace"

# Optional: the Discord bot, in a venv (Debian's pip is externally managed).
if [ -f requirements.txt ]; then
    python3 -m venv /opt/crock/venv \
      && /opt/crock/venv/bin/pip -q install -r requirements.txt \
      && echo "bot deps installed in /opt/crock/venv" \
      || echo "bot deps skipped (pip failed); the CLI envlogger still works"
fi
EOF

say "[6/7] self-test inside the container (a real dump)"
guest sh /tmp/crock-selftest.sh
rm -f "$ROOTFS/tmp/crock-selftest.sh"

say "[7/7] the catmio command on the Termux side + smoke test"
# bash for proper quoting of phone paths (Termux ships bash).
cat > "$PREFIX_/bin/crock" <<'EOF'
#!/data/data/com.termux/files/usr/bin/bash
# crock (Termux): dump a script without typing the container login.
#   crock script.lua [out.lua]       relative paths work (made absolute
#                                     against the CURRENT directory first)
#   crock -p script.lua out.lua       force the Prometheus engine
#   crock /sdcard/Download/x.lua out  phone storage paths work as-is
args=()
for a in "$@"; do
    case "$a" in
        -*|/*) args+=("$a") ;;
        *)     args+=("$PWD/$a") ;;
    esac
done
exec proot-distro login --bind "$HOME:$HOME" debian -- crock "${args[@]}"
EOF
chmod +x "$PREFIX_/bin/crock"
ln -sf crock "$PREFIX_/bin/catmio"

printf 'local k = 6\nlocal function add(n) return n + k end\nprint(add(7))\n' > "$HOME/.crock_probe.lua"
"$PREFIX_/bin/catmio" "$HOME/.crock_probe.lua" "$HOME/.crock_probe_out.lua"
grep -F 'print(13)' "$HOME/.crock_probe_out.lua" >/dev/null \
  || die "smoke test failed: expected trace output was missing"
rm -f "$HOME/.crock_probe.lua" "$HOME/.crock_probe_out.lua"
say "smoke test OK: catmio works straight from Termux"

say ""
say "done. from Termux, anywhere:"
say "    catmio script.lua out.lua"
say "    catmio /sdcard/Download/script.lua /sdcard/Download/out.lua"
say "    (run termux-setup-storage once if /sdcard paths are wanted)"
say "inside the container (proot-distro login debian):"
say "    catmio -p script.lua out.lua              Prometheus engine (needs node)"
say "    /opt/crock-bin/lute run file.luau         lute itself"
say "    cd /opt/crock/catlog && /opt/crock/venv/bin/python bot.py   the bot"
say "after git pull on the phone, re-run this installer: it refreshes the"
say "container copy and re-runs both tests (a few minutes, downloads cached)."
say "uninstall everything: proot-distro reset debian && rm \$PREFIX/bin/catmio \$PREFIX/bin/crock"
