# Building and testing Android on Kindle

This guide covers the AOSP build, packaging, and historical bring-up diagnostics. For the production Library entry, shared session, and return to native Home, see [launch and return](../docs/launch-and-return.md). See the [bring-up log](../notes.md), [Binder and device notes](../poc/README.md), and [reading benchmark protocol](../docs/performance-bench.md) for validation and limitations.

The base `android-start.sh` configuration runs init, the property service, logd, and servicemanager. SurfaceFlinger is a disabled, oneshot service available to explicit tests. A successful start requires logd and servicemanager to report running. The base configuration leaves zygote, the launcher, and netd stopped. The historical framework and foreground diagnostics below add services under controlled conditions.

## Build and package

Prepare an x86-64 Linux build host with Docker and an AOSP checkout at `~/aosp/src` pinned to `android-7.1.2_r39`. See [build host setup](../poc/README.md#build-host-setup) for the source and image commands. From the Kairos checkout, sync the device tree and patches. The script skips already-applied patches. Each remote build, packaging, or fixture script also accepts a positional SSH target in place of `KAIROS_BUILD_HOST`. For the AOT script, the host argument follows the compiler filter.

```sh
export KAIROS_BUILD_HOST=builder.example.com
android/sync-to-build-host.sh
```

Run the next commands on the build host. Choose an unused Docker container name, and keep `lunch` in the same shell as `make` so the build uses the selected product.

```sh
docker run -d --name aosp-kindle-next -e USER=builder \
  -v "$HOME/aosp:/aosp" aosp-7.1-builder bash -c '
    cd /aosp/src
    export OUT_DIR_COMMON_BASE=/aosp/out
    source build/envsetup.sh && lunch kindle-eng &&
      make -j8 ramdisk systemimage userdataimage kindle_memfd_test
  '
docker logs --tail 20 aosp-kindle-next
docker inspect aosp-kindle-next --format '{{.State.Status}} {{.State.ExitCode}}'
```

After the build container exits with status 0, package it from the Kairos checkout.

```sh
android/package-on-build-host.sh
```

The build host's `~/aosp/pkg` contains `root.tgz`, `system.img.gz`, `data.img.gz`, `container-enter`, `kindle-input-test`, `kindle-loop-cache`, `kindle-launch-probe.jar`, `SHA256SUMS`, and `images.sha256`. The archive assigns root ownership to the extracted root filesystem. The initial system and data images are 512 and 256 MiB respectively. Check space before installing large apps.

- `android/package-graphics-on-build-host.sh` produces a file update containing graphics HAL, software EGL, tests, `build.prop`, and `init.container.rc`. Verify `graphics-update.sha256` and the archive's per-file manifest. Apply it to a stopped installation. The archive and the full system image use different installation methods.
- `android/package-runtime-on-build-host.sh` produces `runtime-update.tgz` with the companion runtime binaries and helpers, generated init configuration, framework and graphics updates, probes, and launcher components. The per-file manifest is `RUNTIME_SHA256SUMS` and the archive checksum is `runtime-update.sha256`.
- `android/package-system-on-build-host.sh` packages a full replacement `system.img` for `android-system-install.sh`. Use the full package when the system image as a whole needs replacement.

For a runtime update, place the archive and its checksum in `KIT_DIR`, then run `android-runtime-install.sh KIT_DIR` on the Kindle. Android must be stopped, with no session lock and no system mount. The installer updates a copy, verifies every file, compares `e2fsck -fn` findings against the original, then replaces the image atomically. The original AOSP image can report inode bitmap padding. The previous image is saved as `system.img.prev`, and replaced root files and top-level helpers are backed up under `runtime-backup.*`. Retain the installation's existing `data.img`.

## First installation

The following Bash commands assume a fresh `/mnt/base-us/android`, an awake Kindle with SSH and Wi-Fi enabled, and the SSH port used by the manuals below. Set `KINDLE` to your own device address and adjust the SSH port to match your setup.

```bash
export KINDLE=kindle.example.com
set -o pipefail
ssh "$KAIROS_BUILD_HOST" \
  'tar --owner=0 --group=0 -C ~/aosp/pkg -cf - root.tgz system.img.gz data.img.gz container-enter kindle-input-test kindle-loop-cache kindle-launch-probe.jar SHA256SUMS images.sha256' |
ssh -p 2222 "root@$KINDLE" '
  set -e
  test ! -e /mnt/base-us/android
  mkdir -p /mnt/base-us/android/pkg
  cd /mnt/base-us/android/pkg
  tar xf -
  busybox sha256sum -c SHA256SUMS
  cd ..
  tar xzf pkg/root.tgz
  cp pkg/container-enter pkg/kindle-input-test pkg/kindle-loop-cache pkg/kindle-launch-probe.jar .
  chmod 0755 container-enter kindle-input-test kindle-loop-cache
  chmod 0644 kindle-launch-probe.jar
  gzip -dc pkg/system.img.gz >system.img
  gzip -dc pkg/data.img.gz >data.img
  busybox sha256sum -c pkg/images.sha256
'
COPYFILE_DISABLE=1 tar -C android/kindle -cf - . |
  ssh -p 2222 "root@$KINDLE" 'cd /mnt/base-us/android && tar xf -'
```

If a transfer is interrupted, verify the files and raw image checksums on the Kindle before starting the container. Install subsequent updates while the container is stopped and preserve the populated `data.img`.

## Start, inspect, and stop

Run as root on the Kindle.

```sh
cd /mnt/base-us/android
./android-start.sh
./android-check.sh
./android-shell.sh /system/bin/getprop
./android-shell.sh /system/bin/logcat -d -v brief
./android-stop.sh
```

Set `A=/absolute/install/path` to override the install directory. Use the real filesystem path under `/mnt/base-us` or another real mount. The FUSE view at `/mnt/us` is unsuitable for execution. The run state is in `run/init.identity` and `run/init.pid`. Check `run/console.log` and the host's `dmesg` if init fails to start.

The container exposes explicitly selected device nodes, using a private node for vndbinder as Android's binder. The system image, sysfs, and global procfs controls are read-only. Mount, PID, UTS, and IPC namespaces are separate. The base configuration shares networking with the host, while `ANDROID_PRIVATE_NETWORK=1` creates a private namespace that acquires an uplink only when its user-space networking helper is started. The netd wrapper checks for a private network before launching.

The static `container-enter` checks its PID context, pivots to the container root, unmounts the old root, and establishes a mount propagation group within the container so vold/FUSE mounts can reach ART namespaces. It then executes init. Entry and stop validate the PID, start time, namespaces, and root device/inode. Lock directories serialize starts and stops. After SIGKILL, remove a residual empty `run/lock` only after confirming no lifecycle command is running.

## Device memfd test

Once the container is running, copy the built `kindle_memfd_test` binary into its data filesystem and run the smoke checks.

```sh
ssh "$KAIROS_BUILD_HOST" \
  'cat ~/aosp/out/src/target/product/kindle/system/bin/kindle_memfd_test' |
ssh -p 2222 "root@$KINDLE" '/mnt/base-us/android/android-shell.sh /system/bin/sh -c \
  "cat >/data/local/tmp/kindle_memfd_test && chmod 0755 /data/local/tmp/kindle_memfd_test"'
ssh -p 2222 "root@$KINDLE" '/mnt/base-us/android/android-check.sh'
```

The test requires that `/dev/ashmem` be absent. It checks writable sharing across processes, fixed size, pin/unpin, and future-write sealing. An existing writable mapping remains usable after sealing and a new one is rejected. The offline `sh android/tests/lifecycle-test.sh` checks that stale or invalid PID records cannot target host processes. It runs on Linux without root or a Kindle.

## Display bring-up

The graphics HAL allocates and imports buffers with memfd. It queries the existing 1272×1696, 32-bpp Colorsoft framebuffer and leaves the display mode alone. The tested device used R/G/B offsets 0/8/16 for direct RGBX output. The software EGL patch explicitly loads libagl through `ro.hardware.egl=android`. A second patch aligns libagl's config IDs with the actual RGBX, RGBA, and A8 surfaces.

The base container has no framebuffer. `ANDROID_DISPLAY=1` exposes a private `/dev/graphics/fb0` node, and real drawing also requires `sys.kindle.display=1`. Early display trials used synchronous full-screen GCC16 with CFA and counted completed frames in `sys.kindle.frames`. Run the headless graphics test first.

```sh
cd /mnt/base-us/android
./android-start.sh
./android-check.sh
./android-shell.sh /system/bin/kindle_graphics_test
./android-stop.sh
```

This checks parent/child buffer sharing, same-process import, invalid sizes, RGBX/RGBA/RGB565 selection, and full 16×16 red/green pixel readback. It explicitly filters native visual IDs because libagl ignores that attribute in its matching criteria.

The following commands are the original short display probes. The historical overlay path was gated by `run/display.blocked` after a KOReader touch-recovery failure. Use the production session procedure for normal physical interaction.

```sh
./android-display-test.sh --hal
./android-display-test.sh --surface
```

The HAL probe draws grayscale and color blocks. The SurfaceFlinger probe renders via Binder BufferQueue and GLES and checks known bright/dark framebuffer pixels. Both require a completed hwtcon update. The scripts verify the read-only query and write gate, back up the visible region in a mode-0700 device directory, and start a 50-second recovery watchdog. Recovery stops Android, restores pixels and refreshes the panel, restores the sleep-prevention setting, and removes the backup after success. Failed recovery retains the lock and backup for retry. `sh android/tests/display-recovery-test.sh` covers pre-draw failure, retry, and idempotence.

## Java framework and full boot

```sh
cd /mnt/base-us/android
./android-framework-test.sh --preload
./android-framework-test.sh --framework
./android-framework-test.sh --boot
```

Stop other container or display tests first. These modes require at least 384 MiB of host `MemAvailable` and memory cgroup v1. An independent watchdog runs outside the Android cgroup with a base 300-second deadline and up to 300 more seconds for explicit diagnostic hold. The verified init moves into the cgroup so zygote and its descendants inherit the limit. The automatic test budget starts at 320 MiB and can select 384 or 416 MiB for full boot while preserving 64 MiB of host headroom. The combined memory and swap limit is the budget plus 64 MiB. Read `memory.failcnt` as a count of limit hits, including successful reclamation. The acceptance checks separately report peak usage, `oom_kill`, and service liveness.

- `--preload` verifies the Java zygote ABI without opening the framebuffer.
- `--framework` starts headless SurfaceFlinger, installd, healthd, audioserver, lmkd, netd, vold, keystore, gatekeeperd, and system_server. Checks cover Activity/Package/Power/Display/Window services, Java PackageManager RPC, software Canvas colors, unavailable HWUI, zero physical frames, and ten seconds of service liveness.
- `--boot` additionally waits for `sys.boot_completed=1`, checks user 0 unlock, writes and reads a temporary file through private FUSE, and verifies the launcher is resumed and Launcher/SystemUI PIDs are stable for 15 seconds. It checks `system_server` has `oom_score_adj=-900` and that the guest cannot write the memory limit. A bounded probe wake lock maintains the virtual display during verification.

`ANDROID_STORAGE=1` exposes a private FUSE node. Vold uses `/data/media` in the Android data image. The guest cgroup view exposes only its own limits and tasks read-only and allows lmkd to register for pressure events through `cgroup.event_control`. The test saves diagnostics in a temporary device session directory, then stops Android, removes the cgroup, and restores the original sleep-prevention value. See `android/tests/framework-recovery-test.sh` for stale-session rejection, recovery retry, and repeat cleanup.

## WeRead APK validation

The tested signed package is `com.tencent.weread.eink` 2.1.2 (version code 10245900, minimum API 24, ARMv7 support). See the [development log](../notes.md#apk-installation-and-framework-compatibility) for the APK and signing certificate hashes. Stage your own APK under the installation's `apks` directory and verify its checksum. An initial 256 MiB data image can be expanded with `android-grow-data.sh` while stopped. The script preserves a verified original and checks the resized copy before replacement.

```sh
ANDROID_TEST_APK=/mnt/base-us/android/apks/04d86bcdc1bbd77cab4ecc4d1c04e869d76dbabc79c60c52a707c64fc3e4b75f/weread-eink.apk \
  ./android-framework-test.sh --boot
```

The probe binds only that APK read-only, waits for the desktop checks, then installs using ARMv7 and `verify-at-runtime`. A byte-identical installation is reused. The app must report a real ActivityManager `Displayed` event and remain resumed with the same PID for 15 seconds. Diagnostics stay in the device test directory. App state remains in the Android data image.

The initial validated install and launch took 46.586 s with a 384 MiB peak, 21,643 limit hits, and zero OOM kills. Zygote preloads the system `libcutils.so` so the app's bundled SQLite library can use the memfd fallback for ashmem. The APK remains signed and unmodified.

The historical eng WebView 52 configuration put the following line in `/data/local/tmp/webview-command-line` in the guest. This keeps the software path from requesting a GLES2 pbuffer during startup. The resulting WebView remains limited to software rendering. [Chromium GPU initialization source](https://chromium.googlesource.com/chromium/src/+/52.0.2743.100/content/browser/gpu/gpu_data_manager_impl_private.cc)

```text
webview --disable-gpu --disable-gpu-compositing --disable-gpu-rasterization --disable-webgl --skip-gpu-data-loading
```

## Private user-space networking

Install the pinned static ARMv7 slirp4netns 1.3.6 helper at `/mnt/base-us/android/slirp4netns` with mode 0755. `android/fetch-slirp-on-build-host.sh` fetches and verifies the release on the build host at `~/aosp/pkg/slirp4netns-v1.3.6`. Verify SHA-256 `2ad03ac074257a451d530e98755518e07ece67ed0a3f8bca23879c0bc2211e4c` after transferring the helper. The helper is installed separately from the guest system image.

```sh
ANDROID_TEST_NETWORK=1 ./android-framework-test.sh --boot
# Also set ANDROID_TEST_APK to verify online app startup.
```

The helper configures private `eth0` with MTU 1500 and disables access to host loopback. The address, gateway, and DNS defaults in the guest code belong to the virtual slirp link. Android's EthernetService creates the NetworkAgent and netd configures routing and resolution. The private namespace uses a fresh read-only sysfs, and the container netd patch converts Android N UID rules to the kernel's UID range attribute.

Acceptance checks require a validated default Ethernet network, DNS, certificate-verified HTTPS with a nonempty 200 response, and unchanged host routes and firewall rules. The helper tracks init through a pipe and `android-stop.sh` checks PID, start time, and executable identity before stopping it. See `android/tests/network-lifecycle-test.sh`.

## Headless capture

```sh
ANDROID_TEST_NETWORK=1 ANDROID_TEST_CAPTURE=1 ANDROID_TEST_HOLD_SECONDS=60 \
  ANDROID_TEST_APK=/mnt/base-us/android/apks/04d86bcdc1bbd77cab4ecc4d1c04e869d76dbabc79c60c52a707c64fc3e4b75f/weread-eink.apk \
  ./android-framework-test.sh --boot
```

An explicit `sys.kindle.capture=request` and redraw exports the guest's memfd composition buffer as a P6 file at `/data/misc/kindle-capture/frame.ppm`. Access is restricted to the guest system/graphics components and the file mode is 0600. The headless path leaves the physical framebuffer alone. The host exports the frame to the test session. `python3 android/ppm-to-png.py input.ppm output.png` converts it losslessly. Keep screenshots and UI XML in ignored local storage.

`kindle_graphics_test --headless-capture` verifies known pixels, EOF, and zero physical frames. Set `ANDROID_TEST_HOLD_SECONDS` between 0 and 300 to retrieve diagnostics before recovery. Create a `release` file in the session directory to end the hold early. UI Automator's legacy environment gets `EXTERNAL_STORAGE` from `android-shell.sh`.

## Physical foreground trial

The early overlay trial posted one valid frame and restored the saved image, but touch failed in KOReader afterwards. Sleep/wake did not restore touch and an application-level KOReader restart did. The overlay path remained gated. The separate `android-home-ui-test.sh --check` and `--cycle` trials verified that Xorg and awesome could be paused for two seconds and restored with a native redraw and an independent 20-second watchdog. The owner confirmed native Home interaction after restoration.

The bounded foreground trial added exclusive touch and ordered recovery. It requires a held headless boot session with the tested app foregrounded, KOReader stopped, Kindle Home active, and the owner present. See the [foreground handoff design](../docs/foreground-session.md).

```sh
# During the --boot hold with ANDROID_TEST_APK, networking, and sufficient time:
./android-foreground-test.sh --owner-present /var/local/android-framework.XXXXXX 60
touch /var/local/android-foreground.YYYYYY/exit   # Optional early exit
```

The trial exposes `event1` through the container's private nodes, confirms the EventHub grab via `kindle-input-test --expect-held`, pauses Xorg and awesome, backs up the pixels, and enables physical drawing. Recovery stops Android before restoring pixels, resuming and redrawing Home, and restoring sleep prevention. An independent watchdog retries on disconnect or timeout. The required runtime includes the exclusive-input EventHub patch, `system/usr/idc/pt_mt.idc`, and the input probe. The earlier display overlay lock is separate from the foreground trial's explicit owner gate.

For historical performance trials, `ANDROID_TEST_MEMORY_MB=320|384|416|448` overrides the automatic budget. The paired runtime enabled direct image I/O, disabled Android animations, and adopted early launcher reclaim with `ANDROID_TEST_LAUNCHER_RECLAIM=late` available as a fallback. The early foreground default was damage refresh with swap rectangle disabled. Consult the [reading benchmark protocol](../docs/performance-bench.md) and the [optimization archive](../docs/optimizations/README.md) for conditions and later results.

## Profile-guided AOT reproduction

The 2026-10-27 test installation used a speed-profile odex matching the original APK and boot image. Three runs at 384 MiB used identical reader frames. Speed remains the build script's default and the original speed kit can be installed again. See [OPT-026](../docs/optimizations/026-profile-guided-aot.md).

Validate the ART v001 profile's DEX location checksums against the APK entry CRC32 values and its DEX index ranges. Put `input.prof` in `~/aosp/pkg/weread-aot-speed-profile/` on the build host.

```sh
android/aot-weread-on-build-host.sh speed-profile
```

The candidate directory contains `base.odex`, `base.odex.sha256`, `boot.sha256`, `filter`, and `input.prof.sha256`. Copy the odex and its two installation checksums to the stopped Kindle for `android-odex-install.sh`. Keep the original speed kit and the installer backup. Only the compiled artifact is needed on the Kindle.
