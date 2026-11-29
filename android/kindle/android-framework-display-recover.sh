#!/bin/sh
# Restore the panel first, then release the owning framework's diagnostic hold.
set -eu
A=$1
SESSION=$2
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
export A
. "$SCRIPT_DIR/android-common.sh"
FRAMEWORK=$(cat "$SESSION/framework.session")
"$SCRIPT_DIR/android-display-recover.sh" "$A" "$SESSION"
if [ -r "$RUN/framework.lock/session" ] &&
    [ "$(cat "$RUN/framework.lock/session")" = "$FRAMEWORK" ]; then
    touch "$FRAMEWORK/release"
fi
