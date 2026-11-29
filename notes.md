# Android bring-up log

This condensed chronological record covers the first Binder and Android bring-up through 2026-10-28. The [project README](README.md) describes the later Kairos product. See the [build guide](android/README.md) for commands and the [optimization archive](docs/optimizations/README.md) for measurements, trial conditions, and rollback decisions.

## 2026-10-25 and 2026-10-26

### Container bootstrap

The Binder v8 proof of concept and the initial bionic servicemanager confirmed that a 32-bit Android build could use the Kindle's vndbinder. The first `kindle-eng` package used a 512 MiB system image and a 256 MiB initial data image. See the [Binder and device notes](poc/README.md).

The container init changes support inactive SELinux, skip service-domain calculation and socket labeling when labels are absent, and accept the bionic property-area `-2` result only when creation succeeded and the unavailable operation was SELinux labeling. Property writes and service-control requests stay restricted to the authorized Android identities. A private vndbinder node leaves the host node's permissions intact. The start and stop paths serialize with a lock and verify PID, start time, namespaces, and root identity.

The first device attempts exposed BusyBox's integer-only `sleep`, a readiness command that inherited the wrong PATH, and a Binder context-manager UID retained from the earlier root PoC. The container servicemanager runs as root to match that retained UID. The property and log round trips needed readiness checks. Asynchronous logd delivery also required bounded retries that send and read the marker again.

Two consecutive starts passed immediate property, service, Binder, logd, and memfd checks. The Binder probe returned 42 and 2026 for requests 41 and 2025. The AOSP-linked memfd test passed writable sharing, size sealing, pin/unpin, and rejection of future writable mappings after sealing. Each stop released loop devices and mounts. The native mount, Binder device permissions, and sleep-prevention value were verified after cleanup. The offline Linux lifecycle suite rejected stale identities, PID 1, and live host PIDs.

### Graphics and recovery

The first graphics build added software EGL and memfd gralloc. Device checks covered imported buffers across processes and within a process, RGBX/RGBA/RGB565 GLES readback, hwtcon output, and SurfaceFlinger composition readback. Bounded trials restored the previous visible framebuffer. The original display-only path preserved KOReader's event loop and used a separate recovery watchdog. The [display bring-up guide](android/README.md#display-bring-up) records the probe commands.

A separate native WeRead client was evaluated and later retired. An ARM64 Qt release was unsuitable for direct execution on ARMv7. The local native prototype established basic network, cache, pagination, and short display feasibility. During an early display experiment, process state and a redraw did not establish touch recovery. The owner confirmed interaction only after an application-level KOReader restart. That experience informed the independent watchdog and explicit physical touch acceptance. See [repository scope](docs/repository-scope.md).

## 2026-10-27

### Android framework and storage

The framework trials verified the zygote protocol, system_server and Binder services, software Canvas rendering, and no physical display updates in headless mode. Full boot reached `sys.boot_completed=1`, unlocked Android user 0, verified a write/read/delete cycle through private FUSE, and held the native-independent Android Launcher and SystemUI stable for the test period. The guest used a dedicated memory cgroup and its test watchdog stayed outside that group.

The 256 MiB data image was expanded to 1 GiB while preserving a verified backup. The first filesystem check detected resize-inode metadata that needed correction. The installer now verifies the resized copy before replacing the original. The runtime and full-system installers stage and check their updates while the guest is stopped. Incremental packages retain the installed app and data image.

### APK installation and framework compatibility

| Package detail | Verified value |
|---|---|
| Package | `com.tencent.weread.eink` |
| Version name and code | 2.1.2 / 10245900 |
| SDK | minSdk 24, targetSdk 31 |
| Entry activity | `com.tencent.weread.LauncherActivity` |
| APK SHA-256 | `04d86bcdc1bbd77cab4ecc4d1c04e869d76dbabc79c60c52a707c64fc3e4b75f` |
| Signing certificate SHA-256 | `e4dd2f049941989ffafa45aef52eda9701372c27bc1708e89c217935140bfa1c` |

The tested APK had ARMv7 and ARM64 libraries and thirteen version-037 DEX files. Offline apksig validation for API 25 passed with a v2 signature. This recorded the certificate presented by the APK. Staging exposes only the single verified APK read-only to the Android installer.

An initial interpret-only install spent its bounded window verifying DEX files and triggered three OOM kills in the guest. The ARMv7 verify-at-runtime install deferred verification to class loading and succeeded, with dex2oat taking 11.961 s and zero OOM kills. The launch check waits for ActivityManager's actual `Displayed` event and verifies the resumed Activity and PID independently of the `am start` return.

The app's bundled SQLite library bypassed the original libcutils ashmem abstraction and failed creating a CursorWindow. Preloading the patched libcutils in zygote provided the memfd symbols to Android's app linker namespace. The next incompatibility was WebView 52 probing for a GLES2 pbuffer with the software GLES1 driver. The eng WebView flags selected software startup. Diagnostic captures used the Android composition buffer because standard FBO-based screencap was unavailable.

### Networking and foreground interaction

The ARMv7 slirp4netns helper provided a private TAP-backed Ethernet connection while host routes and firewall rules stayed unchanged. Android validated its default network and resolved DNS, completed normal certificate-verified HTTPS, and loaded the app online. Online tests verified QR login, persisted login, and bookshelf loading. Captures and account data stayed in private storage.

A short physical output probe posted one frame and restored its saved pixels. KOReader later stopped responding to touch. Sleep and wake did not restore it, and the owner confirmed an application-level restart restored touch. The old overlay probe remained gated. Separate tests verified native pause/resume and an exclusive touch grab before combining the two.

The foreground trial exposed only the private touchscreen device, waited for Android EventHub to own the grab, paused Xorg and awesome, then enabled display. Recovery stopped Android, restored pixels, resumed and redrew native Home, restored sleep prevention, and released the held framework session. The owner twice confirmed native Home responded to taps. The five offline recovery cases passed. See the [foreground trial design](docs/foreground-session.md).

### Reading performance

Early valid touch delivery coexisted with slow app work. Initial taps could take several seconds to draw and navigation could take tens of seconds. Major faults and I/O wait under memory pressure motivated smaller system builds, less JNI overhead, AOT, and stricter timing and pixel review. A trial with multiple changes reduced cgroup limit hits from roughly 7,000–31,000 to about 1,700–4,800 without OOM kills, but cold startup remained variable. See [system trimming](docs/optimizations/003-trim-system.md), [CheckJNI](docs/optimizations/004-checkjni.md), and [speed AOT](docs/optimizations/005-speed-aot.md).

Subsequent runs used host-headroom-aware budgeting, direct image I/O, disabled animations, native asynchronous taps, and pre/post frame review. Twelve verified page turns supported adopting damage refresh, with swap rectangle still disabled. The frame logs established driver-submission timing separately from synchronous refresh waits. Space AOT reduced disk size without a demonstrated launch benefit, so speed AOT was restored. See the [benchmark protocol](docs/performance-bench.md).

In paired 416 MiB trials, early Android launcher reclaim reached content in 43.453 and 48.858 s against 119.208 s for late reclaim. The verified frames matched. The installed automatic configuration reached content in 61.306 s with zero OOM kills and successful recovery. This timing starts at the application launch request. See [early reclaim](docs/optimizations/019-early-home-reclaim.md).

APK cache release showed no startup advantage. The completed boot probe handoff reclaimed about 4.5 MiB and was adopted without a timing claim. Separate startup phase reporting distinguished Android boot and diagnostic checks from app content draw. The idempotent settings helper reduced its median steady-state time from 3.77 to 0.99 s. Overlapping stability checks reduced an explicit wait but showed no end-to-end benefit, so the default stayed serial. See [OPT-021 through OPT-025](docs/optimizations/README.md).

### Profile AOT and foreground follow-up

At 384 MiB, matched speed-profile trials reduced content-window time from 43.432 s to 20.061, 18.968, and 18.557 s. All three frames matched the baseline with zero OOM kills. The trial used ART code indices with matching DEX checksums, and the profile odex shrank from 170,148,264 to 82,641,320 bytes. The device adopted this odex while keeping the original speed kit. The build script still defaulted to speed. See [OPT-026](docs/optimizations/026-profile-guided-aot.md).

The first four physical page-turn cycles passed pixel review on-device. A later owner-observed run classed four more as reviewed and confirmed clear text and normal native Home recovery. Reading responsiveness and panel flashing were separate acceptance questions from startup timing.

A class-coverage candidate expanded coverage from 4,409 to 12,226 method indices and produced an 85,057,960-byte odex. In the foreground trial, warm turns were faster within the small cohort, while the first turn remained about 2.55 s. The owner described intermittent comment delays and reported a black screen near the session deadline. A native redraw restored a responsive Home. The source of the black screen remained unresolved, and SSH went offline before rollback could be confirmed. See [OPT-027](docs/optimizations/027-profile-class-coverage.md).

## 2026-10-28

### Headless input diagnostics

After the device became reachable, the installed odex was rolled back to the accepted profile. The headless input helper required zero physical frames and no touchscreen node, and it rejected a page-turn loop on the bookshelf. An initial real virtual turn was delivered but failed the return-frame comparison. Bounded stable captures and explicit failure-stage reporting improved the test.

The repeat passed a verified forward and return cycle, with no physical frames or touch device. Input submission took 21.427 and 23.078 ms. Another run completed twelve virtual inputs and verified its return to the starting frame. The old comment target did not match the current page in either run, so the comment replay was skipped. These trials established the diagnostic path. See [OPT-028](docs/optimizations/028-headless-input-diagnostics.md).
