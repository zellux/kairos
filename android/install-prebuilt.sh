#!/bin/sh
# Install a fresh Kairos prebuilt release bundle onto a jailbroken Kindle.
# Refuses to overwrite an existing installation so populated data.img survives.
#
#   sh ./install-prebuilt.sh
set -eu
umask 022

KIT=$(CDPATH= cd "$(dirname "$0")" && pwd)
DEST=${KAIROS_INSTALL_DIR:-/mnt/base-us/android}
DEST=${DEST%/}
VNDBINDER=${KAIROS_VNDBINDER:-/dev/vndbinder}
SH_LAUNCHER=${KAIROS_SH_LAUNCHER:-/var/local/kmc/kindlehf/bin/sh_integration_launcher}
FBINK=${KAIROS_FBINK:-/mnt/us/libkh/bin/fbink}
MIN_FREE_KB=${KAIROS_MIN_FREE_KB:-921600}

[ -n "$DEST" ] && [ "$DEST" != / ] || { echo 'Invalid install destination' >&2; exit 1; }
case "$DEST" in /*) ;; *) echo 'Install destination must be an absolute path' >&2; exit 1 ;; esac

if [ "${KAIROS_SKIP_ROOT_CHECK:-0}" != 1 ] && [ "$(id -u)" != 0 ]; then
    echo 'Run install-prebuilt.sh as root on the Kindle' >&2
    exit 1
fi

if [ -e "$DEST" ]; then
    echo "Refusing to overwrite existing installation at $DEST." >&2
    echo 'For updates that preserve data.img, use android-runtime-install.sh or android-system-install.sh.' >&2
    exit 1
fi

[ -c "$VNDBINDER" ] || { echo "Missing required Binder device: $VNDBINDER" >&2; exit 1; }
[ -x "$SH_LAUNCHER" ] || { echo "Missing required SH_Integration launcher: $SH_LAUNCHER" >&2; exit 1; }
[ -x "$FBINK" ] || { echo "Missing required standalone FBInk binary: $FBINK" >&2; exit 1; }
busybox flock --help >/dev/null 2>&1 || { echo 'BusyBox with flock support is required' >&2; exit 1; }

PARENT=$(dirname "$DEST")
[ -d "$PARENT" ] || { echo "Parent directory does not exist: $PARENT" >&2; exit 1; }
available=$(df -Pk "$PARENT" | busybox awk 'END {print $4}')
case "$available" in ''|*[!0-9]*) echo 'Could not determine free space' >&2; exit 1 ;; esac
if [ "$available" -lt "$MIN_FREE_KB" ]; then
    echo "Need at least ${MIN_FREE_KB} KiB free under $PARENT (found ${available} KiB)" >&2
    exit 1
fi

for required in SHA256SUMS images.sha256 root.tgz system.img.gz data.img.gz \
        container-enter kindle-input-test kindle-loop-cache kindle-launch-probe.jar \
        slirp4netns reader-host-update.tgz reader-host-update.sha256; do
    [ -r "$KIT/$required" ] || { echo "Missing bundle file: $required" >&2; exit 1; }
done

echo 'Verifying bundle checksums...'
(cd "$KIT" && busybox sha256sum -c SHA256SUMS)

cleanup() {
    rm -rf "$DEST"
}
trap cleanup EXIT

mkdir "$DEST"

echo 'Extracting Android container rootfs...'
tar -xzf "$KIT/root.tgz" -C "$DEST"

echo 'Installing runtime helpers...'
for helper in container-enter kindle-input-test kindle-loop-cache slirp4netns; do
    cp "$KIT/$helper" "$DEST/$helper"
    chmod 0755 "$DEST/$helper"
done
cp "$KIT/kindle-launch-probe.jar" "$DEST/kindle-launch-probe.jar"
chmod 0644 "$DEST/kindle-launch-probe.jar"

echo 'Decompressing system.img and data.img...'
gzip -dc "$KIT/system.img.gz" >"$DEST/system.img"
gzip -dc "$KIT/data.img.gz" >"$DEST/data.img"
(cd "$DEST" && busybox sha256sum -c "$KIT/images.sha256")

echo 'Installing host scripts and Kairos assets...'
(cd "$KIT" && busybox sha256sum -c reader-host-update.sha256)
tar -xzf "$KIT/reader-host-update.tgz" -C "$DEST"
(cd "$DEST" && busybox sha256sum -c READER_SHA256SUMS >/dev/null)

if [ -r "$KIT/MANIFEST.txt" ]; then
    cp "$KIT/MANIFEST.txt" "$DEST/MANIFEST.txt"
    chmod 0644 "$DEST/MANIFEST.txt"
fi

echo 'Checking and installing Kairos Kindle Library entry...'
"$DEST/android-install-reader.sh" check kairos
"$DEST/android-install-reader.sh" install kairos

trap - EXIT
echo "KAIROS_PREBUILT_INSTALL_PASS dest=$DEST"
echo 'Optional: run ./android-grow-data.sh inside the install directory to expand data.img from 256 MiB to 1 GiB (requires 1.5 GiB free).'
