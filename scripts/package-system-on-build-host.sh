#!/bin/sh
# Package the complete system.img of a finished kindle build for
# android-system-install.sh. No userdata. Output: ~/aosp/pkg/system-full/.
set -e
HOST=${1:-${KAIROS_BUILD_HOST:?Set KAIROS_BUILD_HOST or pass a build host}}
ssh "$HOST" sh -s <<'EOF'
set -e
PRODUCT=$HOME/aosp/out/src/target/product/kindle
OUT=$HOME/aosp/pkg/system-full
mkdir -p "$OUT"
gzip -c "$PRODUCT/system.img" >"$OUT/system.img.gz.tmp"
mv "$OUT/system.img.gz.tmp" "$OUT/system.img.gz"
raw=$(sha256sum "$PRODUCT/system.img")
gz=$(sha256sum "$OUT/system.img.gz")
printf '%s  system.img.gz\n%s  system.img\n' "${gz%% *}" "${raw%% *}" >"$OUT/SHA256SUMS"
cat "$OUT/SHA256SUMS"
ls -lh "$OUT/system.img.gz"
EOF
