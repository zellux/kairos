#!/bin/sh
# Stop the Android container started by android-start.sh. Killing the PID
# namespace's init kills every process in it; its mounts go with the mount
# namespace. Loop devices backing our images are then detached.
set -e
. "$(dirname "$0")/android-common.sh"
mkdir -p "$RUN"
mkdir "$RUN/lock" 2>/dev/null || { echo 'another start/stop is in progress' >&2; exit 1; }
trap 'rmdir "$RUN/lock"' EXIT

"$(dirname "$0")/android-network-stop.sh"

if container_process; then
	kill -KILL "$pid"
	i=0
	while container_process && [ $i -lt 10 ]; do
		sleep 1
		i=$((i + 1))
	done
	if container_process; then
		echo 'container is still alive; refusing to detach images' >&2
		exit 1
	fi
fi

detach_images
rm -f "$RUN/init.pid" "$RUN/init.identity"
echo stopped
