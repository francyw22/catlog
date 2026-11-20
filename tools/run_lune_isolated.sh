#!/usr/bin/env bash
# Defense in depth for experiments, NOT a security guarantee. Requires Linux
# unprivileged user, PID, network and mount namespaces. Never mount credentials.
set -euo pipefail
if [[ $# -lt 1 || ! -f "$1" ]]; then
    echo "usage: $0 path/to/sample.lua [driver options]" >&2
    exit 2
fi
repo=$(cd "$(dirname "$0")/.." && pwd)
sample=$(realpath "$1")
shift
# Pass each option as a distinct argument; never interpolate it as shell code.
# The Lune driver validates supported keys and values.
for option in "$@"; do
    [[ "$option" == --*=* ]] || { echo "Invalid driver option" >&2; exit 2; }
done
lune="$repo/.lune/bin/lune"
[[ -x "$lune" ]] || { echo "Missing .lune/bin/lune" >&2; exit 2; }
root=$(mktemp -d /tmp/catlog-lune.XXXXXXXX)
trap 'rmdir "$root"' EXIT
# The filesystem mounts vanish with the private mount namespace. Environment
# variables, the original cwd and user home are not carried into the chroot.
env -i PATH=/usr/bin:/bin ROOT="$root" REPO="$repo" SAMPLE="$sample" \
    unshare --user --map-root-user --mount --net --pid --fork /bin/bash -c '
set -euo pipefail
mount --make-rprivate /
mount -t tmpfs -o size=64m,nosuid,nodev tmpfs "$ROOT"
mkdir -p "$ROOT"/{bin,work,lib,lib64,tmp,proc}
touch "$ROOT/bin/lune"
mount --bind "$REPO/.lune/bin/lune" "$ROOT/bin/lune"
mount -o remount,bind,ro "$ROOT/bin/lune"
mount --bind "$REPO/lune_envlogger" "$ROOT/work"
mount -o remount,bind,ro "$ROOT/work"
mount --bind /lib "$ROOT/lib"
mount -o remount,bind,ro "$ROOT/lib"
mount --bind /lib64 "$ROOT/lib64"
mount -o remount,bind,ro "$ROOT/lib64"
mount -t proc -o nosuid,nodev,noexec proc "$ROOT/proc"
cp "$SAMPLE" "$ROOT/input.lua"
cd "$ROOT"
exec /usr/bin/prlimit --as=1073741824 --cpu=30 --fsize=20971520 -- \
    /usr/bin/timeout 40 /usr/sbin/chroot "$ROOT" /bin/lune run /work/run.luau /input.lua "$@"
' -- "$@"
