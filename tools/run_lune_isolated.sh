#!/usr/bin/env bash
# Defense in depth for experiments, NOT a security guarantee. Requires Linux
# unprivileged user, PID, network and mount namespaces. Never mount credentials.
#
# On hosts whose kernel refuses unprivileged namespaces or mounts (UserLAnd,
# some containers) the isolated runner fails closed. An operator can opt into
# a reduced-safety fallback with CATLOG_ALLOW_UNISOLATED=1: the isolated
# runner is still tried first, and only when the kernel refuses it does the
# sample run with resource limits, a hard timeout, a clean environment and a
# private work directory — but WITHOUT namespaces, chroot or a private
# filesystem. CATLOG_FORCE_UNISOLATED=1 skips the isolated attempt outright.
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

run_isolated() {
    local root ns identity
    root=$(mktemp -d /tmp/catlog-lune.XXXXXXXX)
    # Require actual new namespaces: some user-space environments emulate
    # unshare without creating kernel isolation. A successful exit status
    # alone is not enough.
    for ns in user mnt net pid; do
        if ! identity=$(stat -Lc '%d:%i' "/proc/self/ns/$ns" 2>/dev/null); then
            echo "CATLOG_ISOLATION_SETUP_FAILED: cannot inspect $ns namespace; execution refused" >&2
            return 1
        fi
        printf -v "parent_$ns" '%s' "$identity"
    done
    # The filesystem mounts vanish with the private mount namespace. Environment
    # variables, the original cwd and user home are not carried into the chroot.
    env -i PATH=/usr/bin:/bin ROOT="$root" REPO="$repo" SAMPLE="$sample" LUNE="$lune" SECONDS_LIMIT="$seconds" \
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
cd "$ROOT"
exec /usr/bin/prlimit --as=1073741824 --cpu="$SECONDS_LIMIT" --fsize=20971520 -- \
    /usr/bin/timeout --foreground -k 2 "$SECONDS_LIMIT" /usr/sbin/chroot "$ROOT" /bin/lune run /work/run.luau /input.lua "$@"
' -- "$@"
    local rc=$?
    rmdir "$root" 2>/dev/null || true
    return "$rc"
}

run_unisolated() {
    # Opt-in reduced-safety mode for kernels without usable namespaces: the
    # sample runs under Lune with rlimits, a hard timeout, a clean environment
    # and a private working directory, but no namespace, chroot or private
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
elif [[ "${CATLOG_ALLOW_UNISOLATED:-}" == "1" ]]; then
    if ! run_isolated "$@"; then
        run_unisolated "$@"
    fi
else
    run_isolated "$@"
fi
