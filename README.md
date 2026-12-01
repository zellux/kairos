# Kairos

Kairos runs Android 7.1 reading apps—such as the WeRead e-ink app and Orion Viewer—on jailbroken Kindles. Open **Kairos** from Kindle Library and swipe down from the top edge to switch apps or return to Kindle. KOReader is not required.

**Version 0.1 · in development** — experimental software; back up your device before installing.

## Supported devices & what to download

Download the prebuilt bundle matching your Kindle model from [GitHub Releases](https://github.com/zellux/kairos/releases).

| Device | Tested firmware & kernel | RAM & panel | Download asset | Status |
|---|---|---|---|---|
| **Kindle Colorsoft** (`SeaBreeze` / `Bellatrix4`) | `5.19.5` / `5.15.41-lab126` (64-bit Binder v8) | 1 GiB · 1272×1696 32-bpp | `kairos-0.1-dev-<commit>-colorsoft.tar.gz` | Verified (1 GiB RAM) |
| **Kindle Paperwhite 5** (`M2L3EK` / `Malbec`) | `5.19.2` / `4.9.77-lab126` (32-bit Binder v7) | 512 MiB · 1236×1648 8-bpp `Y8` | `kairos-0.1-dev-<commit>-pw5.tar.gz` | Verified (512 MiB RAM; stops Kindle UI while running; sleep/wake untested) |

> **Bundles are not interchangeable.** Colorsoft uses 64-bit Binder v8 (Linux 5.15) while Paperwhite 5 uses 32-bit Binder v7 (Linux 4.9) and a low-RAM build. Installing the wrong bundle will fail to boot. Other Kindle models and firmware versions are untested.

**Prerequisites on your Kindle:**
- Jailbroken Kindle with root SSH access, `SH_Integration` (`/var/local/kmc/kindlehf/bin/sh_integration_launcher`), standalone `FBInk` (`/mnt/us/libkh/bin/fbink`), and BusyBox with `flock`.
- At least **1.2 GiB** free on `/mnt/base-us` during install (plus **32 MiB** free on `/var/local` on Paperwhite 5). Plan for **1.5 GiB** free after install if you expand `data.img` to 1 GiB for large apps like WeRead.
- No third-party APKs are bundled. Bring your own ARMv7 Android 7.1 APKs (installed inside Kairos via **Manage apps → Install an APK**).

## Quick start

1. **Download and verify** the archive for your model (`colorsoft` or `pw5`) and its `.sha256` file from [GitHub Releases](https://github.com/zellux/kairos/releases):

```sh
shasum -a 256 -c kairos-0.1-dev-<commit>-<target>.tar.gz.sha256
```

2. **Copy to your awake Kindle and install** over SSH (replace `<kindle-ip>`, `<commit>`, and `<target>`):

```sh
ssh -p 2222 root@<kindle-ip> 'mkdir -p /mnt/base-us/kairos-pkg'
scp -P 2222 kairos-0.1-dev-<commit>-<target>.tar.gz root@<kindle-ip>:/mnt/base-us/kairos-pkg/
ssh -p 2222 root@<kindle-ip> '
  cd /mnt/base-us/kairos-pkg &&
  tar -xzf kairos-0.1-dev-<commit>-<target>.tar.gz &&
  cd kairos-0.1-dev-<commit>-<target> &&
  sh ./install-prebuilt.sh &&
  rm -rf /mnt/base-us/kairos-pkg
'
```

`install-prebuilt.sh` checks all checksums, installs Kairos, and adds **Kairos** to Kindle Library. On Colorsoft (`ext4`) everything installs under `/mnt/base-us/android`; on Paperwhite 5 (`vfat`/`noexec`) scripts and runtime automatically go into `/var/local/kairos` while `system.img` and `data.img` stay in `/mnt/base-us/android`.

3. **(Recommended for WeRead and other large apps)** Expand `data.img` from 256 MiB to 1 GiB while Kairos is stopped:

```sh
# Colorsoft: /mnt/base-us/android   |   Paperwhite 5: /var/local/kairos
cd /mnt/base-us/android   # or /var/local/kairos on Paperwhite 5
./android-grow-data.sh
```

4. **Launch and install apps:** Open **Kairos** in Kindle Library, tap **Manage apps → Install an APK** to install APKs copied into `kairos/apks`, and swipe down from the top edge to switch apps or exit back to Kindle.

See the full guides for details:
- [Prebuilt install, updating, WebView note, recovery & uninstall](docs/prebuilt-install.md)
- [Managing APKs and storage](docs/app-management/user-guide.md)
- [Launch, gestures, and return to Kindle](docs/launch-and-return.md)

## Screenshots

<img src="docs/screenshots/kairos-launcher.png" alt="Kairos launcher listing WeRead and Orion Viewer" width="210"> <img src="docs/screenshots/weread-startup.png" alt="WeRead e-ink startup screen on Kindle" width="210"> <img src="docs/screenshots/orion-test-pdf.png" alt="Orion Viewer rendering page one of the synthetic Kairos test PDF" width="210">

Captures from Kindle tests showing the Kairos launcher, WeRead starting up, and a PDF in Orion Viewer.

## How it works & known limits

- **Single shared container:** Runs Android 7.1.2 inside private mount, PID, UTS, IPC, and network (`slirp4netns`) namespaces directly on the Kindle kernel, with software rendering and partial e-ink refresh.
- **Memory & Kindle UI:** Enforces a memory cgroup budget while preserving a host reserve (64 MiB on 1 GiB devices; 32 MiB on 512 MiB devices). On 512 MiB Paperwhite 5, Kairos stops the native Kindle UI while Android runs (giving Android up to 288–320 MiB) and restarts it on exit. [Memory budget](docs/optimizations/040-reader-memory-guard.md) · [PW5 UI stop](docs/optimizations/083-kindle-ui-stop.md)
- **App compatibility:** Apps must support Android 7.1 (API 25), ARMv7 (or universal), and CPU/software graphics. No GPU/GLES2 acceleration, no Google Play Services, and no split `.apks`/`.xapk` bundles. [Compatibility notes](docs/app-compatibility/README.md)
- **Unmeasured areas:** Long multi-hour sessions, deep sleep, and battery impact have not been systematically measured yet.

## Performance highlights

[Over 80 documented experiments](docs/optimizations/README.md) track startup, AOT compilation, disk I/O, and graphics memory. Selected Colorsoft results:

- **Launcher startup:** cut 26% in the final same-build comparison, from 30.65 s to **22.63 s** after the host start request. [Startup comparison](docs/optimizations/081-combined-startup.md)
- **WeRead launch & size:** early launcher reclaim cut first-content time from 119.21 s to **43.45–48.86 s**; profile-guided AOT shrank compiled code from 162.3 to **78.8 MiB** and brought first-content time down to **18.56–20.06 s** in 384 MiB tests. [Launcher reclaim](docs/optimizations/019-early-home-reclaim.md) · [WeRead benchmark](docs/optimizations/026-profile-guided-aot.md)
- **Disk I/O & graphics memory:** scoped read-ahead cut median WeRead task reads on first comment open from 96.71 to **20.68 MiB**; RGB565 opaque buffers saved **12.34 MiB** for Kairos UI and **8.23 MiB** for two WeRead reader buffers. [I/O measurements](docs/optimizations/034-oat-mapping-readahead.md) · [Kairos buffers](docs/optimizations/043-kairos-opaque-buffers.md) · [WeRead buffers](docs/optimizations/080-reader-opaque-rgb565.md)

## Build from source & repository layout

To compile AOSP 7.1.2 and build your own images or release bundles, see [Build from source](docs/build-from-source.md).

- `device/` — AOSP 7.1.2 device trees (`kindle` for Colorsoft, `kindle_pw5` for Paperwhite 5), software `gralloc`/e-ink HAL, Kairos launcher/app manager, and container helpers.
- `patches/` — Minimal AOSP patches (`art`, `frameworks/base`, `frameworks/native`, `system/core`, `system/netd`).
- `host/` — Kindle-side runtime scripts (`host/kindle/`), Library Scriptlets (`host/scriptlet/`), and prebuilt installer (`host/install-prebuilt.sh`).
- `branding/` — Kairos vector mark and native startup splash assets (`1272×1696` and `1236×1648`).
- `scripts/` — Build-host sync, release packaging, asset rendering, and profiling tools.
- `docker/` — Reproducible Ubuntu 16.04 AOSP 7.1.2 builder image.
- `tests/` — Offline unit, lifecycle, recovery, and packaging test suite.
- `docs/` — Prebuilt installation, source build, app management, and optimization records.
