#!/bin/sh
# Install a runtime-update.tgz (android/package-runtime-on-build-host.sh) while
# Android is stopped. system/ files go into a copy of system.img that replaces
# the original only after every file verifies and e2fsck passes; the previous
# image becomes system.img.prev. root/ and top-level helpers are replaced
# atomically, their old copies kept in runtime-backup.*. data.img is untouched.
#
#   android-runtime-install.sh KIT_DIR   # holds runtime-update.tgz and .sha256
set -eu
# Newly added system APKs must remain readable by Android's package scanner,
# even if the caller inherited a restrictive native-launch umask.
umask 022
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/android-common.sh"
KIT=${1:?usage: android-runtime-install.sh KIT_DIR}
[ "$(id -u)" = 0 ]
mkdir -p "$RUN"
# The start/stop lock keeps Android from starting mid-install.
mkdir "$RUN/lock" 2>/dev/null || { echo 'a start/stop is in progress' >&2; exit 1; }
STAGE=
cleanup() {
    rmdir "$RUN/lock"
    [ -z "$STAGE" ] || rm -rf "$STAGE"
}
trap cleanup EXIT
! container_process || { echo 'stop Android first' >&2; exit 1; }
for lock in framework.lock display.lock foreground.lock home-ui.lock app.lock; do
    [ ! -d "$RUN/$lock" ] || { echo "a session holds $lock" >&2; exit 1; }
done
for loop_file in /sys/block/loop*/loop/backing_file; do
    [ -r "$loop_file" ] || continue
    case "$(cat "$loop_file")" in "$IMAGES/system.img"*) echo 'system.img is attached to a loop device' >&2; exit 1 ;; esac
done

(cd "$KIT" && busybox sha256sum -c runtime-update.sha256)
STAGE=$(mktemp -d "$IMAGES/runtime-install.XXXXXX")
tar -xzf "$KIT/runtime-update.tgz" -C "$STAGE"
(cd "$STAGE" && busybox sha256sum -c RUNTIME_SHA256SUMS >/dev/null)
busybox awk '{print $2}' "$STAGE/RUNTIME_SHA256SUMS" >"$STAGE/paths"
while read -r p; do
    case "$p" in *..*|/*) echo "unsafe path: $p" >&2; exit 1 ;; esac
    case "$p" in
        system/*|root/.android_container|root/init.container.rc|root/fstab.kindle|root/sbin/*|container-enter|kindle-input-test|kindle-loop-cache|kindle-launch-probe.jar) ;;
        *) echo "unexpected path: $p" >&2; exit 1 ;;
    esac
done <"$STAGE/paths"

# system/: update a copy inside a private mount namespace.
cp "$IMAGES/system.img" "$STAGE/system.img.new"
busybox unshare -m sh -eu -c '
    . "$1/android-common.sh"
    S=$2
    mkdir "$S/mnt"
    dev=$(find_free_loop)
    busybox losetup "$dev" "$S/system.img.new"
    trap "cd /; umount $S/mnt 2>/dev/null || true; busybox losetup -d $dev" EXIT
    mount -t ext4 "$dev" "$S/mnt"
    busybox grep " system/" "$S/RUNTIME_SHA256SUMS" | while read -r sum p; do
        dst=$S/mnt/${p#system/}
        if [ -e "$dst" ]; then
            # Keep the installed inode, owner and mode.
            cat "$S/$p" >"$dst"
        else
            mkdir -p "$(dirname "$dst")"
            cp "$S/$p" "$dst"
            chown 0:0 "$dst"
        fi
    done
    sync
    cd /
    umount "$S/mnt"
    mount -o ro "$dev" "$S/mnt"
    busybox grep " system/" "$S/RUNTIME_SHA256SUMS" | while read -r sum p; do
        set -- $(busybox sha256sum "$S/mnt/${p#system/}")
        [ "$1" = "$sum" ] || { echo "verify failed: $p" >&2; exit 1; }
    done
    echo SYSTEM_FILES_VERIFIED
' sh "$SCRIPT_DIR" "$STAGE"
# AOSP make_ext4fs images already fail e2fsck on bitmap padding. Require the
# updated copy to report exactly the problems the installed image reports.
fsck_problems() { /sbin/e2fsck -fn "$1" 2>&1 | busybox grep '? no$' | busybox sort -u || true; }
fsck_problems "$IMAGES/system.img" >"$STAGE/e2fsck.before"
fsck_problems "$STAGE/system.img.new" >"$STAGE/e2fsck.after"
cmp -s "$STAGE/e2fsck.before" "$STAGE/e2fsck.after" || {
    echo 'e2fsck found new problems in the updated image:' >&2
    cat "$STAGE/e2fsck.after" >&2
    exit 1
}

# root/ and top-level helpers: back up, then replace atomically.
BACKUP=$A/runtime-backup.$(date +%Y%m%d%H%M%S)
mkdir "$BACKUP"
while read -r p; do
    case "$p" in system/*) continue ;; esac
    if [ -e "$A/$p" ]; then
        mkdir -p "$BACKUP/$(dirname "$p")"
        cp -p "$A/$p" "$BACKUP/$p"
    fi
    mkdir -p "$(dirname "$A/$p")"
    cp "$STAGE/$p" "$A/$p.new"
    chown 0:0 "$A/$p.new"
    mv "$A/$p.new" "$A/$p"
done <"$STAGE/paths"
while read -r sum p; do
    case "$p" in system/*) continue ;; esac
    set -- $(busybox sha256sum "$A/$p")
    [ "$1" = "$sum" ] || { echo "verify failed: $p" >&2; exit 1; }
done <"$STAGE/RUNTIME_SHA256SUMS"

mv "$IMAGES/system.img" "$IMAGES/system.img.prev"
mv "$STAGE/system.img.new" "$IMAGES/system.img"
echo "RUNTIME_INSTALL_PASS files=$(busybox wc -l <"$STAGE/paths") backup=$BACKUP previous=$IMAGES/system.img.prev"
