#!/usr/bin/env bash
# Defense in depth for experiments, NOT a security guarantee. Never mount credentials.
#
# Isolation policy — always use the most protective mode this kernel allows:
#   1. Full isolation (tried first): unprivileged user/mount/network/PID
#      namespaces, a tmpfs chroot with read-only binds, rlimits, hard timeout.
#   2. Reduced safety (automatic fallback): when the kernel itself refuses the
#      namespaces or mounts (UserLAnd/PRoot, some containers), retry once with
#      rlimits, a hard timeout, a clean environment and a private work
#      directory — but no namespaces, chroot or private filesystem. Every such
#      run prints CATLOG_UNISOLATED_FALLBACK on stderr.
# The fallback only triggers when the kernel refused the setup itself, never
# after the sample already started: the setup writes an ISOLATION_READY marker
# (a file outside the chroot, unreachable from inside it) right before the
# sample runs, and the parent only falls back when that marker is absent.
# CATLOG_STRICT_ISOLATION=1 fails closed instead of falling back.
# CATLOG_FORCE_UNISOLATED=1 skips the isolated attempt outright.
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
lune="${LUNE_BIN:-$repo/.lune/bin/lune}"
[[ -x "$lune" && -f "$lune" ]] || { echo "Lune is not available on this host" >&2; exit 2; }
lune=$(realpath "$lune")
seconds="${CATLOG_LUNE_TIMEOUT:-40}"
[[ "$seconds" =~ ^[0-9]+$ ]] && (( seconds >= 1 && seconds <= 3600 )) || { echo "Invalid timeout" >&2; exit 2; }
# The marker lives outside the chroot, so only the pre-chroot setup (this
# script, not the sample) can write it. Empty means isolation never came up.
marker=$(mktemp /tmp/catlog-lune-ready.XXXXXXXX)
trap 'rm -f "$marker" 2>/dev/null' EXIT

run_isolated() {
    # Returns 125 only when the kernel refused the isolated setup before the
    # sample started; any other code is the sample's own outcome.
    local root ns identity rc
    root=$(mktemp -d /tmp/catlog-lune.XXXXXXXX)
    # Require actual new namespaces: some user-space environments emulate
    # unshare without creating kernel isolation. A successful exit status
    # alone is not enough.
    for ns in user mnt net pid; do
        if ! identity=$(stat -Lc '%d:%i' "/proc/self/ns/$ns" 2>/dev/null); then
            echo "CATLOG_ISOLATION_SETUP_FAILED: cannot inspect $ns namespace; execution refused" >&2
            rmdir "$root" 2>/dev/null || true
            return 125
        fi
        printf -v "parent_$ns" '%s' "$identity"
    done
    # The filesystem mounts vanish with the private mount namespace. Environment
    # variables, the original cwd and user home are not carried into the chroot.
    rc=0
    env -i PATH=/usr/bin:/bin ROOT="$root" REPO="$repo" SAMPLE="$sample" LUNE="$lune" SECONDS_LIMIT="$seconds" \
        MARKER="$marker" \
        PARENT_USER="$parent_user" PARENT_MNT="$parent_mnt" PARENT_NET="$parent_net" PARENT_PID="$parent_pid" \
        unshare --user --map-root-user --mount --net --pid --fork /bin/bash -c '
set -euo pipefail
trap "echo CATLOG_ISOLATION_SETUP_FAILED: isolated runner setup failed >&2" ERR
for ns in user mnt net pid; do
    case "$ns" in
        user) parent="$PARENT_USER" ;; mnt) parent="$PARENT_MNT" ;;
        net) parent="$PARENT_NET" ;; pid) parent="$PARENT_PID" ;;
    esac
    current=$(stat -Lc "%d:%i" "/proc/self/ns/$ns")
    if [[ "$current" == "$parent" ]]; then
        echo "CATLOG_ISOLATION_SETUP_FAILED: $ns namespace was not isolated" >&2
        exit 1
    fi
done
mount --make-rprivate /
mount -t tmpfs -o size=64m,nosuid,nodev tmpfs "$ROOT"
if [[ $(stat -f -c %T "$ROOT") != tmpfs ]]; then
    echo "CATLOG_ISOLATION_SETUP_FAILED: tmpfs mount was not established" >&2
    exit 1
fi
mkdir -p "$ROOT"/{bin,work,lib,tmp,proc,usr/lib}
touch "$ROOT/bin/lune"
mount --bind "$LUNE" "$ROOT/bin/lune"
mount -o remount,bind,ro "$ROOT/bin/lune"
mount --bind "$REPO/lune_envlogger" "$ROOT/work"
mount -o remount,bind,ro "$ROOT/work"
mount --bind /lib "$ROOT/lib"
mount -o remount,bind,ro "$ROOT/lib"
# /lib64 does not exist on common ARM64 distributions. /usr/lib is also
# mounted read-only for absolute symlinks on merged-usr systems.
if [[ -d /usr/lib ]]; then
    mount --bind /usr/lib "$ROOT/usr/lib"
    mount -o remount,bind,ro "$ROOT/usr/lib"
fi
if [[ -d /lib64 ]]; then
    mkdir -p "$ROOT/lib64"
    mount --bind /lib64 "$ROOT/lib64"
    mount -o remount,bind,ro "$ROOT/lib64"
fi
if [[ -d /usr/lib64 ]]; then
    mkdir -p "$ROOT/usr/lib64"
    mount --bind /usr/lib64 "$ROOT/usr/lib64"
    mount -o remount,bind,ro "$ROOT/usr/lib64"
fi
# A fresh procfs instance hides host PIDs from the chroot. Restricted
# kernels (UserLAnd, containers) may refuse to mount procfs — or bind the
# host /proc — even inside an unprivileged user namespace. Lune only reads
# /proc/self/exe (readlink) to locate its own binary for the standalone-
# script check, so the fallback is a synthetic proc holding exactly that
# symlink and nothing else: no host PIDs, no /proc files, no extra mounts.
if ! mount -t proc -o nosuid,nodev,noexec proc "$ROOT/proc" 2>/dev/null; then
    mkdir -p "$ROOT/proc/self"
    ln -s /bin/lune "$ROOT/proc/self/exe"
fi
cp "$SAMPLE" "$ROOT/input.lua"
# Prove the isolated runtime actually starts (loader, libraries, proc) before
# handing it the sample. Only then record that isolation came up: the marker
# is outside the chroot, so the sample itself can never write it.
if ! /usr/bin/timeout --foreground -k 2 "$SECONDS_LIMIT" \
        /usr/sbin/chroot "$ROOT" /bin/lune --version >/dev/null 2>&1; then
    echo "CATLOG_ISOLATION_SETUP_FAILED: isolated runtime failed its startup probe" >&2
    exit 1
fi
echo ok > "$MARKER"
cd "$ROOT"
exec /usr/bin/prlimit --as=1073741824 --cpu="$SECONDS_LIMIT" --fsize=20971520 -- \
    /usr/bin/timeout --foreground -k 2 "$SECONDS_LIMIT" /usr/sbin/chroot "$ROOT" /bin/lune run /work/run.luau /input.lua "$@"
' -- "$@" || rc=$?
    if [[ ! -s "$marker" ]]; then
        rmdir "$root" 2>/dev/null || true
        return 125
    fi
    rmdir "$root" 2>/dev/null || true
    # Isolation came up, so any exit code is the sample's own outcome. Remap a
    # coincidental 125 so the parent never re-runs an already-executed sample.
    [[ "$rc" == "125" ]] && rc=126
    return "$rc"
}

run_unisolated() {
    # Reduced-safety mode for kernels without usable namespaces: the sample
    # runs under Lune with rlimits, a hard timeout, a clean environment and a
    # private working directory, but no namespace, chroot or private
    # filesystem separation from the host. The environment logger still mocks
    # the Roblox API and exposes no host filesystem API to the script.
    local work rc=0
    work=$(mktemp -d /tmp/catlog-lune.XXXXXXXX)
    cp "$sample" "$work/input.lua"
    echo "CATLOG_UNISOLATED_FALLBACK: namespace isolation unavailable on this host; running with resource limits only (reduced safety)" >&2
    (
        cd "$work"
        env -i PATH=/usr/bin:/bin \
            /usr/bin/prlimit --as=1073741824 --cpu="$seconds" --fsize=20971520 -- \
            /usr/bin/timeout --foreground -k 2 "$seconds" "$lune" run "$repo/lune_envlogger/run.luau" "$work/input.lua" "$@"
    ) || rc=$?
    rm -rf "$work"
    return "$rc"
}

if [[ "${CATLOG_FORCE_UNISOLATED:-}" == "1" ]]; then
    run_unisolated "$@"
    exit $?
fi
rc=0
run_isolated "$@" || rc=$?
if [[ "$rc" == "125" && "${CATLOG_STRICT_ISOLATION:-}" != "1" ]]; then
    run_unisolated "$@"
    exit $?
fi
exit "$rc"
