# Installing Kairos from a prebuilt release

Prebuilt development bundles let you install Kairos on a supported Kindle without checking out or compiling AOSP. Each bundle contains the compiled Android 7.1.2 container rootfs, `system.img`, initial `data.img`, Kindle runtime helpers, pinned static ARMv7 `slirp4netns` v1.3.6, host scripts, and the Kairos Kindle Library Scriptlet.

No third-party Android APKs (such as WeRead or Orion Viewer) are bundled. Install your own compatible APKs after setup via **Kairos → Manage apps → Install an APK**.

## Tested environment and scenarios

Kairos is an unreleased **0.1 development build**. Treat prebuilt bundles as experimental software and back up your device before installing.

### Tested hardware and firmware

| Item | Colorsoft (verified physical) | Paperwhite 5 / M2L3EK (experimental port) |
|---|---|---|
| Device | Kindle Colorsoft (`SeaBreeze` / `Bellatrix4`, MediaTek MT8512 dual Cortex-A7, 1 GiB RAM + 128 MiB swap) | Kindle Paperwhite 5 (`M2L3EK` / `Malbec` / `Bellatrix`, MediaTek MT8110 dual Cortex-A53 32-bit, ~474 MiB RAM + 128 MiB zram) |
| Panel | `/dev/fb0` via `hwtcon_v2`, 1272×1696 visible (300 dpi, 32-bpp RGBX) | `/dev/fb0` via `hwtcon_v2`, 1236×1648 visible (300 dpi, 8-bpp `Y8` grayscale) |
| Input | `event1` (`pt_mt` touchscreen), `event0` (`bd71828-pwrkey`) | `event1` (`pt_mt` 0..1235×0..1647), `event0` (`bd71828-pwrkey`) |
| Firmware / Kernel | `5.19.5` / `5.15.41-lab126` (`armv7l`, 64-bit Binder v8, `F_SEAL_FUTURE_WRITE`) | `5.19.2` / `4.9.77-lab126` (`armv7l`, 32-bit Binder v7, `F_SEAL_WRITE` fallback) |
| Storage layout | Single directory `/mnt/base-us/android` (`ext4`) | Split layout: runtime/scripts in `/var/local/kairos` (`ext3`), `system.img`/`data.img` in `/mnt/base-us/android` (`vfat,noexec`) |
| Bundle target | `kairos-0.1-dev-<commit>-colorsoft.tar.gz` | `kairos-0.1-dev-<commit>-pw5.tar.gz` |
| Jailbreak prerequisites | Root SSH access, `SH_Integration` (`/var/local/kmc/kindlehf/bin/sh_integration_launcher`), standalone `FBInk` (`/mnt/us/libkh/bin/fbink`), BusyBox with `flock`. KOReader is **not** required. | Same prerequisites. Exit KOReader before launching Kairos so the 512 MiB host retains maximum `MemAvailable`. |

### Verified scenarios

- **Kindle Library launch and return (Colorsoft, physical):** Opening **Kairos** from Kindle Library, native startup progress, cancelling during startup, and swiping down from the top edge to **Exit Kairos**, **Continue**, or **Return to apps**, restoring native Kindle Home cleanly.
- **WeRead e-ink (`com.tencent.weread.eink` 2.1.2, ARMv7, unmodified signed APK) (Colorsoft, physical):** QR login, online/cached book reading, page turns, top-edge pull-down exit menu, and short physical sleep/wake via the Kindle power button.
- **Paperwhite 5 / M2L3EK bring-up (headless on device):** Split-storage `install-prebuilt.sh` into `/var/local/kairos` + `/mnt/base-us/android`, 32-bit Binder v7 container start (`init`/`logd`/`servicemanager`), Linux 4.9 `memfd` `F_SEAL_WRITE` fallback (`kindle_memfd_test`), offscreen software EGL/GLES + 1236×1648 `Y8` `gralloc.kindle.so` query (`kindle_graphics_test`), private `slirp4netns` networking, and full Android `sys.boot_completed=1` headless boot with 21 rendered frames at a 160 MiB cgroup budget. Physical foreground touch/display handoff and WeRead reading on M2L3EK remain pending.
- **Orion Viewer (`0.97.4`, ARMv7) (virtual/headless):** Installation, data retention, virtual-display PDF rendering, page cycling, and return. Physical reading remains pending.
- **Kairos App Manager (virtual/headless):** APK inbox inspection, install/cancel/update/downgrade/uninstall, private data retention across updates, and per-app storage reporting. Manual USB copy/eject ergonomics remain separate.
- **Isolation and recovery (host + device):** Private mount/PID/UTS/IPC/network namespaces (`slirp4netns`), memory cgroup budget preserving a host reserve (64 MiB on 1 GiB devices, 32 MiB on 512 MiB devices), watchdog recovery after owner loss, and offline installer checks (`tests/test_prebuilt_install.py`).
- **512 MiB host memory (Paperwhite 5):** While Android runs, the session sets `vm.overcommit_memory=1` (`ANDROID_HOST_OVERCOMMIT=auto|always|keep`) and stops the native `framework` (cvm) and `kppmainapp` upstart jobs (`KINDLE_UI=auto|stop|keep`). Both default to on for 512 MiB devices and off otherwise; recovery restarts the jobs and restores the original overcommit value.

### Untested scenarios and known limitations

- **Other Kindle models and firmware versions:** Untested. Different resolutions, touch event nodes, `hwtcon` interfaces, or kernel features will likely fail or require porting. Colorsoft and Paperwhite 5 bundles are **not** interchangeable (Binder v8 vs v7).
- **Paperwhite 5 physical reading and 512 MiB headroom:** Physical display/touch handoff and third-party APK memory headroom (such as WeRead) on the ~474 MiB Paperwhite 5 remain experimental and require closing KOReader first.
- **Long sessions, deep sleep, and battery impact:** Long-duration reading, extended suspend/hibernation, and battery drain remain unmeasured.
- **Clean-device end-to-end prebuilt install:** The Colorsoft prebuilt bundle has not been independently verified on a second blank Colorsoft; the Paperwhite 5 prebuilt bundle passed fresh split installation on M2L3EK.
- **App compatibility:** Apps must support Android 7.1 (API 25), ARMv7 (or universal), and CPU/software rendering. No GLES2/GPU acceleration, no Google Play Services, and no split `.apks`/`.xapk` bundles.

## Fresh installation

The prebuilt installer refuses to overwrite an existing `/mnt/base-us/android` (or `/var/local/kairos` on split-storage Kindles) so it cannot clobber existing `data.img` state. On devices where `/mnt/base-us` is `vfat`/`noexec` (such as Paperwhite 5), `install-prebuilt.sh` automatically installs the ~8 MiB runtime/scripts into `/var/local/kairos` (`ext3`) and keeps `system.img`/`data.img` in `/mnt/base-us/android`.

### Storage requirements

- Keep at least **1.2 GiB** free on `/mnt/base-us` while extracting and installing (~170–210 MiB archive + ~800 MiB installed images; delete the downloaded archive after installation). On split-storage Kindles, also keep at least **32 MiB** free on `/var/local`.
- If you plan to install large apps such as WeRead and expand `data.img` from 256 MiB to 1 GiB, keep at least **1.5 GiB** free after installation for staging and backup.

### Steps

1. Download the bundle matching your Kindle model (`colorsoft` or `pw5`) and its `.sha256` file from the [GitHub Releases](https://github.com/zellux/kairos/releases) page:
   - Colorsoft: `kairos-0.1-dev-<commit>-colorsoft.tar.gz`
   - Paperwhite 5 (M2L3EK): `kairos-0.1-dev-<commit>-pw5.tar.gz`
2. Verify the archive checksum on your computer:

```sh
shasum -a 256 -c kairos-0.1-dev-<commit>-colorsoft.tar.gz.sha256
```

3. Copy the verified `.tar.gz` to `/mnt/base-us/kairos-pkg/` on your awake Kindle over SSH (adjust `KINDLE` and port as needed):

```sh
export KINDLE=kindle.example.com
ssh -p 2222 "root@$KINDLE" 'mkdir -p /mnt/base-us/kairos-pkg'
scp -P 2222 kairos-0.1-dev-<commit>-colorsoft.tar.gz "root@$KINDLE:/mnt/base-us/kairos-pkg/"
```

4. SSH into the Kindle as `root`, extract the archive, and run the installer:

```sh
ssh -p 2222 "root@$KINDLE"
cd /mnt/base-us/kairos-pkg
tar -xzf kairos-0.1-dev-<commit>-colorsoft.tar.gz
cd kairos-0.1-dev-<commit>-colorsoft
sh ./install-prebuilt.sh
```

`install-prebuilt.sh` verifies all checksums (`SHA256SUMS`, `images.sha256`, `reader-host-update.sha256`, `READER_SHA256SUMS`), installs `/mnt/base-us/android`, and registers the **Kairos** entry in Kindle Library (`/mnt/us/documents/Kairos.sh`).

5. Once `KAIROS_PREBUILT_INSTALL_PASS` is printed, remove the temporary staging directory to reclaim space:

```sh
rm -rf /mnt/base-us/kairos-pkg
```

6. *(Recommended for WeRead and other large apps)* Expand `data.img` from 256 MiB to 1 GiB while Kairos is stopped (requires 1.5 GiB free; keeps a verified backup as `data.img.before-apps`):

```sh
cd /mnt/base-us/android
./android-grow-data.sh
```

7. Open **Kairos** from Kindle Library. Follow [Manage apps](app-management/user-guide.md) to install ARMv7 Android 7.1 APKs from `kairos/apks`.

### Note for apps using Android WebView (including WeRead)

Android 7.1's `eng` WebView 52 tries to initialize a GLES2 pbuffer unless configured for software rendering. After starting Kairos once (so `/data/local/tmp` exists in `data.img`), run the following once over SSH while Kairos is running, or start the base container briefly:

```sh
cd /mnt/base-us/android
./android-start.sh
./android-shell.sh /system/bin/sh -c \
  'printf "%s\n" "webview --disable-gpu --disable-gpu-compositing --disable-gpu-rasterization --disable-webgl --skip-gpu-data-loading" >/data/local/tmp/webview-command-line && chmod 0644 /data/local/tmp/webview-command-line'
./android-stop.sh
```

## Recovery and uninstall

- To stop an active session or run journaled recovery:

```sh
cd /mnt/base-us/android
./android-reader.sh status
./android-reader.sh stop
./android-reader.sh recover
```

- To remove the **Kairos** entry from Kindle Library (keeps `/mnt/base-us/android` and `data.img`):

```sh
cd /mnt/base-us/android
./android-install-reader.sh uninstall kairos
```

- To remove Kairos completely after uninstalling the Library entry and confirming Android is stopped, remove `/mnt/base-us/android`.

## Upstream components

Prebuilt bundles include binaries compiled from:

- **AOSP `android-7.1.2_r39`** ([source manifest](https://android.googlesource.com/platform/manifest)) with the device tree and patches in this repository.
- **slirp4netns `v1.3.6`** (`armv7l` static binary, [upstream release](https://github.com/rootless-containers/slirp4netns/releases/tag/v1.3.6)).
