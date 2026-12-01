#!/bin/sh
# Offline copy-and-grow. Never resize the sole copy or a mounted image.
set -eu
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/android-common.sh"
[ "$(id -u)" = 0 ]
[ "$(CDPATH= cd "$A" && pwd -P)" = "$A" ]
mkdir -p "$RUN"
mkdir "$RUN/lock" 2>/dev/null || { echo 'another start/stop/update is active' >&2; exit 1; }
trap 'rmdir "$RUN/lock"' EXIT
if container_process || [ -d "$RUN/framework.lock" ] || [ -d "$RUN/display.lock" ]; then
    echo 'stop Android and all tests first' >&2
    exit 1
fi
for node in /sys/block/loop*/loop/backing_file; do
    [ -r "$node" ] || continue
    IFS= read -r backing <"$node" || continue
    [ "$backing" != "$IMAGES/data.img" ] || { echo 'data.img is attached to a loop' >&2; exit 1; }
done
[ "$(busybox stat -c %s "$IMAGES/data.img")" = 268435456 ] || {
    echo 'only the original 256 MiB image can be grown by this script' >&2
    exit 1
}
BACKUP=$IMAGES/data.img.before-apps
NEXT=$IMAGES/data.img.growing
[ ! -e "$BACKUP" ] && [ ! -e "$NEXT" ]
available=$(df -Pk "$IMAGES" | busybox awk 'END {print $4}')
[ "$available" -ge 1572864 ] || { echo 'need 1.5 GiB free for backup and growth' >&2; exit 1; }
umask 077
cp -p "$IMAGES/data.img" "$BACKUP"
cmp "$IMAGES/data.img" "$BACKUP"
busybox sha256sum "$BACKUP" >"$BACKUP.sha256"
cp -p "$IMAGES/data.img" "$NEXT"
# A corrected filesystem (status 1) is also safe to continue with.
status=0
/sbin/e2fsck -f -p "$NEXT" || status=$?
[ "$status" -le 1 ]
busybox truncate -s 1073741824 "$NEXT"
/sbin/resize2fs "$NEXT"
# resize2fs may leave the reserved resize inode's size needing adjustment.
# Repair only this disposable copy, then require a clean read-only check.
status=0
/sbin/e2fsck -f -p "$NEXT" || status=$?
[ "$status" -le 1 ]
/sbin/e2fsck -f -n "$NEXT"
sync
mv "$NEXT" "$IMAGES/data.img"
echo 'DATA_GROW_1G_PASS original_backup=data.img.before-apps'
