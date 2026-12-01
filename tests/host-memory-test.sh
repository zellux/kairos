#!/bin/sh
# Unprivileged: host-wide memory settings are journaled, applied only by
# policy and restored exactly once. Prefix assignments on function calls may
# persist in POSIX sh, so policy variables are scoped with subshells.
set -eu
DIR=$(CDPATH= cd "$(dirname "$0")/../host/kindle" && pwd)
. "$DIR/android-memory-budget.sh"
. "$DIR/android-host-memory.sh"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
echo 0 >"$T/overcommit"
host_overcommit_read() { IFS= read -r host_vm_value <"$T/overcommit"; }
host_overcommit_write() { echo "$1" >>"$T/writes"; printf '%s\n' "$1" >"$T/overcommit"; }
fail() { echo "FAIL: $1"; exit 1; }

mkdir "$T/s1"
( export ANDROID_HOST_MEMTOTAL_KIB=485604; host_overcommit_apply "$T/s1" )
[ "$(cat "$T/overcommit")" = 1 ] && [ "$(cat "$T/s1/overcommit.original")" = 0 ] || fail 'low-RAM apply'
host_overcommit_restore "$T/s1"
host_overcommit_restore "$T/s1"
[ "$(cat "$T/overcommit")" = 0 ] && [ "$(tr '\n' ' ' <"$T/writes")" = '1 0 ' ] || fail 'restore once'

mkdir "$T/s2"
( export ANDROID_HOST_MEMTOTAL_KIB=1000000; host_overcommit_apply "$T/s2" )
[ "$(cat "$T/overcommit")" = 0 ] && [ ! -e "$T/s2/overcommit.original" ] || fail 'standard profile changed'
( export ANDROID_HOST_MEMTOTAL_KIB=1000000 ANDROID_HOST_OVERCOMMIT=always; host_overcommit_apply "$T/s2" )
[ "$(cat "$T/overcommit")" = 1 ] || fail 'explicit always'
host_overcommit_restore "$T/s2"
[ "$(cat "$T/overcommit")" = 0 ] || fail 'explicit restore'

mkdir "$T/s3"
( export ANDROID_HOST_MEMTOTAL_KIB=485604 ANDROID_HOST_OVERCOMMIT=keep; host_overcommit_apply "$T/s3" )
[ ! -e "$T/s3/overcommit.original" ] || fail 'keep changed setting'
if ( export ANDROID_HOST_OVERCOMMIT=bogus; host_overcommit_apply "$T/s3" 2>/dev/null ); then fail 'invalid mode'; fi

# An already-permissive host has nothing to restore.
echo 1 >"$T/overcommit"
mkdir "$T/s4"
( export ANDROID_HOST_MEMTOTAL_KIB=485604; host_overcommit_apply "$T/s4" )
[ ! -e "$T/s4/overcommit.original" ] || fail 'journaled mode 1'
host_overcommit_restore "$T/s4"
[ "$(cat "$T/overcommit")" = 1 ] || fail 'mode 1 restored'

# A corrupt journal is refused rather than written to the kernel.
echo 7 >"$T/s4/overcommit.original"
if host_overcommit_restore "$T/s4"; then fail 'corrupt journal accepted'; fi
echo 'PASS: overcommit is journaled, policy-gated and restored once'
