# Reproducible reading benchmarks

Measure the delay a reader sees during page turns and navigation. Validate the displayed page, memory pressure, and frame timing together. The [optimization archive](optimizations/README.md) records the build, conditions, measurements, and adoption or rollback decision for each change, including trials without a demonstrated benefit.

## Memory budget

`ANDROID_TEST_MEMORY_MB=320|384|416|448` sets the cgroup memory limit for a single boot trial. In full boot mode, automatic selection considers 320, 384, and 416 MiB. Other modes use 320 MiB. Admission requires host `MemAvailable` of at least the selected budget plus 64 MiB. The combined memory and swap limit is also the budget plus 64 MiB. The selected budget goes in `memory-budget.txt`. The host VM and swap settings are outside this control.

To compare budgets, keep the APK, AOT configuration, interface, and refresh policy constant. Record cold-start time, cgroup major faults and limit hits, OOM kills, and whether the native UI recovers. A 448 MiB trial requires at least 512 MiB of host available memory. Cache state varies across boots, which limits causal claims from a single run.

## Input and sample review

The older Android `input` command started a Java VM for each tap and used `WAIT_FOR_FINISH`, which could stretch the DOWN/UP interval when the app was blocked. The native `kindle_tap_test` serializes Android N MotionEvents for IInputManager and submits DOWN and UP asynchronously. It always attempts UP and records submission time separately. Acceptance by the input service is only evidence of submission.

Physical injection requires root, the container marker, physical display enabled, and headless mode disabled. The tool targets Android's input service. Its `--self-test` checks the serialization round trip.

In a controlled foreground session, run one refresh configuration at a time.

```sh
android-refresh-bench.sh 1 full
# In separate trials, substitute damage or swaprect.
```

Check that `ReaderFragmentActivity` is foregrounded before and after each tap. Wait up to 30 seconds for a natural frame and stop if there is no frame or if the app leaves the reader. Retain pre/post Android composition-buffer captures and memory statistics. The diagnostic redraw is logged separately and excluded from timing. After export, remove the guest capture and retain the compressed PPM in private storage.

Rows in `bench/manifest.tsv` start as `PENDING_REVIEW`. Inspect both frames to confirm the intended page turn, direction, and return to the original page. Write only verified sample IDs to `reviewed.txt`. Exclude covers, blurbs, contents, launcher screens, and unrelated interactions.

```sh
python3 android/refresh-latency.py PRIVATE_LOG --verified-samples PRIVATE_REVIEWED_IDS
```

The analyzer excludes diagnostic redraws, small updates such as status-bar clocks, failed input, activity changes, and ANRs. It requires reviewed samples for a performance comparison. Save a filtered logcat snapshot after the natural frame and before capture so that logcat's repeated-line suppression does not discard timing data. Multiple snapshots are deduplicated by original log line and sorted.

```sh
python3 android/refresh-latency.py PRIVATE_SESSION_LOG PRIVATE_BENCH/*.logcat.txt --verified-samples PRIVATE_REVIEWED_IDS
```

Full refresh waits for the panel driver inside post. Damage refresh returns asynchronously. Compare `submit_ms` with the wait subtracted and report `post_return_ms` and `wait_ioctl_ms` separately. Physical panel completion, ghosting, and flashing require observation of the device.

## Early memory, I/O, and refresh experiments

The first two 416 MiB trials exited before the first frame, with cgroup peaks of 405,315,584 and 402,554,880 bytes and zero limit hits or OOM kills. The second used a confirmed Binder wake lock and a 180-second wall-clock deadline. During startup, the app had read over 3 GB and its main thread was observed in `filemap_fault`. The native wake helper holds the virtual screen for up to 600 seconds, and Binder releases the token if the helper dies.

Buffered loop devices can retain both cached image pages and cached guest-file pages. `kindle_loop_cache` validates the device and image inode, zero offset, and whole-file range before using `mincore` to inspect residency. `--direct` changes I/O only on a verified loop device and drops that image's outer cache. Use `ANDROID_TEST_DIRECT_IO=inspect` to inspect, `=1` to require direct I/O, or `=0` to disable it. Automatic mode uses the static helper outside preload if available. Explicit direct I/O fails if the helper or device support is missing. The [loop integration test](../android/tests/integration/loop-io-test.sh) requires root and an isolated mount environment and allocates its own temporary image and loop.

At 416 MiB, the first direct-I/O trial reclaimed 3,989,504 and 26,636,288 bytes of outer cache. A verified bookshelf appeared at 58.766 s, with a peak of 435,789,824 bytes and zero limit hits or OOM kills. Opening a book later led to a SegmentService ANR and black capture, so the run supplied no page-turn sample. During diagnosis there were 315 limit hits and an eight-second window with about 39% I/O wait and 46% kernel time. See [OPT-011](optimizations/011-loop-direct-io.md) for interpretation.

`android-eink-settings.sh` disables the three Android animation scales and verifies the result. The next run resumed the book at 64.252 s and a manual reclaim of idle UI reduced memory from 407,531,520 to 377,823,232 bytes. Animation and reclaim changed together. An initial tap hit paragraph comments, invalidating the old full/damage samples. A reviewed tap on the outer page edge took about 1,620 ms from DOWN to the posted full frame, including 329.9 ms of refresh wait. Later samples used outer x coordinates 20 and 1250 with independent frame review. See [OPT-012](optimizations/012-animations.md), [OPT-013](optimizations/013-late-home-reclaim.md), and [OPT-015](optimizations/015-page-validation.md).

A repeat at 416 MiB with direct I/O and animations disabled took 118.620 s to show reader content, with 778 limit hits and zero OOM kills. The background Android launcher was reclaimed after first draw and remained installed and enabled. Export retained a complete 6,471,953-byte P6 frame while releasing the guest temporary copy. See [OPT-014](optimizations/014-capture-cleanup.md).

A space AOT candidate used the same APK and boot image as speed AOT. Its 13-DEX odex fell from 170,148,264 to 126,697,896 bytes. A run at 416 MiB produced verified content after 128.702 s, with a peak of 436,207,616 bytes, 357 limit hits, and zero OOM kills. The candidate's code was mapped and the launcher was reclaimed. Speed AOT was restored after the trial. See [OPT-016](optimizations/016-space-aot.md).

The following speed AOT run showed reader content at 108.790 s. All 12 page turns across full, damage, and damage plus swap rectangle passed frame review. The owner reported smoother partial refresh and clear text and verified native Home interaction afterwards. Only five samples retained complete frame timings: one damage submission at 366 ms and four swap rectangle submissions with a median of about 754 ms. The unequal surviving samples did not establish a ranking. Damage became the foreground default with swap rectangle disabled. `ANDROID_FOREGROUND_REFRESH=full` selects full refresh. See [OPT-006](optimizations/006-damage-refresh.md), [OPT-007](optimizations/007-swaprect.md), [OPT-017](optimizations/017-timing-definition.md), and [OPT-018](optimizations/018-per-turn-logs.md).

## Early launcher reclaim

The system-UID `reader-launch` oneshot service runs `kindle-launch-probe.jar` from the matching AOSP build. Set `ANDROID_TEST_LAUNCHER_RECLAIM=auto|late|early`. Auto selects early when the companion runtime contains the helper and retains the old `am` launcher and late reclaim for older kits. In the paired helper-based trials, both modes used the same launch request. Early mode confirmed WeRead owned the foreground task and asked AMS to reclaim the Android launcher while still headless. It verified that the launcher's package flags stayed intact. Memory snapshots are `memory.before-launch`, `memory.after-launch-request`, and `memory.first-draw`.

A valid first draw requires a content-window `Displayed` record other than the launch placeholder and a reviewed composition capture. An initial overlength service name was rejected by Android N init and excluded from the comparison. Offline checks cover the 16-character name limit, uniqueness, and references to defined services.

All four runs below used 416 MiB, direct I/O, speed AOT, and disabled animations. The frames matched byte for byte and there were zero OOM kills.

| Launcher reclaim | Content window (s) | Major faults through first draw | Cache plus RSS at first draw (MiB) |
|---|---:|---:|---:|
| Late | 119.208 | 93,610 | 395.1 |
| Early, first run | 43.453 | 31,220 | 365.1 |
| Early, repeat | 48.858 | 38,862 | 367.2 |
| Installed kit, auto default | 61.306 | 45,019 | 371.9 |

In the first early run, cache plus RSS fell from 304.0 to 246.5 MiB near launch. All 139 limit hits occurred before app launch, and the next two runs had zero hits. The launcher could start normally on another Android boot. The installed kit adopted early reclaim and kept late as a fallback. Times cover the app request through content-window draw, excluding Android boot and later diagnostics. See [OPT-019](optimizations/019-early-home-reclaim.md).

## APK cache and wake lock handoff

`ANDROID_TEST_APK_CACHE=keep|inspect|release` controls the cache handling after byte-for-byte APK verification. Keep is the default. Inspect records residency and release applies `POSIX_FADV_DONTNEED` to the two read-only APK files. A root-only container helper restricts this operation to the staged APK and installed `base.apk`, rejecting symlinks, irregular files, and invalid ZIP headers. See `apk-cache.txt` and the before/after host memory snapshots.

Inspect observed about 55.7 MiB resident and 41.560 s to content, with 30,696 startup major faults. Release reduced about 16.0 MiB to zero and reached content in 42.958 s with 33,139 major faults. The verified frames matched and neither run had an OOM kill. Different starting cache states and the measured times supported keeping the existing default. See [OPT-021](optimizations/021-apk-cache.md).

The boot probe held a Java wake lock for 45 seconds after unlock and FUSE verification. The native wake lock typically began about 31 seconds into that interval. The adopted handoff stops the completed probe after confirming the native `KindleLaunchHold` token and checks that the device remains awake. One trial reclaimed about 4.5 MiB of cache plus RSS and drew content in 41.395 s versus 41.560 s, with matching frames and zero OOM kills. `ANDROID_TEST_STOP_BOOT_PROBE=0` retains the earlier behavior for comparison. See [OPT-022](optimizations/022-boot-probe-handoff.md).

## Startup phases and settings

`startup-phases.tsv` records boot, service checks, storage and launcher checks, networking, settings, APK verification, wake, launch, content detection, stability checks, and diagnostic capture. Timings come from `/proc/uptime` and shell builtins. Content detection includes polling delay, while ActivityManager's `Displayed` time measures the content window. The first instrumented run took 106.59 s through content detection, including 51.10 s before app testing. Settings, APK verification, and wake took 3.73, 5.43, and 2.50 s. Core and launcher rechecks included about 10.78 and 15.98 s, and a further 15-second stability check followed content. See [OPT-023](optimizations/023-startup-phases.md).

The settings helper now reads the three scales once and writes only nonzero values, rereading after a correction. Alternating trials in one running session reduced the median from 3,770 to 990 ms. Paired full-boot checks reduced the settings phase from 4.98 to 1.02 s, while total validation changed from 135.77 to 135.04 s and app content draw from 39.663 to 46.604 s. Both boot runs had zero limit hits and OOM kills and passed stability and recovery. This established the settings improvement only. The overlap trial remained disabled after two inconclusive runs. See [OPT-024](optimizations/024-idempotent-settings.md) and [OPT-025](optimizations/025-overlap-stability-checks.md).

## Profile-guided AOT

A speed-profile candidate used an 11,696-byte ART profile whose checksums and indices matched all 13 DEX files. Its mapped odex was 82,641,320 bytes versus 170,148,264 for speed AOT. With 384 MiB, direct I/O, early reclaim, disabled animations, serial stability checks, and diagnostic capture disabled during measurement, content draw fell from 43.432 s to 20.061, 18.968, and 18.557 s. Total validation fell from 129.95 s to 104.47, 108.07, and 103.35 s, and startup major faults fell from 33,682 to 11,045, 12,790, and 11,950. There were zero OOM kills. Post-measurement comparisons confirmed identical reader frames.

The third profile run used auto memory and selected 384 MiB. Compare this cohort separately from the earlier 416 MiB trials. The test device adopted profile AOT and kept the speed kit for rollback. The build script still defaults to speed, so an ordinary build requires no user profile. Trial order was fixed and there was no randomized cache control. Long reading and menu interaction were still pending. See [OPT-026](optimizations/026-profile-guided-aot.md).
