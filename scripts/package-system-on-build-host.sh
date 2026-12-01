#!/bin/sh
# Package the complete system.img of a finished kindle-eng or kindle_pw5-eng
# build for android-system-install.sh. No userdata. Output:
# ~/aosp/pkg/system-full/ (kindle) or ~/aosp/pkg-pw5/system-full/ (kindle_pw5).
#
#   KAIROS_PRODUCT=kindle|kindle_pw5 scripts/package-system-on-build-host.sh [host]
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
OUT=$HOME/aosp/$2/system-full
mkdir -p "$OUT"
gzip -c "$PRODUCT/system.img" >"$OUT/system.img.gz.tmp"
mv "$OUT/system.img.gz.tmp" "$OUT/system.img.gz"
raw=$(sha256sum "$PRODUCT/system.img")
gz=$(sha256sum "$OUT/system.img.gz")
printf '%s  system.img.gz\n%s  system.img\n' "${gz%% *}" "${raw%% *}" >"$OUT/SHA256SUMS"
cat "$OUT/SHA256SUMS"
ls -lh "$OUT/system.img.gz"
EOF
