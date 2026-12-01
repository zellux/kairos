#!/bin/sh
# Incremental runtime kit; no userdata or whole-image transfer.
set -e
HOST=${1:-${KAIROS_BUILD_HOST:?Set KAIROS_BUILD_HOST or pass a build host}}
ssh "$HOST" python3 - aosp/out/src/target/product/kindle/system/app/Kairos/Kairos.apk \
    <"$(dirname "$0")/verify-launcher-apk.py"
ssh "$HOST" sh -s <<'EOF'
set -e
PRODUCT=$HOME/aosp/out/src/target/product/kindle
PKG=$HOME/aosp/pkg
mkdir -p "$PKG"
STAGE=$(mktemp -d "$PKG/runtime.XXXXXX")
cd "$PRODUCT"
# Java-only builds do not regenerate root/init.container.rc. Refuse a stale
# service table instead of silently shipping jars with missing init services.
cmp "$HOME/aosp/src/device/wereader/kindle/init.container.rc" root/init.container.rc || {
    echo 'Stale init.container.rc: rebuild ramdisk before packaging runtime' >&2
    exit 1
}
set -- root/.android_container root/init.container.rc root/fstab.kindle root/sbin/healthd system/build.prop \
    system/lib/hw/gralloc.kindle.so system/lib/egl/libGLES_android.so \
    system/lib/libEGL.so system/lib/libpixelflinger.so system/lib/libETC1.so \
    system/lib/libandroid_runtime.so system/lib/libinputflinger.so system/lib/libsurfaceflinger.so \
    system/lib/libart.so \
    system/bin/installd \
    system/bin/audioserver system/bin/lmkd system/bin/netd system/bin/vold system/bin/sdcard \
    system/bin/keystore system/bin/gatekeeperd \
    system/etc/netd-container.sh \
    system/etc/permissions/android.software.app_widgets.xml \
    system/etc/permissions/android.hardware.ethernet.xml \
    system/usr/idc/pt_mt.idc \
    system/bin/kindle_graphics_test system/bin/kindle_surface_test \
    system/bin/kindle_zygote_test system/bin/kindle_tap_test system/framework/kindle_framework_probe.jar \
    system/framework/kindle_reader_controls.jar \
    system/app/Kairos/Kairos.apk \
    system/framework/services.jar
sha256sum "$@" >"$STAGE/RUNTIME_SHA256SUMS"
tar --owner=0 --group=0 -cf "$STAGE/update.tar" "$@"
cp system/bin/kindle_container_enter "$STAGE/container-enter"
cp system/bin/kindle_input_test "$STAGE/kindle-input-test"
cp system/bin/kindle_loop_cache "$STAGE/kindle-loop-cache"
cp system/framework/kindle_framework_probe.jar "$STAGE/kindle-launch-probe.jar"
chmod 0755 "$STAGE/container-enter" "$STAGE/kindle-input-test" "$STAGE/kindle-loop-cache"
chmod 0644 "$STAGE/kindle-launch-probe.jar"
cd "$STAGE"
sha256sum container-enter kindle-input-test kindle-loop-cache kindle-launch-probe.jar >>RUNTIME_SHA256SUMS
tar --owner=0 --group=0 -rf update.tar container-enter kindle-input-test kindle-loop-cache kindle-launch-probe.jar RUNTIME_SHA256SUMS
gzip -c update.tar >"$PKG/runtime-update.tgz.tmp"
mv "$PKG/runtime-update.tgz.tmp" "$PKG/runtime-update.tgz"
cd "$PKG"
sha256sum runtime-update.tgz >runtime-update.sha256
ls -lh runtime-update.tgz
EOF
