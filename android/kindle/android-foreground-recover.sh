#!/bin/sh
# Shared by the foreground session's EXIT trap and its detached watchdog.
set -eu
A=$1
SESSION=$2
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
export A
. "$SCRIPT_DIR/android-common.sh"
. "$SCRIPT_DIR/android-host-ui-common.sh"
. "$SCRIPT_DIR/android-foreground-common.sh"
[ ! -e "$SESSION/done" ] || exit 0
# A second supervisor can terminate a process group while its EXIT trap is
# recovering. A mkdir lock then survives forever. Kernel ownership instead
# disappears when the final holder exits, including after a signal/crash.
exec 7>"$SESSION/recovery.lock"
busybox flock -n 7 || { echo 'foreground recovery already running' >&2; exit 1; }
[ ! -e "$SESSION/done" ] || exit 0
foreground_recover
echo "FOREGROUND_RECOVERY_PASS session=$SESSION"
