#!/bin/sh
# Build AOSP 7.1.1 servicemanager + bctest as static armv7 binaries speaking the
# 64-bit binder protocol (v8), which is all the Kindle's 5.15 kernel supports.
# Note: no -DBINDER_IPC_32BIT, i.e. TARGET_USES_64_BIT_BINDER=true.
set -e
ZIG=${ZIG:-zig}
cd "$(dirname "$0")"
mkdir -p out
CC="$ZIG cc -target arm-linux-musleabihf -mcpu=cortex_a7 -static -Os -s"
CFLAGS="-Icompat -include linux/types.h -include stdint.h -include sys/types.h -Wall -Wno-unused-parameter -D__unused=__attribute__((unused)) -D__packed=__attribute__((packed))"
$CC $CFLAGS -o out/servicemanager aosp/service_manager.c aosp/binder.c compat/selinux_stub.c
$CC $CFLAGS -o out/bctest aosp/bctest.c aosp/binder.c
# bcping reuses bctest's svcmgr_lookup/svcmgr_publish; rename bctest's main away.
$CC $CFLAGS -c -o out/bctest-lib.o aosp/bctest.c -Dmain=bctest_main
$CC $CFLAGS -Iaosp -o out/bcping test/bcping.c aosp/binder.c out/bctest-lib.o
