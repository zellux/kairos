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
IMAGES_DEST=${KAIROS_IMAGES_DIR:-}
IMAGES_DEST=${IMAGES_DEST%/}
SPLIT_DEST=${KAIROS_SPLIT_INSTALL_DIR:-/var/local/kairos}
SPLIT_DEST=${SPLIT_DEST%/}
VNDBINDER=${KAIROS_VNDBINDER:-/dev/vndbinder}
SH_LAUNCHER=${KAIROS_SH_LAUNCHER:-/var/local/kmc/kindlehf/bin/sh_integration_launcher}
FBINK=${KAIROS_FBINK:-/mnt/us/libkh/bin/fbink}
MIN_FREE_KB=${KAIROS_MIN_FREE_KB:-921600}
MIN_RUNTIME_KB=${KAIROS_MIN_RUNTIME_KB:-32768}

validate_abs_dir() {
    [ -n "$1" ] && [ "$1" != / ] || { echo 'Invalid install destination' >&2; exit 1; }
    case "$1" in /*) ;; *) echo 'Install destination must be an absolute path' >&2; exit 1 ;; esac
}

supports_runtime_fs() {
    probe_dir=$(mktemp -d "$1/.kairos-fs-probe.XXXXXX" 2>/dev/null) || return 1
    probe_ok=0
    if ln -s probe "$probe_dir/link" 2>/dev/null; then
        printf '#!/bin/sh\nexit 0\n' >"$probe_dir/run.sh"
        chmod 0755 "$probe_dir/run.sh" 2>/dev/null || true
        if "$probe_dir/run.sh" 2>/dev/null; then probe_ok=1; fi
    fi
    rm -rf "$probe_dir"
    [ "$probe_ok" = 1 ]
}

validate_abs_dir "$DEST"

if [ "${KAIROS_SKIP_ROOT_CHECK:-0}" != 1 ] && [ "$(id -u)" != 0 ]; then
    echo 'Run install-prebuilt.sh as root on the Kindle' >&2
    exit 1
fi

PARENT=$(dirname "$DEST")
[ -d "$PARENT" ] || { echo "Parent directory does not exist: $PARENT" >&2; exit 1; }

if [ -z "$IMAGES_DEST" ]; then
    if supports_runtime_fs "$PARENT"; then
        IMAGES_DEST=$DEST
    else
        echo "Target filesystem at $PARENT lacks symlink/exec support; splitting runtime into $SPLIT_DEST"
        IMAGES_DEST=$DEST
        DEST=$SPLIT_DEST
    fi
fi
validate_abs_dir "$DEST"
validate_abs_dir "$IMAGES_DEST"

if [ -e "$DEST" ]; then
    echo "Refusing to overwrite existing installation at $DEST." >&2
    echo 'For updates that preserve data.img, use android-runtime-install.sh or android-system-install.sh.' >&2
    exit 1
fi
if [ "$IMAGES_DEST" != "$DEST" ] && [ -e "$IMAGES_DEST" ]; then
    echo "Refusing to overwrite existing image directory at $IMAGES_DEST." >&2
    echo 'For updates that preserve data.img, use android-runtime-install.sh or android-system-install.sh.' >&2
    exit 1
fi

[ -c "$VNDBINDER" ] || { echo "Missing required Binder device: $VNDBINDER" >&2; exit 1; }
[ -x "$SH_LAUNCHER" ] || { echo "Missing required SH_Integration launcher: $SH_LAUNCHER" >&2; exit 1; }
[ -x "$FBINK" ] || { echo "Missing required standalone FBInk binary: $FBINK" >&2; exit 1; }
busybox flock --help >/dev/null 2>&1 || { echo 'BusyBox with flock support is required' >&2; exit 1; }

RUNTIME_PARENT=$(dirname "$DEST")
IMAGES_PARENT=$(dirname "$IMAGES_DEST")
[ -d "$RUNTIME_PARENT" ] || { echo "Parent directory does not exist: $RUNTIME_PARENT" >&2; exit 1; }
[ -d "$IMAGES_PARENT" ] || { echo "Parent directory does not exist: $IMAGES_PARENT" >&2; exit 1; }
supports_runtime_fs "$RUNTIME_PARENT" || {
    echo "Runtime parent filesystem must support symlinks and execution: $RUNTIME_PARENT" >&2
    exit 1
}

available=$(df -Pk "$IMAGES_PARENT" | busybox awk 'END {print $4}')
case "$available" in ''|*[!0-9]*) echo 'Could not determine free space' >&2; exit 1 ;; esac
if [ "$available" -lt "$MIN_FREE_KB" ]; then
    echo "Need at least ${MIN_FREE_KB} KiB free under $IMAGES_PARENT (found ${available} KiB)" >&2
    exit 1
fi
if [ "$IMAGES_DEST" != "$DEST" ]; then
    runtime_available=$(df -Pk "$RUNTIME_PARENT" | busybox awk 'END {print $4}')
    case "$runtime_available" in ''|*[!0-9]*) echo 'Could not determine runtime free space' >&2; exit 1 ;; esac
    if [ "$runtime_available" -lt "$MIN_RUNTIME_KB" ]; then
        echo "Need at least ${MIN_RUNTIME_KB} KiB free under $RUNTIME_PARENT (found ${runtime_available} KiB)" >&2
        exit 1
    fi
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
    if [ "$IMAGES_DEST" != "$DEST" ]; then rm -rf "$IMAGES_DEST"; fi
}
trap cleanup EXIT

mkdir "$DEST"
if [ "$IMAGES_DEST" != "$DEST" ]; then
    mkdir "$IMAGES_DEST"
    printf '%s\n' "$IMAGES_DEST" >"$DEST/images.dir"
    chmod 0644 "$DEST/images.dir"
fi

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
gzip -dc "$KIT/system.img.gz" >"$IMAGES_DEST/system.img"
gzip -dc "$KIT/data.img.gz" >"$IMAGES_DEST/data.img"
(cd "$IMAGES_DEST" && busybox sha256sum -c "$KIT/images.sha256")

echo 'Installing host scripts and Kairos assets...'
(cd "$KIT" && busybox sha256sum -c reader-host-update.sha256)
tar -xzf "$KIT/reader-host-update.tgz" -C "$DEST"
(cd "$DEST" && busybox sha256sum -c READER_SHA256SUMS >/dev/null)

if [ "$IMAGES_DEST" != "$DEST" ]; then
    for icon in "$DEST"/kairos-icon*.png "$DEST"/wereader-icon.png; do
        [ -f "$icon" ] || continue
        cp "$icon" "$IMAGES_DEST/"
    done
fi

if [ -r "$KIT/MANIFEST.txt" ]; then
    cp "$KIT/MANIFEST.txt" "$DEST/MANIFEST.txt"
    chmod 0644 "$DEST/MANIFEST.txt"
fi

echo 'Checking and installing Kairos Kindle Library entry...'
A="$DEST" "$DEST/android-install-reader.sh" check kairos
A="$DEST" "$DEST/android-install-reader.sh" install kairos

trap - EXIT
if [ "$IMAGES_DEST" != "$DEST" ]; then
    echo "KAIROS_PREBUILT_INSTALL_PASS dest=$DEST images=$IMAGES_DEST"
else
    echo "KAIROS_PREBUILT_INSTALL_PASS dest=$DEST"
fi
echo 'Optional: run ./android-grow-data.sh inside the install directory to expand data.img from 256 MiB to 1 GiB (requires 1.5 GiB free).'
