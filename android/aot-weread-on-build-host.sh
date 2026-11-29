#!/bin/sh
# Ahead-of-time compile the WeRead APK on the build host against the boot
# image of the current kindle build, instead of running dex2oat inside the
# Kindle's memory-limited container. Non-speed trials use separate output
# directories so compiling an alternative never replaces the speed kit.
# The result must be installed together
# with the system.img of the same build: ART rejects an odex whose boot image
# checksum differs. Run locally; speed output is ~/aosp/pkg/weread-aot/ on
# HOST, other filters append -FILTER to that directory.
#
#   android/aot-weread-on-build-host.sh [FILTER] [host] [VARIANT]
# speed-profile requires a matching ART profile at
# ~/aosp/pkg/weread-aot-speed-profile/input.prof on the build host.
# VARIANT appends -VARIANT to the output directory, including the profile path.
set -e
FILTER=${1:-speed}
HOST=${2:-${KAIROS_BUILD_HOST:?Set KAIROS_BUILD_HOST or pass a build host}}
VARIANT=${3:-}
case "$FILTER" in speed|space|speed-profile|interpret-only|verify-at-runtime) ;; *) echo 'unsupported filter' >&2; exit 1 ;; esac
case "$VARIANT" in *[!a-z0-9-]*) echo 'variant must contain only lowercase letters, digits and hyphens' >&2; exit 1 ;; esac
[ "${#VARIANT}" -le 48 ] || { echo 'variant is too long' >&2; exit 1; }
ssh "$HOST" sh -s "$FILTER" "$VARIANT" <<'EOF'
set -e
FILTER=$1
VARIANT=${2:-}
PRODUCT=$HOME/aosp/out/src/target/product/kindle
APK=$HOME/aosp/pkg/weread-eink.apk
OUT=$HOME/aosp/pkg/weread-aot
[ "$FILTER" = speed ] || OUT=$OUT-$FILTER
[ -z "$VARIANT" ] || OUT=$OUT-$VARIANT
# PackageManager installed the APK here (versionCode 10245900, -1 suffix).
DEX_LOCATION=/data/app/com.tencent.weread.eink-1/base.apk
echo '04d86bcdc1bbd77cab4ecc4d1c04e869d76dbabc79c60c52a707c64fc3e4b75f  '"$APK" | sha256sum -c -
BOOT=$PRODUCT/dex_bootjars/system/framework/boot.art
[ -f "$PRODUCT/dex_bootjars/system/framework/arm/boot.art" ]
mkdir -p "$OUT"
PROFILE_OPTION=
if [ "$FILTER" = speed-profile ]; then
    [ -s "$OUT/input.prof" ] && [ ! -L "$OUT/input.prof" ]
    (cd "$OUT" && sha256sum input.prof >input.prof.sha256)
    PROFILE_OPTION=--profile-file=/aosp/pkg/${OUT##*/}/input.prof
fi
rm -f "$OUT/base.odex.tmp"
# The host dex2oat needs the builder image's libraries (e.g. libncurses5).
# Position-independent code needs no patchoat copy if the device relocates
# its boot image. Use the 32-bit host binary: the 64-bit one cannot map the 32-bit target
# boot image at its fixed low address.
start=$(date +%s)
docker run --rm -e USER=builder -v "$HOME/aosp:/aosp" aosp-7.1-builder bash -c "
    cd /aosp/src && ANDROID_LOG_TAGS='*:e' /aosp/out/src/host/linux-x86/bin/dex2oat32 \
        --runtime-arg -Xms64m --runtime-arg -Xmx512m \
        --boot-image=/aosp/out/src/target/product/kindle/dex_bootjars/system/framework/boot.art \
        --dex-file=/aosp/pkg/weread-eink.apk \
        --dex-location=$DEX_LOCATION \
        --oat-file=/aosp/pkg/${OUT##*/}/base.odex.tmp \
        --android-root=/aosp/out/src/target/product/kindle/system \
        --instruction-set=arm --instruction-set-variant=cortex-a7 --instruction-set-features=default \
        --compile-pic --runtime-arg -Xnorelocate --no-generate-debug-info \
        --compiler-filter=$FILTER $PROFILE_OPTION" 2>"$OUT/dex2oat.log" || { tail -20 "$OUT/dex2oat.log" >&2; exit 1; }
echo "dex2oat seconds: $(( $(date +%s) - start ))"
mv "$OUT/base.odex.tmp" "$OUT/base.odex"
echo "$FILTER" >"$OUT/filter"
sha256sum "$PRODUCT/system/framework/arm/boot.oat" | sed 's|  .*|  boot.oat|' >"$OUT/boot.sha256"
(cd "$OUT" && sha256sum base.odex >base.odex.sha256)
ls -lh "$OUT/base.odex"
EOF
