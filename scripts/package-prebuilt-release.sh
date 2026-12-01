#!/bin/sh
# Assemble a self-contained Kairos 0.1 prebuilt release bundle for a Kindle target.
# Runs on the developer machine; pulls fresh AOSP outputs from the build host and
# packages local host scripts/assets alongside pinned slirp4netns.
#
#   scripts/package-prebuilt-release.sh [--allow-dirty] [--target colorsoft|pw5] OUTPUT_DIRECTORY [build-host]
set -eu

ALLOW_DIRTY=0
TARGET=colorsoft
while [ "$#" -gt 0 ]; do
    case "$1" in
        --allow-dirty) ALLOW_DIRTY=1; shift ;;
        --target)
            [ "$#" -ge 2 ] || { echo 'Missing value for --target' >&2; exit 1; }
            TARGET=$2
            shift 2 ;;
        --*) echo "Unknown option: $1" >&2; exit 1 ;;
        *) break ;;
    esac
done

case "$TARGET" in
    colorsoft)
        PRODUCT_NAME=kindle
        PKG_DIR=pkg
        TARGET_DESC='Kindle Colorsoft (SeaBreeze/Bellatrix4, 1272x1696, armv7l, firmware 5.19.5, kernel 5.15.41-lab126)'
        ;;
    pw5)
        PRODUCT_NAME=kindle_pw5
        PKG_DIR=pkg-pw5
        TARGET_DESC='Kindle Paperwhite 5 (M2L3EK/Malbec/Bellatrix, 1236x1648, armv7l, firmware 5.19.2, kernel 4.9.77-lab126)'
        ;;
    *) echo "Unsupported --target: $TARGET (expected colorsoft or pw5)" >&2; exit 1 ;;
esac

OUT=${1:?usage: package-prebuilt-release.sh [--allow-dirty] [--target colorsoft|pw5] OUTPUT_DIRECTORY [build-host]}
HOST=${2:-${KAIROS_BUILD_HOST:?Set KAIROS_BUILD_HOST or pass a build host}}

SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
REPO_ROOT=$(CDPATH= cd "$SCRIPT_DIR/.." && pwd)
SLIRP_SHA256=2ad03ac074257a451d530e98755518e07ece67ed0a3f8bca23879c0bc2211e4c

if [ "$ALLOW_DIRTY" != 1 ]; then
    if [ -n "$(git -C "$REPO_ROOT" status --porcelain --untracked-files=no)" ]; then
        echo 'Refusing to package from a dirty tracked working tree; commit first or pass --allow-dirty' >&2
        exit 1
    fi
fi

COMMIT_FULL=$(git -C "$REPO_ROOT" rev-parse HEAD)
COMMIT_SHORT=$(git -C "$REPO_ROOT" rev-parse --short=7 HEAD)
BUNDLE_NAME="kairos-0.1-dev-${COMMIT_SHORT}-${TARGET}"

mkdir -p "$OUT"
OUT=$(CDPATH= cd "$OUT" && pwd)

echo "Verifying Kairos.apk and build host outputs on $HOST ($PRODUCT_NAME)..."
ssh "$HOST" python3 - "aosp/out/src/target/product/$PRODUCT_NAME/system/app/Kairos/Kairos.apk" \
    <"$SCRIPT_DIR/verify-launcher-apk.py"

BUILD_FINGERPRINT=$(ssh "$HOST" sh -s "$PRODUCT_NAME" <<'EOF'
set -eu
PRODUCT=$HOME/aosp/out/src/target/product/$1
cmp "$HOME/aosp/src/device/wereader/kindle/init.container.rc" "$PRODUCT/root/init.container.rc" || {
    echo 'Stale root/init.container.rc: rebuild ramdisk first' >&2
    exit 1
}
for artifact in \
    "$PRODUCT/system/app/Kairos/Kairos.apk" \
    "$PRODUCT/system/framework/kindle_reader_controls.jar" \
    "$PRODUCT/system/framework/kindle_framework_probe.jar" \
    "$PRODUCT/system/framework/services.jar" \
    "$PRODUCT/system/lib/libart.so" \
    "$PRODUCT/system/lib/hw/gralloc.kindle.so"; do
    [ -s "$artifact" ] || { echo "Missing build artifact: $artifact" >&2; exit 1; }
    if [ "$artifact" -nt "$PRODUCT/system.img" ]; then
        echo "Stale system.img: older than $artifact (rebuild systemimage first)" >&2
        exit 1
    fi
done
cat "$PRODUCT/build_fingerprint.txt"
EOF
)

echo "Packaging build host images on $HOST ($PRODUCT_NAME)..."
KAIROS_PRODUCT="$PRODUCT_NAME" "$SCRIPT_DIR/package-on-build-host.sh" "$HOST"

echo "Ensuring pinned slirp4netns v1.3.6 is available on $HOST..."
if ! ssh "$HOST" sh -s "$SLIRP_SHA256" <<'EOF'
set -eu
SLIRP=$HOME/aosp/pkg/slirp4netns-v1.3.6/slirp4netns-armv7l
[ -x "$SLIRP" ] && printf '%s  %s\n' "$1" "$SLIRP" | sha256sum -c - >/dev/null 2>&1
EOF
then
    "$SCRIPT_DIR/fetch-slirp-on-build-host.sh" "$HOST"
fi

STAGE_ROOT=$(mktemp -d)
trap 'rm -rf "$STAGE_ROOT"' EXIT
BUNDLE_DIR="$STAGE_ROOT/$BUNDLE_NAME"
mkdir -p "$BUNDLE_DIR"

echo "Packaging local Kindle host scripts ($TARGET)..."
"$SCRIPT_DIR/package-reader-host.sh" --target "$TARGET" "$BUNDLE_DIR"

echo "Fetching verified build artifacts from $HOST ($PKG_DIR)..."
ssh "$HOST" "tar --owner=0 --group=0 -C ~/aosp/$PKG_DIR -cf - \
    root.tgz system.img.gz data.img.gz \
    container-enter kindle-input-test kindle-loop-cache kindle-launch-probe.jar \
    SHA256SUMS images.sha256" | tar -C "$BUNDLE_DIR" -xf -

ssh "$HOST" 'cat ~/aosp/pkg/slirp4netns-v1.3.6/slirp4netns-armv7l' >"$BUNDLE_DIR/slirp4netns"
chmod 0755 "$BUNDLE_DIR/slirp4netns" "$BUNDLE_DIR/container-enter" \
    "$BUNDLE_DIR/kindle-input-test" "$BUNDLE_DIR/kindle-loop-cache"
chmod 0644 "$BUNDLE_DIR/kindle-launch-probe.jar"

(cd "$BUNDLE_DIR" && shasum -a 256 -c SHA256SUMS)
printf '%s  %s\n' "$SLIRP_SHA256" "$BUNDLE_DIR/slirp4netns" | shasum -a 256 -c -
(cd "$BUNDLE_DIR" && shasum -a 256 -c reader-host-update.sha256)

cp "$REPO_ROOT/host/install-prebuilt.sh" "$BUNDLE_DIR/install-prebuilt.sh"
chmod 0755 "$BUNDLE_DIR/install-prebuilt.sh"

cat >"$BUNDLE_DIR/MANIFEST.txt" <<EOF
Kairos prebuilt development bundle
version: 0.1-dev
git_commit: $COMMIT_FULL
target_device: $TARGET_DESC
build_fingerprint: $BUILD_FINGERPRINT
aosp_upstream: android-7.1.2_r39 (https://android.googlesource.com/platform/manifest)
slirp4netns_upstream: v1.3.6 armv7l (https://github.com/rootless-containers/slirp4netns/releases/tag/v1.3.6)
slirp4netns_sha256: $SLIRP_SHA256
EOF
chmod 0644 "$BUNDLE_DIR/MANIFEST.txt"

(
    cd "$BUNDLE_DIR"
    shasum -a 256 \
        install-prebuilt.sh \
        MANIFEST.txt \
        root.tgz \
        system.img.gz \
        data.img.gz \
        container-enter \
        kindle-input-test \
        kindle-loop-cache \
        kindle-launch-probe.jar \
        slirp4netns \
        reader-host-update.tgz \
        reader-host-update.sha256 \
        images.sha256 >SHA256SUMS
    shasum -a 256 -c SHA256SUMS >/dev/null
)

ARCHIVE="$OUT/$BUNDLE_NAME.tar.gz"
COPYFILE_DISABLE=1 tar -C "$STAGE_ROOT" -czf "$ARCHIVE.tmp" "$BUNDLE_NAME"
mv "$ARCHIVE.tmp" "$ARCHIVE"

(
    cd "$OUT"
    shasum -a 256 "$BUNDLE_NAME.tar.gz" >"$BUNDLE_NAME.tar.gz.sha256"
    cat "$BUNDLE_NAME.tar.gz.sha256"
)
ls -lh "$ARCHIVE"
