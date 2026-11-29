#!/bin/sh
# Shared host-side state checks. Never signal a PID on the strength of a stale
# pidfile: also verify its start time, namespaces, and chroot.
A=${A:-/mnt/base-us/android}
case "$A" in /*) ;; *) echo 'A must be an absolute path' >&2; exit 1 ;; esac
A=${A%/}
[ -n "$A" ] && [ "$A" != / ] || { echo 'A must not be /' >&2; exit 1; }
RUN=$A/run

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

detach_images() {
	# Match the full backing filename, never a substring or a host loop device.
	for loop_file in /sys/block/loop*/loop/backing_file; do
		[ -r "$loop_file" ] || continue
		IFS= read -r backing <"$loop_file" || continue
		case "$backing" in
		"$A/system.img"|"$A/data.img")
			loop_name=${loop_file#/sys/block/}
			loop_name=${loop_name%%/*}
			busybox losetup -d "/dev/$loop_name" || return 1
			;;
		esac
	done
}
