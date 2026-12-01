# Kairos

Kairos runs Android reading apps, including the original WeRead e-ink app, on a jailbroken Kindle Colorsoft. Open Kairos from Kindle Library and swipe down from the top edge to switch apps or return to Kindle. KOReader is optional. **Version 0.1 · in development**

## Design and limits

Kairos runs apps in one shared Android 7.1.2 container on the Kindle kernel. It keeps app data in a separate disk image, renders on the CPU, and uses partial e-ink refresh. The Kindle handles the power button, and Kairos restores Kindle Home on exit.

Apps need to work on Android 7.1 and ARMv7 with software graphics. WeRead reading and short sleep/wake passed physical testing. Orion Viewer passed virtual display and input tests. Long sessions, deep sleep, and battery impact remain unmeasured. [Compatibility](docs/app-compatibility/README.md)

**Device resources.** Sessions need at least 448 MiB of available RAM on 1 GiB devices (including a 64 MiB Kindle reserve), or a reduced 160 MiB low-RAM budget on 512 MiB Paperwhite 5 (M2L3EK, experimental). The build creates a 512 MiB system image and a 256 MiB data image. The test installation grew the data image to 1 GiB, for 1.5 GiB of image capacity before archives and backups. Growing the data image requires 1.5 GiB of free Kindle storage for staging and backup. Runtime updates also stage a copy of the system image. Apps and downloads use space inside the data image. [Memory budget](docs/optimizations/040-reader-memory-guard.md) · [Images and updates](docs/build-from-source.md#build-and-package) · [Storage guide](docs/app-management/user-guide.md#check-space-and-remove-an-app)

## Performance

An early WeRead launch still had no first frame at the **three-minute timeout**. Later, reclaiming the Android launcher earlier cut one test cohort’s WeRead first-content times from **119.21 to 43.45–48.86 seconds** after the app launch request. [Early baseline](docs/optimizations/008-memory-budget.md) · [Launcher reclaim](docs/optimizations/019-early-home-reclaim.md)

[Over 80 documented experiments](docs/optimizations/README.md) cover startup, compilation, disk I/O, and graphics memory. Selected Colorsoft results:

- In the final same-build comparison, **Kairos reached launcher readiness 26% sooner**, from 30.65 to 22.63 seconds after the host start request. [Startup comparison](docs/optimizations/081-combined-startup.md)
- Removing unused Android apps reduced **system staging size from 356 to 306 MB**. Profile-guided compilation shrank WeRead’s compiled code from **162.3 to 78.8 MiB** and cut its first-content time from 43.43 to 18.56–20.06 seconds in the 384 MiB tests. [System trimming](docs/optimizations/003-trim-system.md) · [WeRead benchmark](docs/optimizations/026-profile-guided-aot.md)
- Scoped read-ahead tuning reduced median **WeRead task reads on first comment open from 96.71 to 20.68 MiB** in two paired trials. [I/O measurements](docs/optimizations/034-oat-mapping-readahead.md)
- RGB565 halved backing capacity for the measured buffers, saving **12.34 MiB for Kairos home and menu** and **8.23 MiB for two WeRead reader buffers** in separate tests. [Kairos buffers](docs/optimizations/043-kairos-opaque-buffers.md) · [WeRead buffers](docs/optimizations/080-reader-opaque-rgb565.md)

## Test screenshots

<img src="docs/screenshots/kairos-launcher.png" alt="Kairos launcher listing WeRead and Orion Viewer" width="210"> <img src="docs/screenshots/weread-startup.png" alt="WeRead e-ink startup screen on Kindle" width="210"> <img src="docs/screenshots/orion-test-pdf.png" alt="Orion Viewer rendering page one of the synthetic Kairos test PDF" width="210">

Virtual captures from Kindle tests showing the launcher, WeRead starting up, and a synthetic PDF in Orion Viewer.

## Repository layout

- `device/` — AOSP 7.1.2 device trees (`kindle` for Colorsoft, `kindle_pw5` for Paperwhite 5), software `gralloc`/e-ink HAL, Kairos launcher/app manager, and container helpers.
- `patches/` — Minimal AOSP patches (`art`, `frameworks/base`, `frameworks/native`, `system/core`, `system/netd`).
- `host/` — Kindle-side runtime scripts (`host/kindle/`), Library Scriptlets (`host/scriptlet/`), and prebuilt installer (`host/install-prebuilt.sh`).
- `branding/` — Kairos vector mark and native startup splash assets (`1272×1696` and `1236×1648`).
- `scripts/` — Build-host sync, release packaging, asset rendering, and profiling tools.
- `docker/` — Reproducible Ubuntu 16.04 AOSP 7.1.2 builder image.
- `tests/` — Offline unit, lifecycle, recovery, and packaging test suite.
- `docs/` — Prebuilt installation, source build, app management, and optimization records.

[Prebuilt install & tested scope](docs/prebuilt-install.md) · [Build from source](docs/build-from-source.md) · [Launch & return](docs/launch-and-return.md) · [Manage apps](docs/app-management/user-guide.md)
