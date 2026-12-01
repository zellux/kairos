#!/bin/sh
# Shared host-side state checks. Never signal a PID on the strength of a stale
# pidfile: also verify its start time, namespaces, and chroot.
if [ -z "${A:-}" ]; then
	if [ -f /mnt/base-us/android/android-common.sh ] && [ -x /mnt/base-us/android/container-enter ]; then
		A=/mnt/base-us/android
	elif [ -f /var/local/kairos/android-common.sh ] && [ -x /var/local/kairos/container-enter ]; then
		A=/var/local/kairos
	else
		A=/mnt/base-us/android
	fi
fi
case "$A" in /*) ;; *) echo 'A must be an absolute path' >&2; exit 1 ;; esac
A=${A%/}
[ -n "$A" ] && [ "$A" != / ] || { echo 'A must not be /' >&2; exit 1; }
RUN=$A/run
if [ -n "${ANDROID_IMAGES_DIR:-}" ]; then
	IMAGES=$ANDROID_IMAGES_DIR
elif [ -r "$A/images.dir" ]; then
	IFS= read -r IMAGES <"$A/images.dir"
else
	IMAGES=$A
fi
IMAGES=${IMAGES%/}
case "$IMAGES" in /*) ;; *) echo 'IMAGES must be an absolute path' >&2; exit 1 ;; esac
[ -n "$IMAGES" ] && [ "$IMAGES" != / ] || { echo 'IMAGES must not be /' >&2; exit 1; }

# Low-overhead monotonic milestones shared by the boot and app test shells.
android_phase() {
    read -r phase_uptime phase_idle </proc/uptime
    printf '%s\t%s\n' "$phase_uptime" "$2" >>"$1/startup-phases.tsv"
}

process_start_time() {
	[ -r "/proc/$1/stat" ] || return 1
	IFS= read -r proc_stat 2>/dev/null <"/proc/$1/stat" || return 1
	# comm can contain spaces and parentheses; field 22 is field 20 after it.
	proc_fields=${proc_stat##*) }
	set -- $proc_fields
	[ "$#" -ge 20 ] || return 1
	shift 19
	printf '%s\n' "$1"
}

container_process() {
	[ -r "$RUN/init.identity" ] || return 1
	read -r pid started <"$RUN/init.identity" || return 1
	case "$pid:$started" in *[!0-9:]*|:*|*:) return 1 ;; esac
	[ "$pid" -gt 1 ] || return 1
	[ "$(process_start_time "$pid")" = "$started" ] || return 1
	[ "$(readlink "/proc/$pid/ns/pid")" != "$(readlink /proc/1/ns/pid)" ] || return 1
	[ "$(readlink "/proc/$pid/ns/mnt")" != "$(readlink /proc/1/ns/mnt)" ] || return 1
	# The namespace init must be PID 1, not a child or a host process.
	ns_pid=
	while read -r key values; do
		if [ "$key" = NSpid: ]; then
			set -- $values
			for ns_pid; do :; done
			break
		fi
	done 2>/dev/null <"/proc/$pid/status"
	[ "$ns_pid" = 1 ] || return 1
	kill -0 "$pid" 2>/dev/null
}

container_running() {
	container_process || return 1
	# A pivoted namespace root is rendered as "/" by procfs outside that mount
	# tree. Compare the actual device/inode, never accept a bare path string.
	expected_root=$(busybox stat -L -c '%d:%i' "$A/root" 2>/dev/null) || return 1
	actual_root=$(busybox stat -L -c '%d:%i' "/proc/$pid/root" 2>/dev/null) || return 1
	[ "$actual_root" = "$expected_root" ]
}

loop_device_path() {
	case "$1" in
	/dev/loop/*)
		[ -b "$1" ] && { printf '%s\n' "$1"; return 0; } ;;
	/dev/loop[0-9]*)
		if [ -b "$1" ]; then printf '%s\n' "$1"; return 0; fi
		loop_alt=/dev/loop/${1#/dev/loop}
		[ -b "$loop_alt" ] && { printf '%s\n' "$loop_alt"; return 0; } ;;
	loop[0-9]*)
		if [ -b "/dev/$1" ]; then printf '/dev/%s\n' "$1"; return 0; fi
		loop_alt=/dev/loop/${1#loop}
		[ -b "$loop_alt" ] && { printf '%s\n' "$loop_alt"; return 0; } ;;
	esac
	return 1
}

find_free_loop() {
	if free_loop=$(busybox losetup -f 2>/dev/null) && free_loop=$(loop_device_path "$free_loop"); then
		printf '%s\n' "$free_loop"
		return 0
	fi
	for loop_cand in /dev/loop/* /dev/loop[0-9]*; do
		[ -b "$loop_cand" ] || continue
		loop_idx=${loop_cand##*/}
		loop_idx=${loop_idx#loop}
		case "$loop_idx" in ''|*[!0-9]*) continue ;; esac
		[ ! -e "/sys/block/loop$loop_idx/loop/backing_file" ] || continue
		printf '%s\n' "$loop_cand"
		return 0
	done
	return 1
}

fb_geometry() {
	FB_STRIDE=${KINDLE_FB_STRIDE:-}
	FB_HEIGHT=${KINDLE_FB_HEIGHT:-}
	if [ -z "$FB_STRIDE" ] && [ -r /sys/class/graphics/fb0/stride ]; then
		IFS= read -r FB_STRIDE </sys/class/graphics/fb0/stride || FB_STRIDE=
	fi
	if [ -z "$FB_HEIGHT" ] && [ -r /sys/class/graphics/fb0/modes ]; then
		IFS= read -r fb_mode </sys/class/graphics/fb0/modes || fb_mode=
		fb_mode=${fb_mode#*x}
		fb_mode=${fb_mode%%[!0-9]*}
		FB_HEIGHT=$fb_mode
	fi
	if [ -z "$FB_HEIGHT" ] && [ -r /sys/class/graphics/fb0/virtual_size ]; then
		IFS=, read -r fb_vw fb_vh </sys/class/graphics/fb0/virtual_size || fb_vh=
		case "$fb_vh" in ''|*[!0-9]*) ;; *) FB_HEIGHT=$((fb_vh / 2)) ;; esac
	fi
	case "$FB_STRIDE" in ''|*[!0-9]*) FB_STRIDE=5088 ;; esac
	case "$FB_HEIGHT" in ''|*[!0-9]*) FB_HEIGHT=1696 ;; esac
	FB_BYTES=$((FB_STRIDE * FB_HEIGHT))
}

image_backing_matches() {
	backing_path=$1
	target_image=$2
	[ "$backing_path" = "$target_image" ] && return 0
	# On Linux 4.9, a loop created inside a private mount namespace that later
	# exits can report its backing_file relative to the backing mount's root
	# (e.g. /android/system.img for /mnt/base-us/android/system.img).
	case "$target_image" in
	/mnt/base-us/*)
		[ "$backing_path" = "${target_image#/mnt/base-us}" ] && return 0 ;;
	esac
	return 1
}

detach_images() {
	# Match the full backing filename, never a substring or a host loop device.
	for loop_file in /sys/block/loop*/loop/backing_file; do
		[ -r "$loop_file" ] || continue
		IFS= read -r backing <"$loop_file" || continue
		if image_backing_matches "$backing" "$IMAGES/system.img" ||
			image_backing_matches "$backing" "$IMAGES/data.img"; then
			loop_name=${loop_file#/sys/block/}
			loop_name=${loop_name%%/*}
			loop_dev=$(loop_device_path "$loop_name") || loop_dev="/dev/$loop_name"
			busybox losetup -d "$loop_dev" || return 1
		fi
	done
}

# The native framework job runs `chgrp -R javausers /var/local` and
# `chmod -R g=u /var/local` on every start (/etc/upstart/framework.conf), at
# boot and whenever a session restarts the Kindle UI. Android init then skips
# its group-writable config as insecure, and javausers could modify root-run
# scripts. Undo it for an install under /var/local. Never follow symlinks:
# root/ links such as etc -> /system/etc would resolve to host paths.
android_install_sanitize() {
	case "$A" in /var/local/*) ;; *) return 0 ;; esac
	find "$A" -xdev \( -type f -o -type d \) \( -perm -0020 -o -perm -0002 -o -perm -2000 \) \
		-exec chmod g-w,o-w,g-s {} + || return 1
	sanitize_gid=$(awk -F: '$1 == "javausers" {print $3; exit}' /etc/group)
	case "$sanitize_gid" in ''|0|*[!0-9]*) return 0 ;; esac
	# The original groups match the owners (root:root, system:system).
	find "$A" -xdev \( -type f -o -type d \) -group "$sanitize_gid" |
		while IFS= read -r sanitize_path; do
			chgrp "$(busybox stat -c %u "$sanitize_path")" "$sanitize_path" || return 1
		done
}
