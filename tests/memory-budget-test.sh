#!/bin/sh
set -eu
. "$(dirname "$0")/../host/kindle/android-memory-budget.sh"
android_memory_budget --boot 458752 auto
[ "$memory_limit" = 402653184 ] && [ "$memsw_limit" = 469762048 ]
android_memory_budget --boot 393216 auto
[ "$memory_limit" = 335544320 ]
android_memory_budget --boot 491520 auto
[ "$memory_limit" = 436207616 ] && [ "$memsw_limit" = 503316480 ]
android_memory_budget --boot 491519 auto
[ "$memory_limit" = 402653184 ]
android_memory_budget --framework 900000 auto
[ "$memory_limit" = 335544320 ]
android_memory_budget --boot 510996 416
[ "$memory_limit" = 436207616 ] && [ "$memsw_limit" = 503316480 ]
if android_memory_budget --boot 510996 448; then echo 'FAIL: host reserve not enforced'; exit 1; fi
android_memory_budget --boot 524288 448
[ "$memory_limit" = 469762048 ] && [ "$memsw_limit" = 536870912 ]
for bad in 0 512 -1 999999999999999999999999999999 invalid; do
    if android_memory_budget --boot 900000 "$bad"; then echo 'FAIL: invalid budget accepted'; exit 1; fi
done
if android_memory_budget --preload 900000 448; then echo 'FAIL: non-boot override accepted'; exit 1; fi
if android_memory_budget --boot 393215 auto; then echo 'FAIL: low headroom accepted'; exit 1; fi
echo 'PASS: bounded Android memory budgets preserve host reserve and reject invalid overrides'

android_reader_memory_budget 458752 auto
[ "$budget_mb" = 384 ]
android_reader_memory_budget 491520 auto
[ "$budget_mb" = 416 ]
for available in 458476 458751 393216; do
    if android_reader_memory_budget "$available" auto; then echo 'FAIL: unvalidated reader fallback accepted'; exit 1; fi
done
if android_reader_memory_budget 900000 320; then echo 'FAIL: undersized reader override accepted'; exit 1; fi
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
printf 'oom_kill_disable 0\nunder_oom 0\noom_kill 0\n' >"$T/memory.oom_control"
android_memory_oom_free "$T"
for value in 1 invalid ''; do
    printf 'oom_kill %s\n' "$value" >"$T/memory.oom_control"
    if android_memory_oom_free "$T"; then echo 'FAIL: failed or unavailable OOM state accepted'; exit 1; fi
done
rm "$T/memory.oom_control"
if android_memory_oom_free "$T"; then echo 'FAIL: missing OOM state accepted'; exit 1; fi
printf 'oom_kill_disable 0\nunder_oom 0\n' >"$T/memory.oom_control"
android_memory_oom_free "$T"
printf 'oom_kill_disable 0\nunder_oom 1\n' >"$T/memory.oom_control"
if android_memory_oom_free "$T"; then echo 'FAIL: under_oom=1 accepted on Linux 4.9 memcg'; exit 1; fi
echo 'PASS: reader minimum preserves host reserve and OOM checks fail closed'

# 512 MiB device profile (Paperwhite 5 / Malbec) preserves 32 MiB host reserve.
ANDROID_HOST_MEMTOTAL_KIB=485604 android_memory_budget --boot 208904 auto
[ "$budget_mb" = 160 ] && [ "$memory_limit" = 167772160 ]
ANDROID_HOST_MEMTOTAL_KIB=485604 android_memory_budget --boot 240000 auto
[ "$budget_mb" = 192 ] && [ "$memory_limit" = 201326592 ]
ANDROID_HOST_MEMTOTAL_KIB=485604 android_reader_memory_budget 208904 auto
[ "$budget_mb" = 160 ]
if ANDROID_HOST_MEMTOTAL_KIB=485604 android_reader_memory_budget 180000 auto; then
    echo 'FAIL: low-RAM reader below 160 MiB accepted'; exit 1
fi
ANDROID_HOST_MEMTOTAL_KIB=485604 android_memory_budget --boot 327680 auto
[ "$budget_mb" = 288 ] && [ "$memsw_limit" = 335544320 ]
ANDROID_HOST_MEMTOTAL_KIB=485604 android_memory_budget --boot 360448 auto
[ "$budget_mb" = 320 ]
ANDROID_HOST_MEMTOTAL_KIB=485604 android_memory_budget --boot 327679 auto
[ "$budget_mb" = 256 ]
T2=$(mktemp)
printf 'MemTotal: 485604 kB\nMemAvailable: 275772 kB\nSwapFree: 92492 kB\n' >"$T2"
[ "$(android_memory_lowram_headroom "$T2")" = 337433 ]
printf 'MemTotal: 485604 kB\n' >"$T2"
if android_memory_lowram_headroom "$T2" >/dev/null; then echo 'FAIL: missing MemAvailable accepted'; exit 1; fi
rm -f "$T2"
echo 'PASS: low-RAM 512 MiB profile enforces 32 MiB reserve and 160 MiB reader minimum'
