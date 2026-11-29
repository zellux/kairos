#!/bin/sh
# Execute a diagnostic command in the running container (default: Android sh).
set -e
. "$(dirname "$0")/android-common.sh"
shell_expected_identity=${ANDROID_EXPECT_INIT_IDENTITY:-}
if [ "${1:-}" = --expect-init ]; then
    [ "$#" -ge 4 ] && [ "$3" = -- ] && [ -n "$2" ] || {
        echo 'usage: android-shell.sh --expect-init IDENTITY_FILE -- COMMAND [ARG...]' >&2
        exit 1
    }
    shell_expected_identity=$2
    shift 3
fi
container_running || { echo 'container is not running' >&2; exit 1; }
# Managed callers use an explicit option so an older pass-through wrapper
# rejects the option instead of silently ignoring an environment-only guard.
# Keep the environment form for earlier development callers.
if [ -n "$shell_expected_identity" ]; then
    cmp -s "$shell_expected_identity" "$RUN/init.identity" || {
        echo 'container identity changed' >&2; exit 1;
    }
fi
[ "$#" -gt 0 ] || set -- /system/bin/sh
BB=$(command -v busybox)
exec "$BB" nsenter -t "$pid" -m -p -u -i -n "-r/proc/$pid/root" -w/ \
	/system/bin/env -i PATH=/sbin:/system/bin:/system/xbin ANDROID_ROOT=/system ANDROID_DATA=/data EXTERNAL_STORAGE=/sdcard "$@"
