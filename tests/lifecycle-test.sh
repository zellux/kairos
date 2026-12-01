#!/bin/sh
# Linux host regression test: stale state must never signal a host process.
# No root, mounts, loop devices, or Kindle connection required.
set -eu
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")/../host/kindle" && pwd)
TEST_DIR=$(mktemp -d)
sleep 120 &
victim=$!
trap 'kill "$victim" 2>/dev/null || true; rm -rf "$TEST_DIR"' EXIT
export A=$TEST_DIR/android
mkdir -p "$A/run"
. "$SCRIPT_DIR/android-common.sh"
started=$(process_start_time "$victim")
check_rejected() {
	if container_process; then
		echo 'FAIL: accepted unrelated host PID' >&2
		exit 1
	fi
	sh "$SCRIPT_DIR/android-stop.sh"
	kill -0 "$victim"
}
printf '%s %s\n' "$victim" "$started" >"$RUN/init.identity"
check_rejected
printf '%s 0\n' "$victim" >"$RUN/init.identity"
check_rejected
printf '1 1\n' >"$RUN/init.identity"
check_rejected
printf '%s\n' '-1 malformed' >"$RUN/init.identity"
check_rejected
echo 'PASS: stop rejects host PIDs, stale start times, PID 1, and malformed state'
