#!/bin/sh
# Replace system.img with a complete image (needed when files are removed,
# which runtime-update.tgz cannot express). Android must be stopped. The
# previous image is kept as system.img.prev; data.img is untouched.
#
#   android-system-install.sh KIT_DIR   # system.img.gz, SHA256SUMS
#                                       # (gz and raw image hashes)
set -eu
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/android-common.sh"
KIT=${1:?usage: android-system-install.sh KIT_DIR}
[ "$(id -u)" = 0 ]
mkdir -p "$RUN"
mkdir "$RUN/lock" 2>/dev/null || { echo 'a start/stop is in progress' >&2; exit 1; }
trap 'rmdir "$RUN/lock"; rm -f "$IMAGES/system.img.new"' EXIT
! container_process || { echo 'stop Android first' >&2; exit 1; }
for lock in framework.lock display.lock foreground.lock home-ui.lock app.lock; do
    [ ! -d "$RUN/$lock" ] || { echo "a session holds $lock" >&2; exit 1; }
done
for loop_file in /sys/block/loop*/loop/backing_file; do
    [ -r "$loop_file" ] || continue
    case "$(cat "$loop_file")" in "$IMAGES/system.img"*) echo 'system.img is attached to a loop device' >&2; exit 1 ;; esac
done
gz_sum=$(busybox awk '$2 == "system.img.gz" {print $1}' "$KIT/SHA256SUMS")
raw_sum=$(busybox awk '$2 == "system.img" {print $1}' "$KIT/SHA256SUMS")
[ -n "$gz_sum" ] && [ -n "$raw_sum" ]
set -- $(busybox sha256sum "$KIT/system.img.gz")
[ "$1" = "$gz_sum" ] || { echo 'system.img.gz checksum mismatch' >&2; exit 1; }
gzip -dc "$KIT/system.img.gz" >"$IMAGES/system.img.new"
set -- $(busybox sha256sum "$IMAGES/system.img.new")
[ "$1" = "$raw_sum" ] || { echo 'system.img checksum mismatch' >&2; exit 1; }
mv "$IMAGES/system.img" "$IMAGES/system.img.prev"
mv "$IMAGES/system.img.new" "$IMAGES/system.img"
echo "SYSTEM_INSTALL_PASS sha256=$raw_sum previous=$IMAGES/system.img.prev"
