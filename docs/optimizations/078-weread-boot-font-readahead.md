# OPT-078: WeRead-only boot OAT and startup-font random-read advice

- Type: file-page readahead; default-off experiment.
- Status: Combined hints rejected; fonts-only shows a modest mixed trend; both new defaults remain off after device trials.
- Date: 2026-10-30, America/Los_Angeles.

The accepted application-odex advice remains unchanged. A second ART patch adds independent dalvik.vm.kindle.boot_random and dalvik.vm.kindle.fonts_random flags, both defaulting to 0. The hook runs only when opening the exact installed WeRead ARM odex and verifies that /proc/self/cmdline names the main com.tencent.weread.eink process exactly. Zygote, system_server, dex2oat, other applications and WeRead secondary processes cannot take this path. This avoids propagating boot-image advice from the zygote to every application.

When enabled, the helper scans that process's current readable private file VMAs. Boot scope is exactly /system/framework/arm/boot.oat. Font scope is a direct, non-hidden /system/fonts basename ending in .ttf, .ttc or .otf; nested, deleted, traversal-like and unrelated mappings are rejected. Complete map records must have valid aligned finite ranges and an inode. It applies MADV_RANDOM to the selected VMA ranges and reports segment/byte counts and failures without paths, addresses or reading content. No file bytes, prefaulting, eviction, host VM settings or global cache state are changed.

Fonts loaded after the app-odex hook are not covered. This is an explicit limitation of this small startup-mapping experiment; a zero-font count is a no-op, not proof that future font faults were improved. A mapped-byte count is also not a read-volume or latency saving. Sampling and concurrent VMA activity may still affect observations; the trial must verify actual rr flags and zero advice failures on the device.

The new Linux integration test operates on real file-backed VMAs. It covers exact process/file matching, separate boot/font flags, malformed/shared/unreadable/unaligned/truncated record rejection, unchanged backing bytes, and fork isolation: a child's advised mappings become rr while its parent's mappings and unrelated VMAs remain normal. The existing application-odex test also passes unchanged. Patch application dry-run succeeds on the accepted target ART source. Android libart builds in 16 s.

Private evidence and candidate source/artifact metadata are under android/private/reading-readahead-20261030/. The accepted libart SHA-256 2ae4f02ffb26373255a6c8074881a56316dbaff2b7956bc2c1b8a49d99a69a19 was preserved before compilation. Device installation and same-ART off/on measurement are pending. Keep this trial separate from the startup/HOME/polling cohorts; do not replace comment fault shares with a first-turn causal claim.

Candidate ARM libart: 5894192 bytes; SHA-256 `ae1cbe0124e24b29c0ad8b8e5f4c86201256a9d16c57a0896d592816e3a9d2b9`. Neither new flag is enabled by init or the normal reader bootstrap.

First-turn evidence and the subsequent split-boot-module correction are recorded in [OPT-079](079-first-page-turn-faults.md). The initial boot.oat-only artifact above is preserved as a superseded candidate, not the proposed device trial.

## Explicit session controls

The managed bootstrap accepts ANDROID_READER_BOOT_RANDOM and ANDROID_READER_FONTS_RANDOM as strict 0/1 options, both defaulting to 0. It sets their guest properties before starting zygote and records the selected values in reading-experiment-profile.txt. This avoids a controller race with app/boot-image loading. The same mechanism exposes the independent, default-off ANDROID_READER_RGB565 option from OPT-080. Invalid values fail before starting Android or any guest mutation. Twenty-five bootstrap fixtures pass on macOS and Linux, including actual pre-zygote ordering, explicit enabled selection and the unchanged all-zero default. These flags provide experiment control, not proof that a runtime contains or applied the corresponding patch.

The isolated trial runtime has now been installed with all reading defaults off; deployment, hashes and common regression checks are recorded in [the runtime checkpoint](runtime-checkpoint-20261030.md). Device off/on acceptance remains separate from successful installation.

## First installed scope rejected and shared-font correction

The first installed off/on attempt completed both software forward/back cycles and restored the original pages, but the intended boot-plus-font cohort failed its coverage guard. The enabled ART marker reports 52 boot segments / 63,098,880 bytes and zero font segments, with zero advice failures. Do not count it as a combined-font optimization or continue averaging subsequent intended samples. Private evidence: memory-trials-20261030/rejected-font-scope/reading-trial.cm8eZG/; all four bracketed windows are preserved in data/078-rejected-font-scope-counters.tsv.

The off/on first-forward read_bytes deltas were 18,755,584 / 27,271,168 bytes. This single incomplete-scope pair does not establish a benefit even for the boot-only subset. The enabled back-window address total also includes faults before the bracketed counter baseline, so it must not be described as an exact input-only fault distribution. No new hint default was adopted.

The actual font VMAs are read-only shared (r--s), including the CJK font, while the initial helper accepted only private mappings. Zero coverage therefore does not establish that fonts loaded after the hook. The correction accepts readable private boot OAT maps as before, and only read-only/non-executable private or shared system-font maps. Writable/executable/shared-boot maps remain excluded. MADV_RANDOM changes VMA access advice, not the shared backing file bytes.

The Linux integration test now creates a real MAP_SHARED, PROT_READ font fixture. The child receives rr advice while the parent's shared VMA and unrelated aliases remain normal; backing bytes remain unchanged. Private boot mapping tests and the accepted app-odex test also pass. ART rebuild succeeds in 17 s; corrected SHA-256 ae998600e1910e9e433a5f664884c122290d5cd90b95565d52d8337af1ac16d4. A new matching-binary cohort must verify both boot and font coverage before adoption. No JNI font-loader hook was added.

## Direct kernel coverage replaces the log-only acceptance guard

The corrected kit completed another off/on page cycle, but the controller again stopped before its remaining planned pair because the captured log lacked the expected startup marker. The retained kernel snapshots independently prove the actual effect: off has 52 boot / 137 font VMAs with zero rr flags; on has rr on all 52 boot and all 137 font VMAs, both before and after the page cycle. The accepted four app-odex VMAs retain rr in both modes. The marker is also absent from the later saved complete log; its absence cannot be treated as absence of the observed VMA advice.

Preserve this controller false negative and both complete page cycles as exploratory validation, separate from the next fresh four-run timing cohort. Numeric coverage/counters are data/078-log-guard-exploratory-coverage.tsv and data/078-log-guard-exploratory-counters.tsv. Private evidence remains memory-trials-fixed-20261030/rejected-marker/reading-fixed.q3ctUA/. No runtime or default changes followed this diagnostic finding.

The reusable check-reading-advice.awk validates actual VmFlags with exact boot/font path and mapping-mode scope. It rejects missing/duplicate flag records, partial coverage, invalid expected values and missing target families. Explicit allow_missing is permitted only for an expected-off non-target family. The existing app-odex advice is outside its boot/font scope. Six cases execute the real tool successfully on macOS and Linux; Kindle BusyBox also accepts the actual archived off/on snapshots and rejects an intentionally wrong expectation.

The next controller applies this guard before input and after restoration, and additionally requires the zygote and system_server boot/font mappings to remain unadvised. Captured log markers remain useful diagnostics. Requiring the kernel effect and non-target isolation supplies stronger acceptance evidence than requiring a retained log line alone.

## Validated combined boot/font result: keep both defaults off

A fresh four-run off/on/off/on cohort on unchanged ART ae998600 / services b9f3685f passes the direct VMA guard before input and after restoration. On WeRead, all 52 boot and 137 eligible font VMAs follow the requested flags. Zygote and system_server remain unadvised in all 48 coverage rows. Every virtual page cycle restores its original body; initial bodies also match across all four runs. OOM kills are zero, original power/perf policy is restored/unchanged, and physical frame count remains 0. RGB565 is 0 throughout.

| Pair | Off first-forward app reads | Both on first-forward app reads | Off / on first large software compose |
|---|---:|---:|---:|
| First | 18,378,752 bytes | 27,746,304 bytes | 1,808 / 3,104 ms |
| Second | 23,556,096 bytes | 16,846,848 bytes | 2,369 / 1,743 ms |

The read-volume direction reverses between pairs. Means are 20,967,424 → 22,296,576 bytes, not a reduction. Mean first-large-composition delay is 2,088.5 → 2,423.5 ms. Mean WeRead request→app.ready is 42.835 → 48.075 s; the app.launch→app.ready portion is 21.265 → 25.895 s. This is insufficient benefit and a concerning startup regression, so combined boot/font advice is rejected as a default. Accepted app-odex advice remains unchanged.

Software composition is only a diagnostic proxy: reconstruct compose start from logged compose/swap durations, exclude work that began before native DOWN, and retain large composites at least 600×600 within ten seconds of DOWN. These are not verified text-ready or physical-panel completion times; background/debug redraws can qualify. Profiler windows and app I/O include other app-thread work. Captured RX/TX/write deltas accompany every window; forward network traffic is about 2 KiB, not a book-sized transfer. Keep individual results and do not infer stall-time shares from fault counts.

The observed combined regression motivates a separate fonts-only comparison; no default has been enabled while that runs. Public evidence is data/078-boot-font-summary.tsv, data/078-boot-font-interactions.tsv, data/078-boot-font-coverage.tsv and data/078-boot-font-phases.tsv. Private complete evidence: memory-trials-fixed-20261030/validated-results/reading-validated.7crsON/.

## Fonts-only isolation: a modest trend, still opt-in

A separate off/fonts-only/off/fonts-only cohort keeps boot advice and RGB565 at 0 on the same runtime. All page cycles, actual before/after VMA coverage and zygote/system_server isolation checks pass; OOM kills are zero. Both on cases advise all 137 eligible font VMAs and leave the 52 boot VMAs unadvised.

| Pair | Off / fonts-only first-forward app reads | Off / fonts-only request → app.ready |
|---|---:|---:|
| First | 17,514,496 / 17,825,792 bytes | 49.35 / 48.72 s |
| Second | 28,270,592 / 21,024,768 bytes | 46.37 / 43.92 s |
| Mean | 22,892,544 / 19,425,280 bytes | 47.86 / 46.32 s |

Mean reads fall 15.1% and request→ready improves 1.54 s, but the read result differs between pairs. Mean first-large-software-compose delay is 2,458.5 → 2,265.5 ms; the last qualifying redraw instead moves 3,654.5 → 3,899.5 ms. These profiled proxies do not establish a consistent text-ready or physical page-turn improvement. This small, variable result is retained as promising exploration, not enabled alongside a separate buffer-format change without an interaction/latency comparison. Both new advice defaults remain 0; accepted app-odex advice stays 1.

Numeric records are data/078-font-only-summary.tsv, data/078-font-only-interactions.tsv, data/078-font-only-coverage.tsv and data/078-font-only-phases.tsv. Private source cohort: /mnt/base-us/android/final-perf.Nxau3a/fonts; completed numeric/log exports are under memory-trials-fixed-20261030/final-numeric/fonts/. No host VM policy, cache-drop operation, memory-budget relaxation or original APK/AOT replacement was used.
