#!/bin/sh
# Single-purpose e-ink guest: transitions add software frames with no benefit.
# Settings live only in Android's private data image.
set -eu
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/android-common.sh"
container_running
android() { "$SCRIPT_DIR/android-shell.sh" "$@"; }
settings=$(android /system/bin/settings list global)
writes=0
for key in window_animation_scale transition_animation_scale animator_duration_scale; do
    if ! printf '%s\n' "$settings" | grep -qx "$key=0"; then
        android /system/bin/settings put global "$key" 0
        writes=$((writes + 1))
    fi
done
# The private data image retains these values across boots. Avoid three Java
# settings VMs on the normal path, but verify writes against a fresh snapshot.
if [ "$writes" -gt 0 ]; then
    settings=$(android /system/bin/settings list global)
fi
for key in window_animation_scale transition_animation_scale animator_duration_scale; do
    printf '%s\n' "$settings" | grep -qx "$key=0"
done
echo "ANDROID_EINK_SETTINGS_WRITES count=$writes"
echo ANDROID_EINK_ANIMATIONS_DISABLED_PASS
