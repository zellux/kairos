#!/bin/sh
# Small graphics-only update kit. Never includes userdata or a full image.
set -e
HOST=${1:-${KAIROS_BUILD_HOST:?Set KAIROS_BUILD_HOST or pass a build host}}
ssh "$HOST" sh -s <<'EOF'
set -e
PRODUCT=$HOME/aosp/out/src/target/product/kindle
PKG=$HOME/aosp/pkg
mkdir -p "$PKG"
STAGE=$(mktemp -d "$PKG/graphics.XXXXXX")
cd "$PRODUCT"
set -- root/init.container.rc system/build.prop \
    system/lib/hw/gralloc.kindle.so system/lib/egl/libGLES_android.so \
    system/lib/libEGL.so system/lib/libpixelflinger.so system/lib/libETC1.so \
    system/bin/kindle_graphics_test system/bin/kindle_surface_test
sha256sum "$@" >"$STAGE/GRAPHICS_SHA256SUMS"
tar --owner=0 --group=0 -cf "$STAGE/update.tar" "$@"
tar --owner=0 --group=0 -rf "$STAGE/update.tar" -C "$STAGE" GRAPHICS_SHA256SUMS
gzip -c "$STAGE/update.tar" >"$PKG/graphics-update.tgz.tmp"
mv "$PKG/graphics-update.tgz.tmp" "$PKG/graphics-update.tgz"
cd "$PKG"
sha256sum graphics-update.tgz >graphics-update.sha256
ls -lh graphics-update.tgz
EOF
