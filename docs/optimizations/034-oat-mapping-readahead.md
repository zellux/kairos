# OPT-034: Optional random-access advice for the reader's OAT mappings

- Type: runtime optimization with a per-session diagnostic override.
- Status: adopted and deployed; two complete off/on pairs plus default-startup and recovery checks passed.
- Date: 2026-10-28, America/Los_Angeles.
- Related work: [OPT-029](029-comment-file-faults.md), [OPT-033](033-fault-address-sampling.md).

## Adopted comparison result

Kindle Colorsoft, kernel 5.15.41-lab126, Android 7.1.2, original signed WeRead e-ink 2.1.2 (code 10245900), and accepted 82641320-byte AOT were used. Four complete 384 MiB sessions alternated off/on/off/on, each opening comments twice with the same reader/comment references, accepted AOT and runtime binary. All eight comment images and four intermediate reader returns passed exact body checks; no OOM occurred. Values below use two session observations per mode and interaction, not eight independent cold samples.

| Metric | Off median | On median | Observed reduction |
|---|---:|---:|---:|
| First comment task read_bytes, MiB | 96.71 | 20.68 | 78.61% |
| Repeat comment task read_bytes, MiB | 28.78 | 4.85 | 83.16% |
| AMS content-window Displayed, s | 13.836 | 11.285 | 18.44% |

This supports adopting the scoped advice in this setup. It does not establish a universal speedup, physical flash bytes, end-to-end home-icon startup time, comment-completion latency or panel-refresh completion. Main-fault counts rose slightly and sampled D states were not uniformly lower. Host availability/cache history varied, and a no-input diagnostic attempt occurred between the first completed off/on trials; preserve the full chronology and raw ranges.

The default is enabled by one property in init.container.rc; the ART change still applies only to the exact reader OAT path. All failed, interrupted and reference-debug trials remain excluded and retained below. [Trial metadata](data/034-trials.tsv), [phase summaries](data/034-comment-summary.tsv) and [all numeric snapshots](data/034-comment-samples.tsv) are the durable evidence.

The following sections retain the trial chronology; earlier pending/default-off decisions describe their stage at that time.

## Problem and hypothesis

Comment opening still produces substantial task read_bytes and main-thread file faults. OPT-033 observed application odex fault addresses among its recorded samples, but its coverage discrepancy remains unresolved. Those counts do not establish bytes read, time blocked, or that readahead is wasteful.

Test whether disabling speculative file readahead for the reader's OAT VMAs reduces unnecessary reads or reclaim during this workload. This could instead increase small reads and make access slower. No benefit is assumed.

## Change and scope

Patch: android/patches/art/0001-weread-oat-random-read-trial.patch.

After ART's normal dlopen loader identifies its existing loaded segments, an optional hook applies MADV_RANDOM to their page-aligned virtual ranges. It does not load, evict, modify or pin page contents. The affected ranges include the loaded object's file-backed segments and any BSS covered by its segment metadata.

Both conditions are required:

- The OAT filename exactly matches /data/app/com.tencent.weread.eink-<digits>/oat/arm/base.odex, with a nonempty numeric install suffix and no extra path components.
- Android property dalvik.vm.kindle.oat_random is exactly 1. Missing, 0, true and other values leave advice unchanged.

Boot OAT, fonts, APK mappings, other applications and host block-device/global VM settings are outside this hook. It does not alter the signed APK, accepted OPT-026 odex, boot image, compilation profile or memory budget. The custom ELF-loader fallback is not instrumented; require the successful application marker before counting a candidate trial.

Advice failure is logged and leaves normal loading intact. The marker reports only advised segment/failure counts, without filenames or user content. The ART library fallback remains off; after the successful comparison, container init explicitly sets the property to 1 by default. A diagnostic may override it before app loading. Changing the property after loading does not revert an already advised VMA: use a fresh application/session for each mode, and terminate that session for rollback.

## Offline validation

The production helper is compiled directly into android/tests/oat-random-read-test.cc on the Linux build host. The test creates and unlinks its own temporary file, maps it twice and inspects only its own /proc/self/smaps:

- Exact opt-in and package/path scope, including absent flags, malformed install suffixes, traversal, ARM64, other packages and extra suffixes.
- MADV_RANDOM's rr flag appears only on the selected range; the adjacent page and a second mapping of the same file remain unchanged.
- Unaligned logical ranges are rounded to their owned pages; null/overflow ranges fail, and empty ranges are skipped.
- Mapped bytes and underlying file bytes remain unchanged.

The integration test passed with g++ -std=c++11 -Wall -Wextra -Werror. AOSP host and ARM libart builds completed in 25 seconds. The ARM candidate contains the new marker, the preserved original does not, and DT_NEEDED dependencies are unchanged. The patch passes apply/reverse checks and whitespace checks.

| ARM libart artifact | Bytes | SHA256 |
|---|---:|---|
| Preserved original | 5889264 | da46ee8526644d5ed2e21b002e8b9ad4d930d38213a0ddb9a533d788b8658690 |
| Default-off candidate | 5889448 | 2ae4f02ffb26373255a6c8074881a56316dbaff2b7956bc2c1b8a49d99a69a19 |

The standalone VMA test and builds do not validate ART application startup or prove a performance improvement. Runtime integration is still pending.

## Device observations and planned comparison

Before any new Android boot, host MemAvailable was 445752 KiB, below the unchanged 458752 KiB requirement for 384 MiB plus the 64 MiB reserve. No container or owned image loop remained attached, and preventScreenSaver was zero. A read-only process check found a running KOReader main process with 38496 KiB RSS and VmSwap zero. RSS is not a measurement of memory that exiting it will free. The owner was asked to exit KOReader normally; no process was killed or suspended to force admission.

First complete the pending OPT-033 flat-record repeat if headroom permits. Before this new experiment, verify and preserve the installed libart/image baseline; the build-host original alone does not prove the device has identical bytes. Deploy through the existing verified runtime installer with its previous-image rollback, while Android is stopped. Validate a default-off boot before enabling the candidate.

Compare fresh bounded headless sessions using the same candidate binary, accepted 82641320-byte AOT, reviewed reader body, 384 MiB budget, original APK and direct-I/O setup. Alternate property 0 and 1, retaining every attempt and observed headroom. Set and verify the property before the application's first OAT load. Require advised_segments greater than zero and failures zero in enabled trials; otherwise exclude them from the candidate cohort. Preserve the exact reader/comment body checks and cleanup.

Record cold and repeat comment read_bytes, main/process major faults, CPU ticks, sampled D states, memory-limit hits, swap observations, and recovery. These fixed-window counters are not completion latency. Any future latency metric needs a separate explicit definition and validation. A change in the host cache or a single favorable run is insufficient to adopt the candidate.

| Configuration | Device samples | Performance result |
|---|---:|---|
| Candidate binary, property 0 | 2 complete sessions | Cold reads 83.47–109.94 MiB; repeat 25.68–31.88 MiB |
| Candidate binary, property 1 | 2 complete sessions | Cold reads 18.38–22.99 MiB; repeat 4.40–5.29 MiB |

## Evidence and rollback

Private source snapshots and build preparation: android/private/oat-random/. Build-host binaries: aosp/pkg/oat-random/libart.original.so and libart.candidate.so. Build container: aosp-art-oat-random-v1. No binary, book content, account information or raw mapping addresses are checked in.

Reproduce the standalone check against the patched ART runtime directory:

```sh
g++ -std=c++11 -Wall -Wextra -Werror -I /path/to/aosp/src/art/runtime \
  android/tests/oat-random-read-test.cc -o /tmp/oat-random-read-test
/tmp/oat-random-read-test
```

The candidate is installed as described below. Property 0 plus a fresh session disables the experiment. Preserve the verified original image/library to remove the hook completely if needed. Do not weaken admission or change host VM/swap policy for this experiment.

## Verified deployment

A read-only private-namespace mount verified the installed baseline libart before replacement: 5889264 bytes with SHA256 da46ee8526644d5ed2e21b002e8b9ad4d930d38213a0ddb9a533d788b8658690, identical to the preserved build-host original. No Android container/session was active during inspection or installation. USB availability before installation was 5585404 KiB.

The isolated kit contains one system file, system/lib/libart.so. Its archive is 2428422 bytes, SHA256 2b823c415605975c3057d750759dbb54c44febb264f294a4bacee7e41de212fd. The existing runtime installer reported SYSTEM_FILES_VERIFIED and RUNTIME_INSTALL_PASS files=1, backup runtime-backup.20261028135843. It verified a copied system image and filesystem checks before replacement; data.img and the APK/AOT were not part of the kit.

The previous installed image is system.img.prev. An older pre-existing previous image was retained separately as system.img.prev.before-oat-random-v1 rather than overwritten. This preserves complete-image rollback as well as the build-host original library.

The private comparison controller sets/verifies the mode after container.ready and before app.begin. It checks the current app's OAT VMA rr flags, its own ART marker, and the accepted odex size before injecting a comment input. Mode 0 requires zero random-advised odex VMAs; mode 1 requires all matched odex VMAs advised plus a positive segment count and zero failures. A synthetic marker/VMA fixture passed on the device's actual awk implementation before using these checks. The same guarded cold/repeat body-validation protocol and 21-column counter sampler run in each mode.

The first mode-0 session was admitted at 384 MiB with 461268 KiB host availability. Its outcome is recorded below; admission alone was not counted as a successful comparison.

## First device integration and excluded attempts

YXtPev / framework p6FeuX, property 0 and 384 MiB, launched the application in an AMS Displayed window of 15.071 seconds. The reader body matched exactly, accepted odex size remained 82641320 bytes, and all four matched odex VMAs had no rr flag. This validates the default-off application's loader/mapping integration; it is not an isolated startup speed comparison.

The cold trace completed, but the subsequent comment image did not match the historical reference. The static comment label was present. The controller stopped before the warm phase and deleted its owned captures. The unclassified mismatch excludes this run from performance comparison. Preserve its [numeric trace](data/034-comment-samples.tsv): 27.63 seconds, main faults +8176, process faults +9238, read_bytes +150159360, main CPU +122 ticks, limit-hit delta zero, D in 6 of 26 post-input snapshots. Framework peak was 402653184 bytes, total limit hits 170, OOM kills zero. Framework/controller exit codes were 0/1 and managed recovery/done succeeded. Do not turn these excluded observations into a claimed improvement.

The next 384 MiB attempt, 5Iky0k / Z1QH2w, was rejected before boot by the unchanged memory guard. Its exact admission-time availability was not saved. A 320 MiB cohort was then prepared using the existing supported budget and the same 64 MiB reserve, without combining it with 384 MiB results. Its first attempt, 1tBmtJ / YGlBmY, was admitted at 449816 KiB but was stopped through managed recovery when the owner requested help exiting an unresponsive KOReader. No comment sampling began. It is an interrupted attempt, not a performance result.

For the owner-requested exit, Android was stopped first. Only the verified KOReader main process received SIGTERM; its existing launcher completed cleanup. All reader.lua processes disappeared, native Xorg/window-manager checks passed, and the standard home request succeeded. preventScreenSaver was zero and host availability was observed at 494028 KiB after recovery/exit. This is not an isolated measurement of RAM freed by KOReader. The owner confirmed normal native home display, taps and menus, and authorized continued background testing.

The subsequent debug run returns to fixed 384 MiB with KOReader absent; pFcrQ3 was admitted with 471656 KiB host availability. A mismatch capture will be retained privately for the already-authorized screenshot review, then removed after verified transfer. No candidate-mode trial will be counted until the reference mismatch is understood.

[All attempts](data/034-trials.tsv) retain exclusions and budgets explicitly. Private control evidence is android/private/oat-random/run-YXtPev/ with separate boot logs. No valid paired performance sample has completed yet.

## Reference mismatch resolved by private screenshot review

The 384 MiB debug run pFcrQ3 / framework 087mXR completed its cold numeric window and retained one mismatch capture before stopping. The screenshot transfer was already authorized. Its full-file checksum matched between Kindle and Mac before the exact owned source capture was removed. The private Mac PPM/PNG stays outside Git.

A pixel comparison against the historical screenshot found the entire 1272 by 1696 frame identical except for a single 50 by 50 avatar rectangle, x=181..230 and y=610..659. Private visual inspection confirmed the expected comment overlay; text and layout had not changed. The old reference's avatar was stale, not a demonstrated rendering fault.

The strict body reference was refreshed after this review, with no pixel masks or relaxed equality. New trials identify comment reference avatar_refresh_v1; older attempts retain legacy_v0. Both debug windows remain excluded from the complete cold/repeat performance comparison because they stopped before the repeat/return validation. Their original outcomes are retained rather than replaced by this later explanation.

For pFcrQ3, AMS Displayed was 15.928 seconds; the cold window was 26.67 seconds with main faults +8369, process faults +9307, read_bytes +149839872, CPU +128 ticks, limit hits +2002 and D in 5 of 26 post-input samples. It had four odex VMAs with zero rr flags, framework/controller exits 0/1 and managed recovery success. These are debug observations, not a speedup result. The refreshed full-pair control EbWwOf was admitted with 491916 KiB at fixed 384 MiB and KOReader absent.

## First complete refreshed-reference control

EbWwOf / framework LHCAp3 completed both cold and repeat comment openings with property 0, the candidate binary, fixed 384 MiB, accepted AOT and KOReader absent. The reader, both comment bodies and intermediate reader return matched the reviewed references. All four odex VMAs remained without rr advice. Framework/controller exited 0/0 and managed recovery succeeded. AMS Displayed was 14.724 seconds; final peak was 402657280 bytes, total limit hits 7089 and OOM kills zero.

| Interaction | Window s | Task reads MiB | Main faults | Main CPU ticks | Limit-hit delta | Post-input D snapshots |
|---|---:|---:|---:|---:|---:|---:|
| First comment opening | 26.63 | 83.47 | 6959 | 103 | 1426 | 3/26 |
| Repeat opening | 26.65 | 25.68 | 4800 | 46 | 65 | 1/26 |

These are the first valid control pair, not a before/after result. [Phase summaries](data/034-comment-summary.tsv) separate cold/repeat counters from [trial metadata](data/034-trials.tsv); the earlier debug numbers were moved into that summary without dropping them. The [full numeric traces](data/034-comment-samples.tsv) carry reference version, mode, budget and comparison validity.

The first enabled trial LdAsUi was admitted with 507056 KiB host availability at the same fixed 384 MiB. Its result is pending. Host availability and cache history differ between sessions; alternate more than one off/on pair before attributing a benefit.

## First enabled integration: marker scope corrected before sampling

LdAsUi / GIxAEg started with property 1 and 384 MiB. Its actual main-process smaps showed all four matched OAT VMAs with rr, and the reviewed reader body matched. AMS Displayed was 9.601 seconds. The available ART snapshot contained a successful feature marker from the application's segment-service process, with five advised segments and zero failures, but none for the current main PID. The original controller required that main-PID marker and therefore stopped before comment input. This is an excluded no-sample attempt, not a measured comment improvement. Final peak was 402657280 bytes, limit hits 4435, OOM kills zero, and framework/controller exits 0/1 with managed recovery success.

The loader hook scopes advice by the exact OAT file, including applications' subprocess mappings. The numeric read_bytes trace remains specific to the sampled main process, not combined I/O of the entire process family. The missing main-PID marker in a later log snapshot does not contradict its observed VMA flags; log retention does not guarantee preserving that earlier message.

The controller now accepts the feature's file-scoped successful marker without requiring the main PID, rejects any recorded nonzero failure count, and still requires every matched main-process OAT VMA to carry rr. Thus direct kernel-state verification of the current main process remains mandatory. Mode 0 still requires no feature marker and zero rr mappings. This changes only the pre-input diagnostic check, not the runtime binary, workload or measured counter window. The retry TZ2B6Z was admitted at 384 MiB with 492280 KiB host availability.

## First complete enabled pair

TZ2B6Z / eIkdq1 passed both comment body checks and the intermediate reader return with property 1. All four main-process odex VMAs had rr; the available file-scoped marker reported five advised segments and zero failures. Framework/controller exited 0/0, managed recovery/done succeeded, final peak was 402653184 bytes, total limit hits 5631 and OOM kills zero. AMS Displayed was 12.269 seconds.

| Interaction | Window s | Task reads MiB | Main faults | Main CPU ticks | Limit-hit delta | Post-input D snapshots |
|---|---:|---:|---:|---:|---:|---:|
| First comment opening | 26.62 | 22.99 | 7987 | 94 | 506 | 2/26 |
| Repeat opening | 26.64 | 5.29 | 5008 | 39 | 0 | 1/26 |

Against the single valid control, task reads were lower while main-fault counts increased. More faults with fewer read_bytes is not a contradiction: counts and bytes measure different things. The current sample does not isolate physical I/O, UI completion time or perceived latency. The first enabled no-input attempt's faster launch is retained separately and is not substituted for this complete trial.

The alternating off/on repeat continues with control deg9AB, admitted at the same 384 MiB with 505708 KiB host availability. No default has been enabled and no adoption decision has been made yet.

## Second complete control

deg9AB / mleMMc completed the refreshed-reference cold/repeat pair with property 0, zero rr flags on all four odex VMAs, identical reader/comment bodies and successful reader return. AMS Displayed was 12.948 seconds. Framework/controller exited 0/0; final peak was 402653184 bytes, total limit hits 8334 and OOM kills zero.

| Interaction | Window s | Task reads MiB | Main faults | Main CPU ticks | Limit-hit delta | Post-input D snapshots |
|---|---:|---:|---:|---:|---:|---:|
| First comment opening | 26.66 | 109.94 | 7453 | 119 | 3631 | 4/26 |
| Repeat opening | 26.65 | 31.88 | 4925 | 50 | 892 | 1/26 |

Control reads varied between the two off trials, so preserve ranges rather than treating the first control as a universal baseline. The second enabled trial Yibtrq is admitted at fixed 384 MiB with 507364 KiB host availability; it is the next alternating complete-pair attempt.

## Second complete enabled pair and source adoption

Yibtrq / t1v0l8 completed with property 1, all four main odex VMAs carrying rr, a successful zero-failure marker, matching reader/comment bodies and a correct intermediate return. Framework/controller exited 0/0. Final peak was 402657280 bytes, limit hits 4267, OOM kills zero, and AMS Displayed was 10.301 seconds.

| Interaction | Window s | Task reads MiB | Main faults | Main CPU ticks | Limit-hit delta | Post-input D snapshots |
|---|---:|---:|---:|---:|---:|---:|
| First comment opening | 26.61 | 18.38 | 7572 | 91 | 0 | 3/26 |
| Repeat opening | 26.59 | 4.40 | 4851 | 41 | 0 | 2/26 |

Both adjacent completed comparisons reduced task reads. For each mode, cold and repeat max app/cgroup swap remained zero in the sampled windows. Higher main-fault counts are retained and are not described as fewer faults. Sampling D at roughly one-second intervals is too coarse to claim a matching reduction in UI waiting.

The source now sets dalvik.vm.kindle.oat_random=1 after load_system_props in container init. Before changing it, the installed init file SHA256 matched the repository baseline, 45f2d967b4ab9d229829b3c3b078b7424cd106d46cc42e6b205813d452bba9f5. The default deployment must still be verified without the comparison controller setting the property. For a temporary off trial, override to 0 before the app loads; for permanent off behavior, restore the backed-up init file and start a fresh session. The preserved original image also removes the ART hook entirely.

## Default deployment and final verification

The final kit contains the identical tested libart and the updated root/init.container.rc. Archive size is 2432532 bytes, SHA256 bbd30c2668b353ddd070f7e1f6a87adaa136804b979e3e4fa94bde0a7225aff5. The installed init SHA256 is 76a1016973872f88f55fed5b902cde5a24b0047a67d2952b8c3cf2567d55dec1. The standard installer reported SYSTEM_FILES_VERIFIED and RUNTIME_INSTALL_PASS files=2 with backup runtime-backup.20261028144125.

The default verification 9IvCWB / A5eDLL was admitted at 384 MiB with 507352 KiB host availability. Its controller read the property as 1 without setting it, verified it before app launch, then checked all four actual OAT VMAs had rr and the reader body matched. The successful marker had zero failures. DEFAULT_OAT_STARTUP_CHECK_PASS and framework/controller 0/0 confirmed the installed default. It intentionally stopped before comment input; its 10.519-second AMS window is a separate startup validation and is excluded from the four-session performance aggregation.

[Final recovery evidence](data/034-final-recovery.tsv) confirms no Android container, all five session locks absent, no owned image loops, no retained comparison/debug PPMs, native UI processes running, KOReader absent and preventScreenSaver zero. The final session had peak 402653184 bytes, total limit hits 4084 and OOM kills zero. Root free space was 58948 KiB and host availability 482516 KiB. perf_event_paranoid remained 2 and host swappiness 60. No host-wide VM/swap policy was modified.

Current rollback artifacts are:

| Artifact under /mnt/base-us/android | Purpose |
|---|---|
| system.img.original-before-oat-random-v1 | Original image with the unmodified ART library |
| runtime-backup.20261028144125/root/init.container.rc | Verified pre-default init file, SHA256 45f2d967b4ab9d229829b3c3b078b7424cd106d46cc42e6b205813d452bba9f5 |
| system.img.prev | Preceding candidate image retained by the final installer |
| system.img.prev.before-oat-random-v1 | Older inherited backup preserved before the first install |

For permanent default-off behavior, restore the pre-default init file while Android and all session owners are stopped, then use a fresh session. The tested ART binary's fallback is off. To remove the hook completely, restore the original image and pre-default init through the guarded installation/recovery workflow. Existing APK, AOT and data.img are retained. Temporary off/on comparisons still override the property before loading the app; changing it after loading does not undo existing VMA advice.

No new owner-watched panel test was run in this cycle. The measured adoption evidence is task-read accounting, AMS content-window timing, exact software-body checks and recovery; actual comment-completion latency and panel completion remain unmeasured.

## Incremental release completeness

The complete runtime packager now includes system/lib/libart.so alongside the init advice property. The build output was verified against the accepted artifact: 5889448 bytes, SHA-256 2ae4f02ffb26373255a6c8074881a56316dbaff2b7956bc2c1b8a49d99a69a19. A property-only update onto an older image cannot provide the advice implementation. The incremental kit still does not replace the framework boot image, accepted application AOT or user data. This is packaging completeness, not a new performance measurement.
