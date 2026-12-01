#!/bin/sh
# Root-only Linux integration, in a private mount namespace/container.
# Allocates one loop backed by its own temporary image; never uses a host image.
set -eu
BIN=${1:?compiled host kindle_loop_cache required}
[ "$(id -u)" = 0 ]
T=$(mktemp -d "${LOOP_TEST_ROOT:-/tmp}/wereader-loop-test.XXXXXX")
test_loop=
mounted=0
cleanup() {
    [ "$mounted" = 0 ] || umount "$T/mnt"
    [ -z "$test_loop" ] || losetup -d "$test_loop"
    rm -rf "$T"
}
trap cleanup EXIT
truncate -s 32M "$T/image"
mkfs.ext4 -q -F "$T/image"
mkdir "$T/mnt"
test_loop=$(losetup -f --show "$T/image")
mount "$test_loop" "$T/mnt"
mounted=1
printf 'before-direct-io\n' >"$T/mnt/check"
sync
cp "$T/image" "$T/wrong-image"
if "$BIN" --direct "$test_loop" "$T/wrong-image"; then
    echo 'FAIL: accepted wrong backing inode'; exit 1
fi
"$BIN" --inspect "$test_loop" "$T/image"
"$BIN" --direct "$test_loop" "$T/image"
[ "$(cat "$T/mnt/check")" = before-direct-io ]
printf 'after-direct-io\n' >"$T/mnt/check"
sync
umount "$T/mnt"
mounted=0
mount -o ro "$test_loop" "$T/mnt"
mounted=1
[ "$(cat "$T/mnt/check")" = after-direct-io ]
umount "$T/mnt"
mounted=0
losetup -d "$test_loop"
test_loop=
test_loop=$(losetup -r -f --show "$T/image")
mount -o ro "$test_loop" "$T/mnt"
mounted=1
"$BIN" --direct "$test_loop" "$T/image"
[ "$(cat "$T/mnt/check")" = after-direct-io ]
echo 'PASS: verified inode, live direct-I/O transition and filesystem write/read integrity'
