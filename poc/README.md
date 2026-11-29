# Kindle Android proof of concept

These notes cover the October 2026 device survey, Binder proof of concept, and design that led to Kairos. The [Android build and diagnostics guide](../android/README.md) covers the working container, and the [production guide](../docs/launch-and-return.md) covers launch and recovery.

## Surveyed device

| Item | Observation |
|---|---|
| Model | Kindle Colorsoft, SeaBreeze on Bellatrix4, 300 dpi |
| Firmware | 5.19.5 (`058-juno_1905_seabreeze_bellatrix4-479428`) |
| Kernel | `5.15.41-lab126`, armv7l, SMP PREEMPT, built with GCC 11.3 |
| SoC | MediaTek MT8512, two Cortex-A7 cores, no GPU exposed to Android |
| Memory | About 1 GiB total, about 450 MiB available with native Home running in the initial survey, and 128 MiB swap |
| Display | `/dev/fb0` via hwtcon_v2, 1272×1696 visible, 1272×3392 virtual, 32 bpp, 5088-byte stride |
| Input | `event1` is the `pt_mt` touchscreen, and `event0` is the `bd71828-pwrkey` power key |
| Storage | `/mnt/base-us` is an ext4 loop mount. `/mnt/us` is its FUSE view with `nosuid,nodev`. |
| Development access | Device SSH with a configured public key. Wi-Fi may disconnect when the device sleeps. |

The kernel offers Binder protocol v8, memfd, UTS/IPC/user/PID/network namespaces, freezer and memory cgroups, loop devices, squashfs, FUSE, and ext4. Memory cgroup v1 is mounted at `/sys/fs/cgroup/memory`; PSI and kernel lowmemorykiller were absent. The survey found no ashmem device, overlayfs, ION, or DMA-BUF heap. SELinux was built into the kernel but inactive. Loadable modules use MODVERSIONS.

## Binder validation

The Android API 25 Google APIs ARMv7 emulator image (`armeabi-v7a-25_r18.zip`) supplied a usable bionic linker and libraries. Its servicemanager exited with `binder: kernel driver version (8) differs from user space version (7)`. Binder v7 and v8 use different structure layouts. The ARM64 emulator image had no 32-bit library directory.

The PoC keeps servicemanager and its Binder sources from AOSP `android-7.1.1_r1` in `servicemanager/aosp/`. The compatibility tree supplies logging, the Binder header, and inactive SELinux stubs. Zig 0.17.0 built static ARMv7 binaries for Cortex-A7 without `BINDER_IPC_32BIT`. This corresponds to `TARGET_USES_64_BIT_BINDER=true` in the full AOSP product.

On the device, the process became context manager of vndbinder. A separate client found the published service and received 42 for 41 and 2026 for 2025. The server observed the sender's PID and UID, and servicemanager observed the server's death. Kindle LIPC continued to use the separate native binder device.

A later full `kindle-eng` build used the bionic servicemanager, real libselinux, and the standard `service` CLI. The v8 context manager and `service list` and `service check` worked inside the private rootfs. The missing SELinux service-context file produced a diagnostic on this inactive-SELinux device. This CLI check exercised Binder without allocating ashmem. The later container smoke test verified memfd separately.

## Reproduce the small Binder test

Build the static tools from the repository root with Zig in `PATH` or set the full path explicitly.

```sh
ZIG=/path/to/zig poc/servicemanager/build.sh
```

Create `/mnt/base-us/android-poc/rootfs` on the Kindle with `system/bin`, `dev`, `proc`, `sys`, and `data`. Copy `servicemanager`, `bctest`, and `bcping` from the ignored `poc/servicemanager/out/` into `system/bin`, and put `sm-start.sh` in `/mnt/base-us/android-poc`. On a Kindle with no Android container running, run the following as root.

```sh
cd /mnt/base-us/android-poc
setsid busybox unshare -m sh sm-start.sh >sm.log 2>&1 </dev/null &
P=$!
```

Wait for `sm.pid` to contain the running servicemanager PID before entering its mount namespace.

```sh
P=$(cat sm.pid)
NS="busybox nsenter --mount=/proc/$P/ns/mnt busybox chroot /mnt/base-us/android-poc/rootfs"
$NS /system/bin/bcping serve wereader.ping &
SERVER=$!
$NS /system/bin/bcping ping wereader.ping 41
kill "$SERVER"
kill "$P"
```

The client should report `got 42`. The private mounts disappear when the namespace is no longer in use. BusyBox provides `unshare`, `nsenter`, and `chroot`, and the rootfs path passed after namespace entry must be absolute. In-process publish and lookup can return 0 because Binder returns the owner its local object. Use separate processes to test remote handles.

## Android architecture

- **Product and Binder.** The [Kindle device tree](../android/device/wereader/kindle/) builds ARMv7 user space on the Kindle kernel with the v8 Binder ABI. It uses a 32-bit zygote, low-RAM configuration, and no bundled kernel, bootloader, or recovery. Android opens `/dev/binder` inside its namespace, where the host makes vndbinder available through a private node.
- **Memory and bootstrap.** The libcutils patch retains ashmem where present and uses memfd, fixed-size seals, and future-write sealing on this Kindle. ART, MemoryFile, CursorWindow, and other libcutils clients can use the fallback. Container init takes its hardware identity from the product instead of the host command line. It uses a supplied device tree under `/dev` and starts with private namespaces and read-only host controls. Android runs in a memory cgroup during full-system trials.
- **Rendering.** SurfaceFlinger selects libagl's GLES 1 software path, and the framework uses software Canvas for app rendering. Apps that require GLES 2, hardware-backed views, or WebGL need separate compatibility checks. The memfd gralloc copies into the visible half of the framebuffer and sends explicit hwtcon updates. The HAL leaves the display mode unchanged. The initial hardware composer plan gave way to damage tracking in the software composition path. [FBInk reference implementation](https://github.com/NiLuJe/FBInk)
- **Input and power.** The touchscreen descriptor matches panel coordinates. The foreground session makes Android EventHub own an exclusive touch grab and pauses the native display clients while Android draws. Power remains with Kindle powerd, and the production session handles sleep and wake. The device survey found two `fp9967` backlight channels with maximum 2047 and a `bd71827_bat` battery node. Audio uses a stub.
- **Networking.** The surveyed kernel had TUN, bridge, and iptables NAT/MASQUERADE, with no veth, macvlan, or ipvlan. The implemented app network uses a private namespace and user-space slirp with Kindle Wi-Fi managed by the host.
- **Storage and diagnostics.** The host mounts the ext4 system image read-only and keeps writable Android state in a separate ext4 data image. Android emulated storage comes from private `/data/media` via FUSE. Developer access uses the host scripts and `android-shell.sh`, with logcat and host kernel diagnostics available independently.

## Build host setup

The validated build used an x86-64 Linux host and the [Ubuntu 16.04 builder](../android/docker/Dockerfile), with OpenJDK 8, Python 2.7, and a 4 GiB Jack heap. Plan disk space for roughly 40 GB source, 80 GB build output, and a separate compiler cache. A setup with at least 16 GB RAM and 250 GB SSD space leaves room for build intermediates. Keep the Docker builder UID and GID aligned with the account that owns the mounted source and output.

With the AOSP `repo` launcher on the build host, initialize the pinned source tree.

```sh
mkdir -p "$HOME/aosp/src" "$HOME/aosp/out" "$HOME/aosp/ccache"
cd "$HOME/aosp/src"
repo init -u https://android.googlesource.com/platform/manifest -b android-7.1.2_r39 --depth=1
repo sync -c -j8 --no-tags --no-clone-bundle --fail-fast
```

From a copy of the Kairos checkout on the build host, create the builder image.

```sh
docker build --build-arg UID="$(id -u)" --build-arg GID="$(id -g)" \
  -t aosp-7.1-builder android/docker
```

The builder sets `LC_ALL=C` and `ANDROID_JACK_VM_ARGS`. Its Java configuration enables the legacy TLS versions used by the local Jack client/server channel. In the original build, changing only `JACK_SERVER_VM_ARGUMENTS` was insufficient because the build system overrode it. Finish the device-tree sync, `lunch kindle-eng`, and packaging with the [Android guide](../android/README.md).

## Panel observations

The device accepted seven full-panel FBInk waveform calls with refresh completion enabled. These approximate timings include process startup.

| Waveform | A2 | DU | REAGL | GL16 | GC16 | GCC16 | GLRC16 |
|---|---:|---:|---:|---:|---:|---:|---:|
| Elapsed (ms) | 120 | 160 | 230 | 240 | 300 | 400 | 410 |

All seven test lines appeared at the expected locations. KOReader and FBInk used rows 0–1695 of the virtual buffer, supporting direct pixel writes plus an explicit refresh. The early overlays established drawing and pixel restore. Full interactive handoff required separately confirming touch ownership and native Home recovery. The [foreground trial](../docs/foreground-session.md) and [reader acceptance ledger](../docs/reader-acceptance.tsv) document that follow-up.
