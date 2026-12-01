# Installing Kairos from a prebuilt release

Prebuilt development bundles let you install Kairos on a supported Kindle without checking out or compiling AOSP. Each bundle contains the compiled Android 7.1.2 container rootfs, `system.img`, initial `data.img`, Kindle runtime helpers, pinned static ARMv7 `slirp4netns` v1.3.6, host scripts, and the Kairos Kindle Library Scriptlet.

No third-party Android APKs (such as WeRead or Orion Viewer) are bundled. Install your own compatible APKs after setup via **Kairos → Manage apps → Install an APK**.

## Tested environment and scenarios

Kairos is an unreleased **0.1 development build**. Treat prebuilt bundles as experimental software and back up your device before installing.

### Tested hardware and firmware

| Item | Colorsoft (1 GiB RAM) | Paperwhite 5 / M2L3EK (512 MiB RAM) |
|---|---|---|
| Device | Kindle Colorsoft (`SeaBreeze` / `Bellatrix4`, MediaTek MT8512 dual Cortex-A7, 1 GiB RAM + 128 MiB swap) | Kindle Paperwhite 5 (`M2L3EK` / `Malbec` / `Bellatrix`, MediaTek MT8110 dual Cortex-A53 32-bit, ~474 MiB RAM + 128 MiB zram) |
| Panel | `/dev/fb0` via `hwtcon_v2`, 1272×1696 visible (300 dpi, 32-bpp RGBX) | `/dev/fb0` via `hwtcon_v2`, 1236×1648 visible (300 dpi, 8-bpp `Y8` grayscale) |
| Input | `event1` (multitouch touchscreen, e.g. `pt_mt`), `event0` (`bd71828-pwrkey`) | `event1` (multitouch touchscreen, e.g. `pt_mt` / `goodix-ts`), `event0` (`bd71828-pwrkey`) |
| Firmware / Kernel | `5.19.5` / `5.15.41-lab126` (`armv7l`, 64-bit Binder v8, `F_SEAL_FUTURE_WRITE`) | `5.19.2` / `4.9.77-lab126` (`armv7l`, 32-bit Binder v7, `F_SEAL_WRITE` fallback) |
| Install paths | Scripts & images: `/mnt/base-us/android` (`ext4`) | Scripts/runtime: `/var/local/kairos` (`ext3`); images (`system.img`/`data.img`): `/mnt/base-us/android` (`vfat,noexec`) |
| Bundle target | `kairos-0.1-dev-<commit>-colorsoft.tar.gz` | `kairos-0.1-dev-<commit>-pw5.tar.gz` |
| Jailbreak prerequisites | Root SSH access, `SH_Integration` (`/var/local/kmc/kindlehf/bin/sh_integration_launcher`), standalone `FBInk` (`/mnt/us/libkh/bin/fbink`), BusyBox with `flock`. KOReader is **not** required. | Same prerequisites. Exit KOReader before launching Kairos so the 512 MiB host retains maximum `MemAvailable`. |

### Verified scenarios

- **Kindle Library launch and return (Colorsoft & Paperwhite 5, physical):** Opening **Kairos** from Kindle Library, native startup progress, cancelling during startup, and swiping down from the top edge to **Exit Kairos**, **Continue**, or **Return to apps**, restoring native Kindle Home cleanly.
- **WeRead e-ink (`com.tencent.weread.eink`, ARMv7, unmodified signed APK):**
  - *Colorsoft (physical):* QR login, online/cached book reading, page turns, top-edge pull-down exit menu, and short physical sleep/wake via the Kindle power button.
  - *Paperwhite 5 (physical):* Fresh split-storage prebuilt install, native UI stop/restore with a 288 MiB Android budget, installing WeRead via Kairos App Manager, launching and reading, and clean return to Kindle Home (waiting for `frameworkStarted=1`).
- **Orion Viewer (`0.97.4`, ARMv7) (virtual/headless):** Installation, data retention, virtual-display PDF rendering, page cycling, and return. Physical reading remains pending.
- **Kairos App Manager (virtual/headless + physical):** APK inbox inspection, install/cancel/update/downgrade/uninstall, private data retention across updates, and per-app storage reporting.
- **Isolation and recovery (host + device):** Private mount/PID/UTS/IPC/network namespaces (`slirp4netns`), memory cgroup budget preserving a host reserve (64 MiB on 1 GiB devices, 32 MiB on 512 MiB devices), watchdog recovery after owner loss, `/var/local` permission sanitization before container start on split-storage installs, and offline installer checks (`tests/test_prebuilt_install.py`).
- **Host memory & Kindle UI stop (`KINDLE_UI=auto|stop|fallback|keep`):** On 512 MiB devices (Paperwhite 5), sessions always set `vm.overcommit_memory=1` (`ANDROID_HOST_OVERCOMMIT=auto|always|keep`) and stop the native Kindle UI jobs while Android runs. On 1 GiB devices (Colorsoft), `KINDLE_UI=auto` keeps the native UI when `MemAvailable >= 448 MiB`, and automatically falls back to stopping the native UI when headroom is below 448 MiB (observed on newer firmware such as `5.20.x`). Recovery restarts any stopped jobs in canonical order, waits for `frameworkStarted=1`, returns to Kindle Home, and restores overcommit if changed.

### Untested scenarios and known limitations

- **Other Kindle models and firmware versions:** Untested. Different resolutions, touch event nodes, `hwtcon` interfaces, or kernel features will likely fail or require porting. Colorsoft and Paperwhite 5 bundles are **not** interchangeable (Binder v8 vs v7).
- **Paperwhite 5 512 MiB headroom:** Heavy third-party apps remain tighter on memory than on 1 GiB Colorsoft; exit KOReader before launching Kairos and expect a ~50–60 s cold startup plus native UI restart on exit.
- **Long sessions, deep sleep, and battery impact:** Long-duration reading, extended suspend/hibernation, and battery drain remain unmeasured.
- **Clean-device end-to-end prebuilt install:** The Paperwhite 5 prebuilt bundle passed fresh split installation on a real M2L3EK and in `eink-emulator`; the Colorsoft prebuilt bundle has not yet been independently verified on a second blank Colorsoft.
- **App compatibility:** Apps must support Android 7.1 (API 25), ARMv7 (or universal), and CPU/software rendering. No GLES2/GPU acceleration, no Google Play Services, and no split `.apks`/`.xapk` bundles.

## Fresh installation

The prebuilt installer refuses to overwrite an existing `/mnt/base-us/android` (or `/var/local/kairos` on split-storage Kindles) so it cannot clobber existing `data.img` state. On devices where `/mnt/base-us` is `vfat`/`noexec` (such as Paperwhite 5), `install-prebuilt.sh` automatically installs the ~8 MiB runtime/scripts into `/var/local/kairos` (`ext3`) and keeps `system.img`/`data.img` in `/mnt/base-us/android`.

In the commands below, set `KAIROS_DIR` to your runtime directory:
- **Colorsoft:** `KAIROS_DIR=/mnt/base-us/android`
- **Paperwhite 5:** `KAIROS_DIR=/var/local/kairos`

### Storage requirements

- Keep at least **1.2 GiB** free on `/mnt/base-us` while extracting and installing (~170–210 MiB archive + ~800 MiB installed images; delete the downloaded archive after installation). On split-storage Kindles, also keep at least **32 MiB** free on `/var/local`.
- If you plan to install large apps such as WeRead and expand `data.img` from 256 MiB to 1 GiB, keep at least **1.5 GiB** free after installation for staging and backup.

### Steps

1. Download the bundle matching your Kindle model (`colorsoft` or `pw5`) and its `.sha256` file from the [GitHub Releases](https://github.com/zellux/kairos/releases) page:
   - **Colorsoft:** `kairos-0.1-dev-<commit>-colorsoft.tar.gz`
   - **Paperwhite 5 (M2L3EK):** `kairos-0.1-dev-<commit>-pw5.tar.gz`
2. Verify the archive checksum on your computer:

```sh
shasum -a 256 -c kairos-0.1-dev-<commit>-<target>.tar.gz.sha256
```

3. Copy the verified `.tar.gz` to `/mnt/base-us/kairos-pkg/` on your awake Kindle over SSH (adjust `KINDLE` and port as needed):

```sh
export KINDLE=kindle.example.com
ssh -p 2222 "root@$KINDLE" 'mkdir -p /mnt/base-us/kairos-pkg'
scp -P 2222 kairos-0.1-dev-<commit>-<target>.tar.gz "root@$KINDLE:/mnt/base-us/kairos-pkg/"
```

4. SSH into the Kindle as `root`, extract the archive, and run the installer:

```sh
ssh -p 2222 "root@$KINDLE"
cd /mnt/base-us/kairos-pkg
tar -xzf kairos-0.1-dev-<commit>-<target>.tar.gz
cd kairos-0.1-dev-<commit>-<target>
sh ./install-prebuilt.sh
```

`install-prebuilt.sh` verifies all checksums (`SHA256SUMS`, `images.sha256`, `reader-host-update.sha256`, `READER_SHA256SUMS`), installs the runtime and images, and registers the **Kairos** entry in Kindle Library (`/mnt/us/documents/Kairos.sh`).

5. Once `KAIROS_PREBUILT_INSTALL_PASS` is printed, remove the temporary staging directory to reclaim space:

```sh
rm -rf /mnt/base-us/kairos-pkg
```

6. *(Recommended for WeRead and other large apps)* Expand `data.img` from 256 MiB to 1 GiB while Kairos is stopped (requires 1.5 GiB free; keeps a verified backup as `data.img.before-apps`):

```sh
cd "$KAIROS_DIR"   # /mnt/base-us/android on Colorsoft, /var/local/kairos on Paperwhite 5
./android-grow-data.sh
```

7. Open **Kairos** from Kindle Library. Follow [Manage apps](app-management/user-guide.md) to install ARMv7 Android 7.1 APKs from `kairos/apks`.

### Note for apps using Android WebView (including WeRead)

Android 7.1's `eng` WebView 52 tries to initialize a GLES2 pbuffer unless configured for software rendering. After starting Kairos once (so `/data/local/tmp` exists in `data.img`), run the following once over SSH while Kairos is stopped:

```sh
cd "$KAIROS_DIR"   # /mnt/base-us/android on Colorsoft, /var/local/kairos on Paperwhite 5
./android-start.sh
./android-shell.sh /system/bin/sh -c \
  'printf "%s\n" "webview --disable-gpu --disable-gpu-compositing --disable-gpu-rasterization --disable-webgl --skip-gpu-data-loading" >/data/local/tmp/webview-command-line && chmod 0644 /data/local/tmp/webview-command-line'
./android-stop.sh
```

## Updating an existing installation (preserving `data.img`)

`install-prebuilt.sh` intentionally refuses to overwrite an existing install. To update from a newer prebuilt bundle while keeping your installed Android apps and data (`data.img`), confirm Kairos is stopped first (`"$KAIROS_DIR/android-reader.sh" status kairos` prints `stopped`):

1. Extract and verify the new bundle on your Kindle:

```sh
cd /mnt/base-us/kairos-pkg/kairos-0.1-dev-<commit>-<target>
busybox sha256sum -c SHA256SUMS
```

2. Update host scripts, startup assets, and the Kindle Library entry:

```sh
tar -xzf reader-host-update.tgz -C "$KAIROS_DIR"
(cd "$KAIROS_DIR" && busybox sha256sum -c READER_SHA256SUMS >/dev/null)
"$KAIROS_DIR/android-install-reader.sh" check kairos
"$KAIROS_DIR/android-install-reader.sh" install kairos
```

3. If the new release also updated `system.img`, `root.tgz`, or native helpers (`container-enter`, `kindle-input-test`, `kindle-loop-cache`, `slirp4netns`, `kindle-launch-probe.jar`), update them while keeping `/mnt/base-us/android/data.img` untouched:

```sh
IMAGES_DIR=/mnt/base-us/android
tar -xzf root.tgz -C "$KAIROS_DIR"
for helper in container-enter kindle-input-test kindle-loop-cache slirp4netns; do
  cp "$helper" "$KAIROS_DIR/$helper"
  chmod 0755 "$KAIROS_DIR/$helper"
done
cp kindle-launch-probe.jar "$KAIROS_DIR/kindle-launch-probe.jar"
chmod 0644 "$KAIROS_DIR/kindle-launch-probe.jar"
gzip -dc system.img.gz >"$IMAGES_DIR/system.img.new"
expected=$(busybox awk '$2 == "system.img" {print $1}' images.sha256)
actual=$(busybox sha256sum "$IMAGES_DIR/system.img.new" | busybox awk '{print $1}')
[ "$actual" = "$expected" ] && mv "$IMAGES_DIR/system.img" "$IMAGES_DIR/system.img.prev" && mv "$IMAGES_DIR/system.img.new" "$IMAGES_DIR/system.img"
```

Once the updated build boots cleanly, you can delete `$IMAGES_DIR/system.img.prev` and `/mnt/base-us/kairos-pkg`.

## Recovery and uninstall

- To stop an active session or run journaled recovery:

```sh
cd "$KAIROS_DIR"   # /mnt/base-us/android on Colorsoft, /var/local/kairos on Paperwhite 5
./android-reader.sh status kairos
./android-reader.sh stop kairos
./android-reader.sh recover kairos
```

- To remove the **Kairos** entry from Kindle Library (keeps images and `data.img`):

```sh
cd "$KAIROS_DIR"
./android-install-reader.sh uninstall kairos
```

- To remove Kairos completely after uninstalling the Library entry and confirming Android is stopped, delete `/mnt/base-us/android` (and `/var/local/kairos` on split-storage Kindles such as Paperwhite 5).

## Upstream components

Prebuilt bundles include binaries compiled from:

- **AOSP `android-7.1.2_r39`** ([source manifest](https://android.googlesource.com/platform/manifest)) with the device tree and patches in this repository.
- **slirp4netns `v1.3.6`** (`armv7l` static binary, [upstream release](https://github.com/rootless-containers/slirp4netns/releases/tag/v1.3.6)).
