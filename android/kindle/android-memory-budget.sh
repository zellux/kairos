#!/bin/sh
# Select only a local cgroup budget; never change host VM or swap settings.
android_memory_budget() {
    budget_mode=$1
    budget_available=$2
    budget_request=$3
    case "$budget_available" in ''|*[!0-9]*) return 1 ;; esac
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
    budget_required=$(((budget_mb + 64) * 1024))
    [ "$budget_available" -ge "$budget_required" ] || {
        echo "insufficient host headroom: need ${budget_required} KiB for ${budget_mb} MiB Android + 64 MiB reserve" >&2
        return 1
    }
    memory_limit=$((budget_mb * 1024 * 1024))
    memsw_limit=$(((budget_mb + 64) * 1024 * 1024))
}

# The normal reader/launcher workflows have only been validated at >=384 MiB.
# Diagnostic framework-only boots can continue to use the 320 MiB policy.
android_reader_memory_budget() {
    android_memory_budget --boot "$1" "$2" || return 1
    [ "$budget_mb" -ge 384 ] || {
        echo 'Reading sessions require at least 384 MiB without reducing the host reserve' >&2
        return 1
    }
}

android_memory_oom_free() {
    [ -r "$1/memory.oom_control" ] || return 1
    oom_count=$(awk '$1=="oom_kill" {print $2}' "$1/memory.oom_control") || return 1
    [ "$oom_count" = 0 ]
}
