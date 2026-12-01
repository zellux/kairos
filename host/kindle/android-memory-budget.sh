#!/bin/sh
# Select the Android cgroup budget. Host-wide VM settings held during a
# session live in android-host-memory.sh and are restored on recovery.
android_memory_is_lowram() {
    case "${ANDROID_MEMORY_PROFILE:-}" in
        lowram) return 0 ;;
        standard) return 1 ;;
    esac
    mem_total=${ANDROID_HOST_MEMTOTAL_KIB:-}
    if [ -z "$mem_total" ] && [ -r /proc/meminfo ]; then
        mem_total=$(awk '/^MemTotal:/ {print $2}' /proc/meminfo 2>/dev/null) || mem_total=
    fi
    case "$mem_total" in ''|*[!0-9]*) return 1 ;; esac
    [ "$mem_total" -le 600000 ]
}

android_memory_budget() {
    budget_mode=$1
    budget_available=$2
    budget_request=$3
    case "$budget_available" in ''|*[!0-9]*) return 1 ;; esac
    if android_memory_is_lowram; then
        reserve_mb=32
        case "$budget_request" in
            auto)
                budget_mb=128
                if [ "$budget_mode" = --boot ]; then
                    if [ "$budget_available" -ge 360448 ]; then budget_mb=320
                    elif [ "$budget_available" -ge 327680 ]; then budget_mb=288
                    elif [ "$budget_available" -ge 294912 ]; then budget_mb=256
                    elif [ "$budget_available" -ge 262144 ]; then budget_mb=224
                    elif [ "$budget_available" -ge 229376 ]; then budget_mb=192
                    elif [ "$budget_available" -ge 196608 ]; then budget_mb=160
                    fi
                elif [ "$budget_available" -ge 196608 ]; then
                    budget_mb=160
                fi ;;
            128|160|192|224|256|288|320)
                budget_mb=$budget_request ;;
            *) echo 'low-RAM memory budget must be auto, 128, 160, 192, 224, 256, 288 or 320 MiB' >&2; return 1 ;;
        esac
    else
        reserve_mb=64
        case "$budget_request" in
            auto)
                budget_mb=320
                if [ "$budget_mode" = --boot ]; then
                    if [ "$budget_available" -ge 491520 ]; then budget_mb=416
                    elif [ "$budget_available" -ge 458752 ]; then budget_mb=384
                    fi
                fi ;;
            320|384|416|448)
                [ "$budget_mode" = --boot ] || return 1
                budget_mb=$budget_request ;;
            *) echo 'memory budget must be auto, 320, 384, 416 or 448 MiB' >&2; return 1 ;;
        esac
    fi
    budget_required=$(((budget_mb + reserve_mb) * 1024))
    [ "$budget_available" -ge "$budget_required" ] || {
        echo "insufficient host headroom: need ${budget_required} KiB for ${budget_mb} MiB Android + ${reserve_mb} MiB reserve" >&2
        return 1
    }
    memory_limit=$((budget_mb * 1024 * 1024))
    memsw_limit=$(((budget_mb + reserve_mb) * 1024 * 1024))
}

# The normal reader/launcher workflows require >=384 MiB on 1 GiB devices
# (Colorsoft) and >=160 MiB on 512 MiB devices (Paperwhite 5 / Malbec).
android_reader_memory_budget() {
    android_memory_budget --boot "$1" "$2" || return 1
    if android_memory_is_lowram; then
        [ "$budget_mb" -ge 160 ] || {
            echo 'Low-RAM reading sessions require at least 160 MiB without reducing the host reserve' >&2
            return 1
        }
    else
        [ "$budget_mb" -ge 384 ] || {
            echo 'Reading sessions require at least 384 MiB without reducing the host reserve' >&2
            return 1
        }
    fi
}

# Low-RAM headroom once the native UI is stopped: MemAvailable plus two thirds
# of free swap. zram keeps compressed pages in RAM (typically about 3:1), so
# swapping out a page frees roughly two thirds of it.
android_memory_lowram_headroom() {
    awk '/^MemAvailable:/ {a=$2} /^SwapFree:/ {s=$2} END {if (a == "") exit 1; print a + int(s * 2 / 3)}' "${1:-/proc/meminfo}"
}

android_memory_oom_free() {
    [ -r "$1/memory.oom_control" ] || return 1
    if grep -q '^oom_kill[[:space:]]' "$1/memory.oom_control"; then
        oom_count=$(awk '$1=="oom_kill" {print $2}' "$1/memory.oom_control") || return 1
        [ "$oom_count" = 0 ]
        return $?
    fi
    # Linux 4.9 memcg v1 omits oom_kill; fail closed unless under_oom is 0.
    under_oom=$(awk '$1=="under_oom" {print $2}' "$1/memory.oom_control") || return 1
    [ "$under_oom" = 0 ]
}
