#!/bin/sh
# Host-only release. Install a matching runtime-update.tgz separately while stopped.
#
#   scripts/package-reader-host.sh [--target colorsoft|pw5] OUTPUT_DIRECTORY
set -eu
REPO_ROOT=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
TARGET=colorsoft
if [ "${1:-}" = --target ]; then
    [ "$#" -ge 3 ] || { echo 'usage: package-reader-host.sh [--target colorsoft|pw5] OUTPUT_DIRECTORY' >&2; exit 1; }
    TARGET=$2
    shift 2
fi
case "$TARGET" in
    colorsoft) BRANDING=$REPO_ROOT/branding ;;
    pw5) BRANDING=$REPO_ROOT/branding/pw5 ;;
    *) echo "Unsupported --target: $TARGET" >&2; exit 1 ;;
esac
OUT=${1:?usage: package-reader-host.sh [--target colorsoft|pw5] OUTPUT_DIRECTORY}
mkdir -p "$OUT"
OUT=$(CDPATH= cd "$OUT" && pwd)
STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT
cp "$REPO_ROOT"/host/kindle/*.sh "$STAGE/"
cp "$REPO_ROOT/host/scriptlet/WeRead.sh" "$STAGE/reader-home.sh"
cp "$REPO_ROOT/host/scriptlet/Kairos.sh" "$STAGE/kairos-home.sh"
cp "$REPO_ROOT/host/scriptlet/wereader-icon.png" "$STAGE/"
cp "$REPO_ROOT/host/scriptlet/kairos-icon.png" "$STAGE/"
cp "$BRANDING/kairos-startup.png" "$STAGE/"
cp "$BRANDING/kairos-startup-prepare.png" "$BRANDING/kairos-startup-open.png" "$STAGE/"
# Publish a new cover URL for new image bytes; preserve the stable copy for
# older installed entries until they are refreshed through the owned installer.
ICON_HASH=$(shasum -a 256 "$REPO_ROOT/host/scriptlet/kairos-icon.png" | cut -c1-16)
ICON="kairos-icon-$ICON_HASH.png"
grep -Fqx "# Icon: /mnt/us/android/$ICON" "$REPO_ROOT/host/scriptlet/Kairos.sh" || {
    echo 'Stale Kairos icon reference: run scripts/render-kairos-assets.py' >&2
    exit 1
}
cp "$REPO_ROOT/host/scriptlet/kairos-icon.png" "$STAGE/$ICON"
chmod 0755 "$STAGE"/*.sh
cd "$STAGE"
# Explicit file arguments avoid platform-dependent checksum traversal order.
shasum -a 256 ./*.sh ./wereader-icon.png ./kairos-icon.png ./kairos-startup*.png "./$ICON" >READER_SHA256SUMS
COPYFILE_DISABLE=1 tar --uid 0 --gid 0 --uname root --gname root -czf "$OUT/reader-host-update.tgz" ./*.sh wereader-icon.png kairos-icon.png kairos-startup*.png "$ICON" READER_SHA256SUMS
cd "$OUT"
shasum -a 256 reader-host-update.tgz >reader-host-update.sha256
