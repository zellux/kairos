#!/bin/sh
# Boot the Android 7.1 userspace in a container on the Kindle (run as root).
#
# Layout under $A (default /mnt/base-us/android):
#   root/        ramdisk contents (init, init.container.rc, .android_container, ...)
#   system.img   ext4, mounted read-only on root/system
#   data.img     ext4, mounted read-write on root/data
#   run/         init.pid (host PID of the container's init), console.log
#
# Network stays shared by default; ANDROID_PRIVATE_NETWORK=1 isolates it.
set -e
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/android-common.sh"

mkdir -p "$RUN"
mkdir "$RUN/lock" 2>/dev/null || { echo 'another start/stop is in progress' >&2; exit 1; }
trap 'rmdir "$RUN/lock"' EXIT
trap 'exit 1' HUP INT TERM
if container_process; then
	echo "already running: init is host PID $pid" >&2
	exit 1
fi
[ "$(id -u)" = 0 ] || { echo 'run as root' >&2; exit 1; }
for required in container-enter root/init root/.android_container root/init.container.rc; do
	[ -f "$A/$required" ] || { echo "missing: $A/$required" >&2; exit 1; }
done
for required in system.img data.img; do
	[ -f "$IMAGES/$required" ] || { echo "missing: $IMAGES/$required" >&2; exit 1; }
done
[ -x "$A/container-enter" ] || { echo 'container-enter must be executable' >&2; exit 1; }
case "${ANDROID_DIRECT_IO:-0}" in
0) ;;
1|inspect) [ -x "$A/kindle-loop-cache" ] || { echo 'kindle-loop-cache is required for this trial' >&2; exit 1; } ;;
*) echo 'ANDROID_DIRECT_IO must be 0, 1 or inspect' >&2; exit 1 ;;
esac
# A different A spelling would invalidate the process and loop checks.
[ "$(CDPATH= cd "$A" && pwd -P)" = "$A" ] || { echo 'A must use its canonical path' >&2; exit 1; }
[ -c /dev/vndbinder ] || { echo '/dev/vndbinder is missing' >&2; exit 1; }
android_install_sanitize || { echo 'could not restore install permissions' >&2; exit 1; }
rm -f "$RUN/init.pid" "$RUN/init.identity"

set -- -m -p -f -u -i --propagation private
case "${ANDROID_PRIVATE_NETWORK:-0}" in
0) ;;
1) set -- "$@" -n ;;
*) echo 'ANDROID_PRIVATE_NETWORK must be 0 or 1' >&2; exit 1 ;;
esac
setsid busybox unshare "$@" \
	sh "$SCRIPT_DIR/android-ns.sh" "$A" >"$RUN/console.log" 2>&1 </dev/null &
unshare_pid=$!

# The child records its host PID before replacing the inherited procfs.
# Wait until it has actually execed init and core services report running.
i=0
while [ $i -lt 20 ]; do
	if container_running; then
		core_state=$(busybox nsenter -t "$pid" -m -p -n "-r/proc/$pid/root" -w/ \
			/system/bin/sh -c 'echo "$(/system/bin/getprop init.svc.logd):$(/system/bin/getprop init.svc.servicemanager)"' 2>/dev/null) || core_state=
		if [ "$core_state" = running:running ]; then
			echo "started: init is host PID $pid; logd and servicemanager running"
			exit 0
		fi
	fi
	kill -0 "$unshare_pid" 2>/dev/null || break
	i=$((i + 1))
	sleep 1
done
echo "core services did not start; see $RUN/console.log and host dmesg" >&2
# Stop an init that failed readiness rather than leave a partial boot behind.
if container_process; then
	kill -KILL "$pid"
fi
wait "$unshare_pid" 2>/dev/null || true
detach_images
rm -f "$RUN/init.pid" "$RUN/init.identity"
exit 1
