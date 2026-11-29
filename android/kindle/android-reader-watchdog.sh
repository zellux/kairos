#!/bin/sh
# Long reading has no trial timer. Startup is bounded and owner death recovers.
set -eu
A=$1
READER=$2
DEADLINE=$3
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
export A
. "$SCRIPT_DIR/android-common.sh"
. "$SCRIPT_DIR/android-reader-common.sh"
tries=0
while [ ! -e "$READER/done" ]; do
    read -r up rest </proc/uptime
    foreground_done=0
    if [ -f "$READER/foreground.session" ]; then
        fg=$(cat "$READER/foreground.session")
        reader_layer_path "$fg" foreground || exit 1
        [ ! -e "$fg/done" ] || foreground_done=1
    fi
    if [ "$foreground_done" = 1 ] || ! reader_lease_alive "$READER" ||
            { [ ! -e "$READER/reading" ] && [ "${up%%.*}" -ge "$DEADLINE" ]; }; then
        "$SCRIPT_DIR/android-reader-recover.sh" "$A" "$READER" && exit 0
        tries=$((tries+1))
        [ "$tries" -lt 60 ] || exit 1
    fi
    sleep 2
done
