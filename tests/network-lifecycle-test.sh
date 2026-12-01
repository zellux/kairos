#!/bin/sh
# Linux, no root or network changes: stale helper state must not kill a host PID.
set -eu
SCRIPTS=$(CDPATH= cd "$(dirname "$0")/../host/kindle" && pwd)
TEST_DIR=$(mktemp -d)
sleep 120 &
victim=$!
trap 'kill "$victim" 2>/dev/null || true; rm -rf "$TEST_DIR"' EXIT
export A=$TEST_DIR/android
. "$SCRIPTS/android-common.sh"
started=$(process_start_time "$victim")
check_rejected() {
    mkdir -p "$RUN/network"
    printf '%s\n' "$1" >"$RUN/network/helper.identity"
    touch "$RUN/network/init.identity" "$RUN/network/ready" "$RUN/network/slirp.log"
    sh "$SCRIPTS/android-network-stop.sh"
    kill -0 "$victim"
    test ! -d "$RUN/network"
}
check_rejected "$victim $started" # Correct PID/time, wrong executable.
check_rejected "$victim 0"
check_rejected '1 1'
check_rejected '-1 malformed'
echo 'PASS: network stop rejects host PIDs, stale starts, PID 1 and malformed state'
