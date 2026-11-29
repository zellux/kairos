#!/bin/sh
# Host-only release. Install a matching runtime-update.tgz separately while stopped.
set -eu
S=$(CDPATH= cd "$(dirname "$0")" && pwd)
OUT=${1:?usage: package-reader-host.sh OUTPUT_DIRECTORY}
mkdir -p "$OUT"
OUT=$(CDPATH= cd "$OUT" && pwd)
STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT
cp "$S"/kindle/*.sh "$STAGE/"
cp "$S/scriptlet/WeRead.sh" "$STAGE/reader-home.sh"
cp "$S/scriptlet/Kairos.sh" "$STAGE/kairos-home.sh"
cp "$S/scriptlet/wereader-icon.png" "$STAGE/"
cp "$S/scriptlet/kairos-icon.png" "$STAGE/"
cp "$S/branding/kairos-startup.png" "$STAGE/"
cp "$S/branding/kairos-startup-prepare.png" "$S/branding/kairos-startup-open.png" "$STAGE/"
# Publish a new cover URL for new image bytes; preserve the stable copy for
# older installed entries until they are refreshed through the owned installer.
ICON_HASH=$(shasum -a 256 "$S/scriptlet/kairos-icon.png" | cut -c1-16)
ICON="kairos-icon-$ICON_HASH.png"
grep -Fqx "# Icon: /mnt/us/android/$ICON" "$S/scriptlet/Kairos.sh" || {
    echo 'Stale Kairos icon reference: run android/render-kairos-assets.py' >&2
    exit 1
}
cp "$S/scriptlet/kairos-icon.png" "$STAGE/$ICON"
chmod 0755 "$STAGE"/*.sh
cd "$STAGE"
# Explicit file arguments avoid platform-dependent checksum traversal order.
shasum -a 256 ./*.sh ./wereader-icon.png ./kairos-icon.png ./kairos-startup*.png "./$ICON" >READER_SHA256SUMS
COPYFILE_DISABLE=1 tar czf "$OUT/reader-host-update.tgz" ./*.sh wereader-icon.png kairos-icon.png kairos-startup*.png "$ICON" READER_SHA256SUMS
cd "$OUT"
shasum -a 256 reader-host-update.tgz >reader-host-update.sha256
