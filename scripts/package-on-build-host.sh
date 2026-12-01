#!/bin/sh
# Package an already completed kindle-eng or kindle_pw5-eng build. Run locally,
# not on Kindle. All images are read on the build host from AOSP output.
# userdata.img is the initial build image, never the Kindle installation's
# populated data.img.
#
#   KAIROS_PRODUCT=kindle|kindle_pw5 scripts/package-on-build-host.sh [host]
set -e
HOST=${1:-${KAIROS_BUILD_HOST:?Set KAIROS_BUILD_HOST or pass a build host}}
PRODUCT_NAME=${KAIROS_PRODUCT:-kindle}
case "$PRODUCT_NAME" in
    kindle) PKG_DIR=pkg ;;
    kindle_pw5) PKG_DIR=pkg-pw5 ;;
    *) echo "Unsupported KAIROS_PRODUCT: $PRODUCT_NAME" >&2; exit 1 ;;
esac
ssh "$HOST" sh -s "$PRODUCT_NAME" "$PKG_DIR" <<'EOF'
set -e
PRODUCT=$HOME/aosp/out/src/target/product/$1
PKG=$HOME/aosp/$2
mkdir -p "$PKG"
[ -f "$PRODUCT/root/.android_container" ]
[ -f "$PRODUCT/root/init.container.rc" ]
# Files in the build directory belong to builder; the container ramdisk must
# belong to root, just like the cpio produced by mkbootfs.
tar --owner=0 --group=0 -C "$PRODUCT" -czf "$PKG/root.tgz.tmp" root
gzip -c "$PRODUCT/system.img" >"$PKG/system.img.gz.tmp"
gzip -c "$PRODUCT/userdata.img" >"$PKG/data.img.gz.tmp"
mv "$PKG/root.tgz.tmp" "$PKG/root.tgz"
mv "$PKG/system.img.gz.tmp" "$PKG/system.img.gz"
mv "$PKG/data.img.gz.tmp" "$PKG/data.img.gz"
cp "$PRODUCT/system/bin/kindle_container_enter" "$PKG/container-enter.tmp"
chmod 0755 "$PKG/container-enter.tmp"
mv "$PKG/container-enter.tmp" "$PKG/container-enter"
cp "$PRODUCT/system/bin/kindle_input_test" "$PKG/kindle-input-test"
cp "$PRODUCT/system/bin/kindle_loop_cache" "$PKG/kindle-loop-cache"
cp "$PRODUCT/system/framework/kindle_framework_probe.jar" "$PKG/kindle-launch-probe.jar"
chmod 0755 "$PKG/kindle-input-test" "$PKG/kindle-loop-cache"
chmod 0644 "$PKG/kindle-launch-probe.jar"
cd "$PKG"
sha256sum root.tgz system.img.gz data.img.gz container-enter kindle-input-test kindle-loop-cache kindle-launch-probe.jar >SHA256SUMS
system_hash=$(sha256sum "$PRODUCT/system.img")
data_hash=$(sha256sum "$PRODUCT/userdata.img")
printf '%s  system.img\n%s  data.img\n' "${system_hash%% *}" "${data_hash%% *}" >images.sha256
ls -lh root.tgz system.img.gz data.img.gz
EOF
