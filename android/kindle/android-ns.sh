#!/bin/sh
# Runs as PID 1 of the new namespaces (started by android-start.sh): assemble
# the container's filesystem, then exec Android's init in place.
#
# Rules: nothing the host owns may become writable to Android beyond what is
# bound in here, and host-global kernel knobs under /proc and /sys stay
# read-only.
set -e
# Native launchers and development shells use different masks. Private device
# directories must remain traversable by Android's non-root service users.
umask 022
A=$1
R=$A/root
. "$(dirname "$0")/android-common.sh"
# A cancelled/detached reader bootstrap must not create a late orphan init.
reader_lifetime_check() {
    [ -n "${ANDROID_READER_SESSION:-}" ] || return 0
    . "$(dirname "$0")/android-reader-common.sh"
    reader_lease_alive "$ANDROID_READER_SESSION"
}
reader_lifetime_check
# Fail closed if invoked without the namespaces android-start.sh promises.
[ "$$" = 1 ] || { echo 'android-ns.sh must run as namespace PID 1' >&2; exit 1; }
# $$ is 1 here, but inherited /proc still exposes host PIDs. read is a shell
# builtin, so /proc/self identifies this shell rather than a helper process.
read -r host_pid rest </proc/self/stat
started=$(process_start_time "$host_pid")
printf '%s %s\n' "$host_pid" "$started" >"$RUN/init.identity.tmp"
mv "$RUN/init.identity.tmp" "$RUN/init.identity"
echo "$host_pid" >"$RUN/init.pid"

# Make mounts recursively private when util-linux mount supports it; otherwise
# fail closed unless unshare --propagation private cleared all shared tags.
if ! mount --make-rprivate / 2>/dev/null; then
	! busybox grep -q ' shared:' /proc/self/mountinfo || {
		echo 'shared mounts remain and mount --make-rprivate is unavailable' >&2
		exit 1
	}
fi
# ART makes its root mount recursively slave during zygote setup. A chroot
# directory alone is not a mountpoint and that operation fails with EINVAL.
# Bind it inside this private namespace before adding the child mounts.
mount --bind "$R" "$R"
hostname kindle-android
PRIVATE_NETWORK=${ANDROID_PRIVATE_NETWORK:-0}
if [ "$PRIVATE_NETWORK" = 1 ]; then
	[ "$(readlink /proc/self/ns/net)" != "$(readlink /proc/1/ns/net)" ] || exit 1
	busybox ifconfig lo up
fi

ro_bind() {
	mount --bind "$1" "$2"
	mount -o remount,bind,ro "$2"
}

sys_loop=$(find_free_loop)
busybox losetup -r "$sys_loop" "$IMAGES/system.img"
mount -o ro -t ext4 "$sys_loop" "$R/system"
data_loop=$(find_free_loop)
busybox losetup "$data_loop" "$IMAGES/data.img"
mount -t ext4 "$data_loop" "$R/data"

# A fixed USB inbox is the only native user directory exposed to Android.
# No recursive bind: nested host mounts must not be imported with it.
inbox=/mnt/base-us/kairos/apks
mkdir -p "$inbox" "$R/kairos-apks"
[ "$(CDPATH= cd "$inbox" && pwd -P)" = "$inbox" ] || { echo 'APK inbox must not be a symlink' >&2; exit 1; }
mount --bind "$inbox" "$R/kairos-apks"
mount -o remount,bind,ro,nosuid,nodev,noexec "$R/kairos-apks"

# Avoid a second cache of the same guest pages in the image backing files.
# Only these two freshly mounted images are matched by device+inode; no host
# loop or global cache/VM knob is changed. Keep this opt-in until measured.
if [ "${ANDROID_DIRECT_IO:-0}" != 0 ]; then
    cache_mode=--inspect
    [ "$ANDROID_DIRECT_IO" != 1 ] || cache_mode=--direct
    for image in system data; do
        image_loop=$(busybox awk -v target="$R/$image" '$2 == target {print $1}' /proc/mounts)
        [ -n "$image_loop" ]
        "$A/kindle-loop-cache" "$cache_mode" "$image_loop" "$IMAGES/$image.img"
    done
fi

# A caller-selected APK can be read by PackageManager without exposing the
# host staging directory or spending another APK-sized copy inside /data.
if [ -n "${ANDROID_APK:-}" ]; then
	case "$ANDROID_APK" in "$A"/apks/*/*.apk) ;; *) exit 1 ;; esac
	[ -f "$ANDROID_APK" ] && [ ! -L "$ANDROID_APK" ]
	[ "$(CDPATH= cd "$(dirname "$ANDROID_APK")" && pwd -P)" = "$(dirname "$ANDROID_APK")" ]
	mkdir -p "$R/data/local/tmp"
	touch "$R/data/local/tmp/package-under-test.apk"
	ro_bind "$ANDROID_APK" "$R/data/local/tmp/package-under-test.apk"
fi

# /dev: a private tmpfs with only the host nodes Android needs.
mount -t tmpfs -o mode=0755,nosuid tmpfs "$R/dev"
mkdir -p "$R/dev/socket" "$R/dev/pts" "$R/dev/input" "$R/dev/block/vold"
if [ "${ANDROID_STORAGE:-0}" = 1 ]; then
	[ -c /dev/fuse ] || exit 1
	major=$(busybox stat -c %t /dev/fuse)
	minor=$(busybox stat -c %T /dev/fuse)
	mknod "$R/dev/fuse" c "$((0x$major))" "$((0x$minor))"
	chmod 0666 "$R/dev/fuse"
fi
printf '%s androidboot.private_network=%s\n' "$(cat "$R/.android_container")" "$PRIVATE_NETWORK" >"$R/dev/.container_cmdline"
ro_bind "$R/dev/.container_cmdline" "$R/.android_container"
# Only this test's child cgroup is exposed; limits/tasks remain read-only.
if [ -n "${ANDROID_MEMORY_CGROUP:-}" ]; then
	case "$ANDROID_MEMORY_CGROUP" in /sys/fs/cgroup/memory/wereader-android-*) ;; *) exit 1 ;; esac
	[ "$(CDPATH= cd "$ANDROID_MEMORY_CGROUP" && pwd -P)" = "$ANDROID_MEMORY_CGROUP" ] || exit 1
	mkdir "$R/dev/memcg"
	ro_bind "$ANDROID_MEMORY_CGROUP" "$R/dev/memcg"
	mount --bind "$ANDROID_MEMORY_CGROUP/cgroup.event_control" "$R/dev/memcg/cgroup.event_control"
fi
# EventHub requires the directory even when no host input is exposed.
for n in null zero full random urandom kmsg; do
	touch "$R/dev/$n"
	mount --bind "/dev/$n" "$R/dev/$n"
done
# Give Android its own inode for vndbinder: chmod on a bind mount would also
# change the host node, whose mode is 0660 root:root on the test Kindle.
major=$(busybox stat -c %t /dev/vndbinder)
minor=$(busybox stat -c %T /dev/vndbinder)
mknod "$R/dev/binder" c "$((0x$major))" "$((0x$minor))"
chmod 0666 "$R/dev/binder"
# Opt-in access for display development; core/offscreen tests expose no fb0.
# A private inode allows system:graphics access without chmod on the host node.
case "${ANDROID_DISPLAY:-0}" in
0) ;;
1)
	[ -c /dev/fb0 ] || { echo '/dev/fb0 is missing' >&2; exit 1; }
	mkdir -p "$R/dev/graphics"
	major=$(busybox stat -c %t /dev/fb0)
	minor=$(busybox stat -c %T /dev/fb0)
	mknod "$R/dev/graphics/fb0" c "$((0x$major))" "$((0x$minor))"
	chown 1000:1003 "$R/dev/graphics/fb0"
	chmod 0660 "$R/dev/graphics/fb0"
	;;
*) echo 'ANDROID_DISPLAY must be 0 or 1' >&2; exit 1 ;;
esac
mount -t devpts -o newinstance,ptmxmode=0666,mode=0620 devpts "$R/dev/pts"
ln -s pts/ptmx "$R/dev/ptmx"
# There is no ueventd; tell init that /dev is ready.
touch "$R/dev/.coldboot_done"

# procfs for the new PID namespace; its kernel-global parts stay read-only.
mount -t proc proc "$R/proc"
for p in sys sysrq-trigger irq bus fs; do
	[ -e "$R/proc/$p" ] && ro_bind "$R/proc/$p" "$R/proc/$p"
done

if [ "$PRIVATE_NETWORK" = 1 ]; then
	# A bind of the host's sysfs retains its network-namespace view. netd
	# enumerates /sys/class/net, so it would see wlan0 and miss our eth0.
	# A fresh read-only instance binds sysfs to the private network namespace.
	mount -t sysfs -o ro,nosuid,nodev,noexec sysfs "$R/sys"
else
	ro_bind /sys "$R/sys"
fi

reader_lifetime_check
exec env -i PATH=/sbin:/system/sbin:/system/bin:/system/xbin \
	"$A/container-enter" "$R"
