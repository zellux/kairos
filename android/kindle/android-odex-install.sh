#!/bin/sh
# Install the host-compiled WeRead odex (android/aot-weread-on-build-host.sh)
# into data.img while Android is stopped. Refuses unless the odex was built
# against the boot.oat inside the installed system.img and the APK on data is
# the expected one. The previous odex is kept under odex-backup/.
#
#   android-odex-install.sh KIT_DIR   # base.odex, base.odex.sha256, boot.sha256
set -eu
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/android-common.sh"
KIT=${1:?usage: android-odex-install.sh KIT_DIR}
APK_SHA256=04d86bcdc1bbd77cab4ecc4d1c04e869d76dbabc79c60c52a707c64fc3e4b75f
APP_DIR=app/com.tencent.weread.eink-1
[ "$(id -u)" = 0 ]
mkdir -p "$RUN"
mkdir "$RUN/lock" 2>/dev/null || { echo 'a start/stop is in progress' >&2; exit 1; }
trap 'rmdir "$RUN/lock"' EXIT
! container_process || { echo 'stop Android first' >&2; exit 1; }
for lock in framework.lock display.lock foreground.lock home-ui.lock app.lock; do
    [ ! -d "$RUN/$lock" ] || { echo "a session holds $lock" >&2; exit 1; }
done
for loop_file in /sys/block/loop*/loop/backing_file; do
    [ -r "$loop_file" ] || continue
    case "$(cat "$loop_file")" in "$IMAGES/system.img"*|"$IMAGES/data.img"*) echo 'an Android image is attached to a loop device' >&2; exit 1 ;; esac
done
(cd "$KIT" && busybox sha256sum -c base.odex.sha256)
boot_sum=$(busybox awk '{print $1}' "$KIT/boot.sha256")
BACKUP=$A/odex-backup/$(date +%Y%m%d%H%M%S)
mkdir -p "$BACKUP"
busybox unshare -m sh -eu -c '
    . "$1/android-common.sh"
    IMAGES=$2 KIT=$3 BACKUP=$4 APP_DIR=$5 APK_SHA256=$6 boot_sum=$7
    M=$(mktemp -d /var/local/odex-install.XXXXXX)
    mkdir "$M/system" "$M/data"
    sys_dev=$(find_free_loop)
    busybox losetup -r "$sys_dev" "$IMAGES/system.img"
    data_dev=$(find_free_loop)
    busybox losetup "$data_dev" "$IMAGES/data.img"
    trap "cd /; umount $M/system 2>/dev/null || true; umount $M/data 2>/dev/null || true; busybox losetup -d $sys_dev 2>/dev/null || true; busybox losetup -d $data_dev 2>/dev/null || true; rmdir $M/system $M/data $M" EXIT
    mount -o ro -t ext4 "$sys_dev" "$M/system"
    set -- $(busybox sha256sum "$M/system/framework/arm/boot.oat")
    [ "$1" = "$boot_sum" ] || { echo "odex was built for a different boot image" >&2; exit 1; }
    mount -t ext4 "$data_dev" "$M/data"
    D=$M/data/$APP_DIR
    set -- $(busybox sha256sum "$D/base.apk")
    [ "$1" = "$APK_SHA256" ] || { echo "installed APK differs" >&2; exit 1; }
    O=$D/oat/arm/base.odex
    [ -f "$O" ] || { echo "no existing odex to replace at $O" >&2; exit 1; }
    owner=$(busybox stat -c %u:%g "$O")
    mode=$(busybox stat -c %a "$O")
    cp -p "$O" "$BACKUP/base.odex"
    echo "$owner $mode" >"$BACKUP/metadata"
    cp "$KIT/base.odex" "$O.new"
    chown "$owner" "$O.new"
    chmod "$mode" "$O.new"
    mv "$O.new" "$O"
    sync
    (cd "$KIT" && busybox sha256sum base.odex) | busybox sed "s|base.odex|$O|" | busybox sha256sum -c -
    echo "ODEX_INSTALL_PASS owner=$owner mode=$mode backup=$BACKUP"
' sh "$SCRIPT_DIR" "$IMAGES" "$KIT" "$BACKUP" "$APP_DIR" "$APK_SHA256" "$boot_sum"
