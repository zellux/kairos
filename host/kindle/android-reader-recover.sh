#!/bin/sh
# Independent of Android and SSH; safe to retry after partial recovery.
set -eu
A=$1
READER=$2
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
export A
. "$SCRIPT_DIR/android-common.sh"
. "$SCRIPT_DIR/android-reader-common.sh"
# A wedged foreground entry may hold the reader control lock. Its verified
# process group is stopped first; its EXIT trap owns partial UI rollback.
if reader_owns_lock "$READER" && [ ! -e "$READER/done" ]; then
    reader_stop_worker "$READER/foreground.owner"
fi
reader_recover
echo "READER_RECOVERY_PASS session=$READER"
