#!/bin/sh
# Start Android 7.1 servicemanager in a chroot, inside a private mount namespace.
# The Kindle's own stack owns /dev/binder, so the container gets /dev/vndbinder
# (unused on the host) mounted as its /dev/binder.
#
# Usage on the Kindle:  setsid unshare -m sh sm-start.sh >sm.log 2>&1 &
# All mounts live in the private namespace and vanish when servicemanager exits.
set -e
POC=/mnt/base-us/android-poc
R=${R:-$POC/rootfs}

mount --make-rprivate / 2>/dev/null || true

mount -t tmpfs -o mode=755 tmpfs "$R/dev"
mkdir -p "$R/dev/socket"
for n in null zero random urandom kmsg; do
	touch "$R/dev/$n"
	mount --bind "/dev/$n" "$R/dev/$n"
done
touch "$R/dev/binder"
mount --bind /dev/vndbinder "$R/dev/binder"

mount -t proc proc "$R/proc"
mount -t sysfs sysfs "$R/sys"

echo $$ >"$POC/sm.pid"
BB=$(command -v busybox)
exec env -i PATH=/system/bin ANDROID_ROOT=/system \
	"$BB" chroot "$R" /system/bin/servicemanager
