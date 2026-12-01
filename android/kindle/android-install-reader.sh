#!/bin/sh
# Install/remove only the owned home entry. Runtime images and books survive.
set -eu
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/android-common.sh"
[ "$(id -u)" = 0 ]
case "$A" in
    /mnt/base-us/android|/var/local/kairos) ;;
    *) echo 'The home entry requires the standard install path' >&2; exit 1 ;;
esac
# Write documents through the native indexed view so its filesystem watchers
# see the atomic rename. Runtime execution still uses the canonical real mount.
PROFILE=${2:-weread}
case "$PROFILE" in
    weread) NAME=WeRead; SOURCE=reader-home.sh; MARKER='# WEREADER_HOME_ENTRY_V1' ;;
    kairos) NAME=Kairos; SOURCE=kairos-home.sh; MARKER='# KAIROS_HOME_ENTRY_V1' ;;
    *) echo 'Unknown application profile' >&2; exit 1 ;;
esac
ENTRY=/mnt/us/documents/$NAME.sh
owned_entry() { grep -Fqx "$MARKER" "$ENTRY"; }
ACTION=${1:-install}
lock_requests() {
    mkdir -p "$RUN"
    exec 8>"$RUN/reader.request.lock"
    busybox flock -n 8 || { echo 'Another reader request is in progress' >&2; exit 1; }
}
case "$ACTION" in
    uninstall)
        "$SCRIPT_DIR/android-reader.sh" stop
        n=0
        while [ -d "$RUN/reader.lock" ]; do
            n=$((n+1)); [ "$n" -le 60 ] || { echo 'Recovery is still pending; keep the home entry' >&2; exit 1; }
            sleep 1
        done
        lock_requests
        [ ! -d "$RUN/reader.lock" ]
        if [ -e "$ENTRY" ]; then
            owned_entry || { echo 'Refusing to remove an unowned home entry' >&2; exit 1; }
            rm "$ENTRY"
        fi
        echo "$NAME home entry removed; login, books and runtime retained"
        exit 0
        ;;
    install|check) ;;
    *) echo 'usage: android-install-reader.sh [check|install|uninstall] [weread|kairos]' >&2; exit 1 ;;
esac
lock_requests
! container_process
for lock in reader framework foreground display home-ui app; do [ ! -d "$RUN/$lock.lock" ]; done
[ -x /var/local/kmc/kindlehf/bin/sh_integration_launcher ]
[ -x /mnt/us/libkh/bin/fbink ]
for helper in container-enter kindle-input-test kindle-loop-cache slirp4netns; do
    [ -x "$A/$helper" ] || { echo "Missing runtime helper: $helper" >&2; exit 1; }
done
busybox flock --help >/dev/null 2>&1
[ -r "$A/READER_SHA256SUMS" ]
(cd "$A" && busybox sha256sum -c READER_SHA256SUMS >/dev/null)
[ -s "$IMAGES/system.img" ] && [ -s "$IMAGES/data.img" ]
if [ "$PROFILE" = weread ]; then
    [ -s "$A/apks/04d86bcdc1bbd77cab4ecc4d1c04e869d76dbabc79c60c52a707c64fc3e4b75f/weread-eink.apk" ]
fi
[ -s "$A/$SOURCE" ]
# Check independent controls in the stopped runtime, in a private read-only mount.
busybox unshare -m sh -eu -c '
    . "$1/android-common.sh"
    d=$(mktemp -d /var/local/reader-install.XXXXXX)
    dev=$(find_free_loop)
    busybox losetup -r "$dev" "$2/system.img"
    trap '\''umount "$d" 2>/dev/null || true; busybox losetup -d "$dev"; rmdir "$d"'\'' EXIT
    mount -o ro -t ext4 "$dev" "$d"
    test -s "$d/framework/kindle_reader_controls.jar"
    test -s "$d/framework/kindle_framework_probe.jar"
    if [ "$3" = kairos ]; then test -s "$d/app/Kairos/Kairos.apk"; fi
' sh "$SCRIPT_DIR" "$IMAGES" "$PROFILE"
if [ "$ACTION" = check ]; then echo READER_INSTALL_PREFLIGHT_PASS; exit 0; fi
if [ -e "$ENTRY" ]; then
    owned_entry || { echo 'Refusing to replace an unowned home entry' >&2; exit 1; }
fi
mkdir -p "$(dirname "$ENTRY")"
cp "$A/$SOURCE" "$ENTRY.new"
chmod 0755 "$ENTRY.new"
if [ -e "$ENTRY" ]; then
    # The native scanner treats rename-over-existing as ADD, which can leave
    # the old catalog metadata intact. CLOSE_WRITE on the owned entry emits
    # UPDATE instead. Stage the complete small Scriptlet before this write.
    cat "$ENTRY.new" >"$ENTRY"
    chmod 0755 "$ENTRY"
    rm "$ENTRY.new"
else
    mv "$ENTRY.new" "$ENTRY"
fi
sync
# Native indexing normally notices the document change automatically.
echo "$NAME installed in Kindle Library; open it to start; loading Cancel or pull-down menu returns to Kindle"
