# Optimization record index

Each change has a separate record with commits, conditions, raw measurements, limits, reproduction/rollback, and evidence locations. Historical records were backfilled on 2026-10-27. Missing isolated baselines remain unmeasured rather than inferred.

## Conventions

- Use English for all repository contributions, including documentation, comments, measurement descriptions, and commit messages. Translate owner feedback when quoting it in repository prose.
- Start each optimization from [_template.md](_template.md) with the next stable OPT number. Update its record and this index in the same logical commit. Mark unmeasured work pending, then append measurements and the final decision.
- Append date, session, version, and results for repeats. Preserve old values, failures, no-benefit trials, and rollbacks; do not replace them with a better-looking run.
- Different APKs, AOT, budgets, caches, body layouts, refresh policies, or metric definitions are not strict A/B. Identify shared samples to avoid duplicate attribution.
- Content-window time means AMS Displayed; complete workflow time uses monotonic phase tables. submit_ms means driver submission. Physical panel completion is unmeasured and must remain separate.
- Specify bytes, MiB (2^20 bytes), ms, and s. Retain historical MB conventions. RSS/cache, cgroup totals, file sizes, and page residency are different measurements.
- Keep private logs/screenshots in ignored android/private/. Commit only anonymous metrics, session IDs, and evidence paths. Private evidence may exist only in the development environment. Never commit book text/images, QR codes, or credentials.

[Measurement and review protocol](../performance-bench.md) · [Current status](../../README.md) · [Deployment](../../android/README.md)

[Latest manager candidate and verification checkpoint](manager-checkpoint-20261029.md): OPT-065–068 add deadline cleanup, version-format allocation reductions and a stronger APK gate to the [owner/power candidate](owner-checkpoint-20261029.md). Ten Java suites pass; the manager-checkpoint macOS discovery passes 67 tests with 12 explicit skips. The corrected integrated Linux run passes all 79 tests; its earlier 77-of-78 run and cancellation-fixture failure remain preserved. All 38 runtime/55 host payloads verify. Public version stays 0.1; device deployment/performance remain pending. Host allocation/work counts are separate from device latency. [OPT-069](069-streaming-ui-memory-summary.md) subsequently improves the local report tool; its macOS discovery passes 70 tests with twelve explicit skips, with no new Linux or device measurement.

The later [OPT-070 handoff candidate](070-native-startup-handoff-gap.md) addresses the owner-observed intermediate return to native home. Its eleven focused Linux tests, 81 integrated Linux tests and twelve shell suites pass, with an additional real deadline case passing separately. The complete 55-payload host kit is installed and verified; physical continuity remains pending.

## Records

| ID | Change | Type | Status | Evidence summary |
|---|---|---|---|---|
| OPT-001 | [Memory-thrashing baseline](001-baseline.md) | Baseline | Historical | ANR; no valid turn comparison |
| OPT-002 | [Read-only original APK mapping](002-apk-bind.md) | Runtime path | Adopted | Structure verified; no timing A/B |
| OPT-003 | [Trim system applications](003-trim-system.md) | Runtime | Adopted | System 356 to 306 MB; combined retest |
| OPT-004 | [Disable CheckJNI](004-checkjni.md) | Runtime | Adopted | OFF verified; no isolated A/B |
| OPT-005 | [Host speed AOT](005-speed-aot.md) | Runtime | Adopted baseline | 170148264-byte odex; active maps verified |
| OPT-006 | [Damage refresh](006-damage-refresh.md) | Runtime | Adopted | 12 correct turns; owner found it smoother |
| OPT-007 | [Swap-rectangle composition](007-swaprect.md) | Runtime | Default off | n=4, median submit 754 ms; insufficient evidence |
| OPT-008 | [Headroom-aware memory budget](008-memory-budget.md) | Runtime | Auto adopted | First two 416 MiB trials timed out; no OOM |
| OPT-009 | [Native asynchronous input](009-native-tap.md) | Measurement | Adopted | 2.177 / 5.417 ms submission, not turn completion |
| OPT-010 | [Native wake holder](010-native-wake.md) | Runtime | Adopted | Lock verified; 180 s startup timeout persisted |
| OPT-011 | [Image loop direct I/O](011-loop-direct-io.md) | Runtime | Auto adopted | Outer cache about 29.2 MiB to 0; startup still varies |
| OPT-012 | [Disable animations](012-animations.md) | Runtime | Adopted | Scales verified 0; no isolated timing A/B |
| OPT-013 | [Late Launcher reclaim](013-late-home-reclaim.md) | Runtime | Superseded; fallback | 118.620 s; late retained as fallback |
| OPT-014 | [Delete guest capture copy](014-capture-cleanup.md) | Diagnostic resources | Adopted | 6471953-byte duplicate removed; no PSS measurement |
| OPT-015 | [Review every page turn](015-page-validation.md) | Measurement | Adopted | 12 turns / 24 images; invalid old samples excluded |
| OPT-016 | [Space AOT](016-space-aot.md) | Experiment | Rejected; speed restored | Size -25.5%; 128.702 s, no speed benefit |
| OPT-017 | [Refresh timing definitions](017-timing-definition.md) | Measurement | Adopted | Separate submit, post return, panel wait |
| OPT-018 | [Per-turn log preservation](018-per-turn-logs.md) | Measurement | Adopted | Only 5 of 12 old turns had complete timing |
| OPT-019 | [Early Launcher reclaim](019-early-home-reclaim.md) | Runtime | Adopted; packaged | 119.208 to 43.453 / 48.858 s; installed default 61.306 s |
| OPT-020 | [Startup-helper delivery](020-init-checks.md) | Delivery | Adopted | Name fixed from 19 to 13 characters; install passed |
| OPT-021 | [APK cache release](021-apk-cache.md) | Experiment | Rejected; keep default | 41.560 vs 42.958 s; no cache release default |
| OPT-022 | [Completed-probe release](022-boot-probe-handoff.md) | Resources | Adopted | 4.484 MiB measured reduction; no timing gain |
| OPT-023 | [Startup phase timing](023-startup-phases.md) | Measurement | Adopted | Validation 130.91 s; window 38.538 s; settings 3.73 s |
| OPT-024 | [Idempotent animation settings](024-idempotent-settings.md) | Startup | Adopted; deployed | Same-session median 3.77 to 0.99 s; full settings 4.98 to 1.02 s |
| OPT-025 | [Overlap stability checks](025-overlap-stability-checks.md) | Experiment | Default off | Serial total 129.95 s; overlap 130.89 / 132.32 s |
| OPT-026 | [Hot-profile AOT](026-profile-guided-aot.md) | Runtime | Device adopted; interaction limits | 384 MiB first frame 43.432 to 20.061 / 18.968 / 18.557 s; identical frames |
| OPT-027 | [Resolved-class coverage AOT](027-profile-class-coverage.md) | Candidate | Compared; rolled back | First turn still 2.556 s; warm turns lower, comments still stall |
| OPT-028 | [Virtual-screen input](028-headless-input-diagnostics.md) | Measurement | Stable round trip passed | 21.427 / 23.078 ms queueing; physical frames 0; follow-up OPT-029 |
| OPT-029 | [Comment file-fault baseline](029-comment-file-faults.md) | Diagnosis | Complete pair; partial attempts retained | 206.14 / 63.10 MiB reads on first/repeat opening; mapped-file faults |
| OPT-030 | [Interaction-trained AOT](030-interaction-trained-aot.md) | Candidate | Not adopted; accepted restored | First cold improvement did not reproduce; full/raw trials retained |
| OPT-031 | [Capture storage protection](031-capture-storage-guard.md) | Diagnostic reliability | Deployed; 17 tests and complete device recovery passed | Reserve 16 MiB, atomic publication; ENOSPC failure retained |
| OPT-032 | [Main-thread major-fault callers](032-major-fault-callers.md) | Diagnosis | Instruction profile complete | 8746 faults; memset 48.18%, ART 29.97%; data address still needed |
| OPT-033 | [Fault-address sampling](033-fault-address-sampling.md) | Diagnostic tooling | Flat repeat completed; old gap retained | New 9745 samples vs. 9746 main faults; old 6905 vs. 9413 unexplained |
| OPT-034 | [Reader OAT mapping advice](034-oat-mapping-readahead.md) | Runtime experiment | Adopted; default startup verified | n=2/mode: cold reads median 96.71→20.68 MiB; content window 13.836→11.285 s |
| OPT-035 | [Production startup](035-production-startup.md) | Startup integration | Headless accepted; physical acceptance pending | Two 384 MiB request-to-content trials: 51.16 / 57.28 s; cancel and owner-death recovery passed |
| OPT-036 | [Sleep/wake handoff](036-wake-handoff.md) | Power/UI integration | Adopted; short physical wake accepted | Direct reader return; forced frame submitted at 1.77 s, input active at 2.20 s after wake handler; long sleep unmeasured |
| OPT-037 | [Native launch boundary](037-native-launch-boundary.md) | Startup reliability | Adopted; actual Library launch accepted | Real Library host request-to-content 63.08 s; inherited FD/umask 077 reproduction passed; complete return verified |
| OPT-038 | [Kairos shared session](038-kairos-shared-session.md) | Multi-app runtime | Headless navigation/recovery verified; physical pending | Launcher windows 33.40 / 34.13 s; same-framework return/reopen; early stale captures excluded; cancel/watchdog passed |
| OPT-039 | [Kairos opening feedback](039-kairos-launch-feedback.md) | Usability | Deployed; virtual UI/navigation passed | Opening state visually confirmed; identical list return; repeated reader recovery; 320 MiB OOM attempt retained separately |
| OPT-040 | [Reader memory guard](040-reader-memory-guard.md) | Reliability | Deployed; device guard/regressions passed | Reject 320 MiB before container in 0.27 s; 384 MiB Kairos and original WeRead pass; active-session OOM checks |
| OPT-041 | [Catalog and row reuse](041-kairos-catalog-reuse.md) | Launcher performance | Adopted; virtual integration passed | Three returns: 3 → 0 queries/new rows; install/update/disable/trim verified; 15 entries with 9 rows created |
| OPT-042 | [Vector identity and home](042-kairos-home-branding.md) | UI/assets | Virtual home/menu rendered; physical pending | Shared vector/native folded-page K and compact home |
| OPT-043 | [Opaque UI buffers](043-kairos-opaque-buffers.md) | Graphics memory | Adopted; virtual navigation passed | Home/menu backing capacity -50%, combined -12.344 MiB; geometry retained; whole-cgroup peak unchanged |
| OPT-044 | [Native cover identity](044-kairos-native-cover-key.md) | Asset delivery | Adopted; native catalog and owner-visible cover verified | Content-versioned Icon path and owned-file modification events; 50 host entries verify |
| OPT-045 | [Native cover layout](045-kairos-native-cover-layout.md) | UI/assets | Installed; file/catalog verified; appearance pending | Match WeRead portrait frame and caption; preserve mark proportions |
| OPT-046 | [Startup progress screen](046-kairos-startup-progress.md) | Startup UI | Installed; virtual stages/Cancel/recovery passed | Monochrome rail and stage nodes; real milestones, no timed animation |
| OPT-047 | [Native startup wait](047-native-startup-wait.md) | Launch feedback | Identity/handoff contracts pass; native test pending | Keep Scriptlet waiting page until controls; serialize native redraw and Android handoff |
| OPT-048 | [App details and recency](048-kairos-app-details.md) | Launcher UI | Installed; metadata/process persistence/catalog regression pass | Actual version/history rows; 16-entry recycle/trim and retained timestamps |
| OPT-049 | [Application manager](049-kairos-app-manager.md) | App lifecycle/storage | 0.6 installed; full UI/storage/history/catalog recovery pass | Real install/update/cancel/uninstall, measured space and rendered pages; zero OOM |
| OPT-050 | [KOReader-aligned cover](050-kairos-koreader-cover.md) | Native cover layout | Installed; catalog and owner-visible size accepted | Exact 938:1432 aspect, matching white space; separate color identity discussion |
| OPT-051 | [Threshold color identity](051-kairos-threshold-identity.md) | Shared brand assets | B2 installed; vector/export/gray and catalog checks pass | Slate/gold doorway; all four shapes remain separate at 32/48 px |
| OPT-052 | [Driverless alarm fallback](052-alarm-handler-fallback.md) | Framework reliability | Installed; boot, direct/PendingIntent/future/cancel and recovery pass | Direct-listener dispatch, earliest deadline and elapsed/uptime conversion |
| OPT-053 | [Managed-app label snapshot](053-managed-app-label-snapshot.md) | Application-list resource work | Build and deterministic checks pass; deployment pending | 16-app fixture label resolutions 108 → 16; lightweight package snapshots; device latency unmeasured |
| OPT-054 | [Bootstrap container entries](054-bootstrap-container-entries.md) | Startup process work | Eight offline bootstrap contracts pass; deployment pending | Fixed ready-path container entries 48 → 21; startup latency unmeasured |
| OPT-055 | [APK path allocation](055-apk-path-allocation.md) | APK-inspection allocations | Host benchmark/build pass; deployment pending | 20,003-entry host fixture allocates 12,866,728 → 6,225,912 bytes; Kindle allocation/latency unmeasured |
| OPT-056 | [Manager query bound](056-manager-query-bound.md) | Background concurrency | 30 lifecycle stress runs/build pass; deployment pending | 33-read burst executes running + newest query on one worker; stale queued reads discarded |
| OPT-057 | [Log parser deduplication](057-log-parser-deduplication.md) | Diagnostic analysis memory | Adopted locally; eight parser tests pass | 100,000-noise-line fixture median traced peak 15,907,928 → 24,834 bytes; identical timing event |
| OPT-058 | [Oversized label count bound](058-label-codepoint-bound.md) | Worst-case metadata CPU | Unicode/host benchmark/build pass; deployment pending | Extreme-label host CPU median per 100 calls 5,538,252 → 82,853.5 ns; ordinary/device latency unmeasured |
| OPT-059 | [Managed command identity validation](059-bootstrap-identity-validation.md) | Startup validation work | 14 focused contracts pass; deployment pending | Fixed ready-path validation attempts 46 → 25; execution wrapper retains live namespace/root and expected identity checks |
| OPT-060 | [Builtin OOM parser candidate](060-builtin-oom-parser-rejected.md) | Host polling experiment | Rejected before deployment; original retained | Ordinary cases passed, but injected read error incorrectly returned success; no speedup claimed |
| OPT-061 | [Streaming capture PNG conversion](061-streaming-capture-png.md) | Local diagnostic memory | Lossless/failure checks and host benchmark pass | Generated HAL-size capture median traced peak 19,634,867 → 346,089 bytes; output published only when complete |
| OPT-062 | [Explicit power-command identity gate](062-power-command-identity.md) | Power validation/compatibility | Focused execution/ordering checks pass; deployment pending | 20-command fixture validation calls 40 → 20; explicit option prevents an old wrapper from silently dropping the identity condition |
| OPT-063 | [Managed polling deadlines](063-managed-command-deadlines.md) | Runtime responsiveness | 59 Python/12 shell suites pass; deployment pending | Owner polls use shared lease/identity and five-second budget; real host BusyBox stalled-command test returns at 5.004 s and caller EXIT trap runs |
| OPT-064 | [Owner state reuse](064-owner-state-reuse.md) | Steady-reading host work | Complete-owner state/lock/revocation checks pass; deployment pending | Fixed five-poll fixture state-file cat calls 5 → 0, with identical state publications and mocked power-request counts |
| OPT-065 | [Storage deadline lifetime](065-storage-timeout-lifecycle.md) | Manager callback lifetime | Android build/source review pass; device samples pending | Cancel completed/obsolete 15-second callbacks; real queue/heap saving unmeasured |
| OPT-066 | [Version Pattern reuse](066-version-pattern-reuse.md) | Metadata allocation/CPU | Host differential/concurrency/benchmark and Android build pass; deployment pending | Per 8,000-call host batch allocated bytes 7,784,000 → 2,128,000; native/device effects unmeasured |
| OPT-067 | [Plain version fast path](067-plain-version-fast-path.md) | Common-case metadata work | 355-input/concurrency/ten Java suites/build pass; deployment pending | Against cached Pattern: ASCII host batch median 784,000 → 0 allocated bytes; mixed 2,128,000 → 1,424,000; no device timing claim |
| OPT-068 | [Packaged type definitions](068-packaged-type-definitions.md) | Delivery reliability | 13 parser tests/three real positives/stripped-class rejection pass | Old gate accepted a missing lazy-helper definition; new own-type closure rejects it, including array and secondary-DEX cases |
| OPT-069 | [Streaming UI-memory summary](069-streaming-ui-memory-summary.md) | Local diagnostic memory | Adopted locally; no device payload | Generated twelve-snapshot profile: peak traced Python allocation median 5,788,903 → 41,370 bytes; exact aggregate output; eight focused tests |
| OPT-070 | [Native startup handoff gap](070-native-startup-handoff-gap.md) | Startup continuity | Host installed; physical acceptance pending | Observed release-to-first-frame gap 6.16 s; eleven native Linux tests, 81 integration tests and twelve recovery shell suites pass; matching host kit verified |
| OPT-071 | [Retained native caller](071-retained-native-startup.md) | Startup continuity | Owner acceptance and recovery corroborated | Retain native caller through recovery; 84 Linux cases and twelve shell suites pass; original fixture failure retained |
| OPT-072 | [Native milestone progress](072-native-startup-progress.md) | Launch feedback | Owner accepts advancing progress | Five dispatch/raster and eight bootstrap checks pass; two bounded GL16 bands follow real Prepare/Open stages; 57 payloads verify |
| OPT-073 | [Startup and first-turn proposal review](073-startup-page-turn-review.md) | Baseline/source review | Complete; experiments separate | Current virtual baseline 29.64 s; post-boot 13.37 s; source-verified compatibility and scoped experiment order |
| OPT-074 | [Native installed-package query](074-native-package-query.md) | Startup | Installed; query benefit measured, whole-boot gain unproven | Four alternating pairs: median 950 → 80 ms; nine profile fixtures pass with exact package matching |
| OPT-075 | [Integrated controls bootstrap](075-integrated-bootstrap.md) | Startup | Corrected device comparison passed | Two alternating pairs: mean 28.32 → 25.71 s; WeRead check/recovery pass; no memory gain established |
| OPT-076 | [Bounded property polling](076-bounded-property-polling.md) | Startup | Installed; fast polling default | Two pairs: mean 26.645 → 24.91 s; post-boot difference 0.495 s; no physical-latency claim |
| OPT-077 | [Kairos HOME bootstrap](077-kairos-home-bootstrap.md) | Startup | Installed; migration/reuse default verified | Same APK: mean 26.695 → 21.375 s; Launcher2 retained; quick-exit persistence/default checks pass |
| OPT-078 | [WeRead boot/font readahead](078-weread-boot-font-readahead.md) | First-turn memory experiment | Device trials complete; defaults off | Combined hints regress startup; fonts-only mixed; real VMA coverage and parent isolation verified |
| OPT-079 | [First page-turn faults](079-first-page-turn-faults.md) | Diagnostic baseline | Virtual cycle verified/restored | 2,894 forward faults: 47% odex, 19% split boot OAT, 17% fonts; ART scope corrected; no latency claim |
| OPT-080 | [Opaque reader RGB565](080-reader-opaque-rgb565.md) | Window memory | Physical quality and recovery accepted; default on | Reader buffers 17.26 → 8.63 MB; owner reports normal display/home and similar or smoother speed |
| OPT-081 | [Combined startup acceptance](081-combined-startup.md) | Startup | Same-artifact comparison passes | Mean 30.645 → 22.63 s, 8.015 s / 26.2% faster; same APK/runtime and fixed 384 MiB |
| OPT-082 | [Low-RAM permissive overcommit](082-host-overcommit.md) | Host VM setting | Implemented; device pending | overcommit_memory=1 during PW5 sessions, journaled and restored on recovery |
| OPT-083 | [Stop native Kindle UI](083-kindle-ui-stop.md) | Host memory | Implemented; PW5 sleep/wake verified in emulator | Stop framework (cvm) and kppmainapp on PW5 (plus fallback on 1 GiB); Lua `com.lab126.kaf` stand-in keeps `powerd` sleep/wake working; restart on recovery |
| OPT-084 | [Low-RAM zram swappiness](084-lowram-swappiness.md) | Host VM setting | Implemented; unit & PW5 emulator verified | Raise `vm.swappiness` to 100 during PW5 zram sessions, journaled and restored on recovery |
| OPT-085 | [Reversible appslim](085-appslim.md) | App background memory | Implemented; offline tests & PW5 emulator verified | Disable dead-on-Kindle vendor push/telemetry receivers & services via `pm disable`, ledgered & reversible |

## Before vs. after: how much faster is it?

*Historical snapshot before OPT-024–026. The latest profile-guided AOT measurements are in [OPT-026](026-profile-guided-aot.md); keep its 384 MiB cohort separate from the 416 MiB runs summarized below.*

*English summary added 2026-10-27. Numbers come from the per-item records above and from [notes.md](../../notes.md); see each record for sessions and raw evidence. None of these are strict A/B pairs: cache state, which screen WeRead restored (bookshelf or reader), memory budget and background apps differ between boots. Read the ranges, not single values.*

### Headline

| Metric | Before optimization | Now | Change |
|---|---|---|---|
| WeRead cold start, launch request → content window (AMS `Displayed`, "total") | 46.6–153.0 s, median 82.7 s (n=11) | 38.5–61.3 s, median 43.0 s (n=7) | median about **1.9× faster** (−48%) |
| Memory-limit hits during app start (cgroup `memory.failcnt`) | 7,064–31,671 (384 MiB) | 0 in most runs (416 MiB) | from constant thrashing to none |
| Major page faults, launch → first draw | 93,610 (late home reclaim) | 31,220–45,019 | about 2–3× fewer |
| Tap → first frame on the reader page | up to 15 s; one input took 4.7 s to process | one verified page turn: tap → frame submitted ≈ 1.6 s (full refresh, including 330 ms panel wait); damage refresh n=1: 366 ms submit | not a fair distribution yet |
| Panel update per frame | full-screen GCC16, SurfaceFlinger blocked 305–390 ms | dirty-rect GLRC16/DU, returns after 18–68 ms send | panel no longer blocks rendering |
| OOM kills during app start | 0 | 0 | unchanged |

- "Before" means the stock bring-up: 384 MiB budget, eng build with CheckJNI on, WeRead installed `verify-at-runtime` (interpreted), all stock apps present, full-screen synchronous refresh. Its 11 launches are 46.586, 52.650, 52.941, 66.878, 67.117, 82.728, 92.057, 93.535, 101.219, 115.634 and 153.027 s, mixing bookshelf and reader windows. Seven come from `notes.md` (2026-10-26/27). The other four (52.650, 67.117, 92.057, 101.219 s) are the reader launches of the boots held for the foreground and first refresh trials: framework sessions `nJhy4C`, `NeS1t9`, `F2oaaI` and `pJJAb5` on 2026-10-27, logged on the Kindle under `/var/local/android-framework.*`.
- "Now" means the current default stack: OPT-003/004/005/006 plus 416 MiB when the host has room (OPT-008), loop direct I/O (OPT-011), animations off (OPT-012), early home reclaim (OPT-019) and the boot-probe handoff (OPT-022). Its 7 launches all reopen the same reader page: 43.453, 48.858, 61.306, 41.560, 42.958, 41.395 and 38.538 s.
- The page-turn figures are single checked samples. Logcat pruning destroyed the rest of the timing data in that session (OPT-018), so there is still no before/after latency distribution for page turns. The owner's verdict on the damage refresh was "smoother than before, text is sharp".

### Where the gain came from

Cold start did not improve steadily; it got worse before it got better:

| Stage | Typical cold start | What changed |
|---|---|---|
| Stock bring-up | 47–153 s | baseline (OPT-001) |
| Trim + CheckJNI off + speed AOT (OPT-003/004/005) | 108 / 110 s (n=2) | limit hits fell to 1,677 / 4,816, but launches were not faster |
| + 416 MiB, direct I/O, animations off, late home reclaim (OPT-008/011/012/013) | 108.8–128.7 s | 58.8 s once (bookshelf), unstable |
| + **early home reclaim** (OPT-019) | 43.5 / 48.9 s vs 119.2 s with late reclaim on the same page | the single largest measured win: about 2.4–2.7× |
| + APK cache / boot-probe handoff trials (OPT-021/022) | 38.5–43.0 s | no measurable time gain on their own |

The trim/CheckJNI/AOT changes Claude made removed most memory-limit hits, but did not on their own shorten launches. The launch only got shorter once the Android launcher stopped holding memory during WeRead's first draw, which points at working-set size, not CPU, as the bottleneck. Note also that each test run's total time (130.9 s in OPT-023) includes about 90 s of Android boot, health checks and diagnostics, on top of the app's own window time.

### What is still unknown

- The time until the panel has physically finished updating (only "submitted to driver" is measured).
- A fair full vs. damage vs. swaprect latency distribution on verified page turns (OPT-006/007).
- Time from the future Kindle home-screen icon to reading. The figures above start at the app launch request, after Android has already booted.

## Implementation notes for OPT-001, 003–007 (Claude, 2026-10-27)

Results live in the individual records; these notes cover details and pitfalls the records leave out.

- **OPT-001 measurement.** gralloc logs one `kindle frame …` line per post (gap, wait for previous update, diff, dirty rect, waveform, send, panel wait). SurfaceFlinger logs `kindle compose … compose_ms swap_ms` when `debug.sf.kindle_timing=1`. The first benchmark used `input tap`, which starts a Java VM per tap (1–9 s) and blindly tapped fixed coordinates. Once WeRead changed screens (an ANR returned it to the launcher, a tap opened the book info card), every later sample was void. The first analyzer also credited frames that arrived before the injected DOWN, which produced negative latencies. The decisive evidence came from ANR CPU breakdowns (54% kernel, 28% iowait, thousands of major faults), not from frame logs.
- **OPT-003 trim.** Android 7 cannot drop inherited `PRODUCT_PACKAGES`. Instead, a code-less `KindleOverrides` APK uses `LOCAL_OVERRIDES_PACKAGES` to remove LatinIME, TeleService (the persistent `com.android.phone`), MmsService, mail/calendar/contacts/clock/camera/gallery/music/browser/search, Bluetooth, TTS, dreams and provisioning extras. Kept on purpose: Settings, SystemUI, Launcher2, providers, DocumentsUI, Telecom, PrintSpooler, Provision and WebView. LatinIME had no Chinese input anyway, so in-app typing now needs a Chinese IME. Pitfall: an incremental `make` leaves old APKs staged in `out/.../system`, so run `make installclean` first. Removed files also require replacing the whole `system.img` (`android-system-install.sh`).
- **OPT-004 CheckJNI.** `build/core/main.mk` sets `ro.kernel.android.checkjni=1` for every non-user build, userdebug included, so switching variants would not help. `AndroidRuntime::startVm` honours an explicit `dalvik.vm.checkjni=false` first; verify with `CheckJNI is OFF` in logcat.
- **OPT-005 host AOT.** The host dex2oat needs `libncurses.so.5`, so it runs inside the Ubuntu 16.04 builder container. It must be `dex2oat32`: the 64-bit binary cannot map the 32-bit boot image at its fixed address. Use `--compile-pic` without patch information, so a relocated boot image does not force a ~160 MB patchoat copy, and omit `--abort-on-hard-verifier-error` for a third-party APK. `--dex-location` must be the device path `/data/app/com.tencent.weread.eink-1/base.apk`, and the odex only pairs with the boot.oat it was built against. `android-odex-install.sh` checks both hashes and keeps owner and mode (1000:39999, 0644). Confirm use via the r-xp `oat/arm/base.odex` mapping.
- **OPT-006 damage refresh.** A 32-bit word compare doubles as the copy; dirty bounds are 8-pixel aligned horizontally. Waveforms come from FBInk `mtk-kindle.h`: DU=1, GC16=2, GCC16=14, GLRC16=15. GLRC16 is REAGL-class and uses FULL mode (non-flashing); GCC16 keeps `COLOR_NON_REGAL` (0x20000). Frames less than 350 ms apart use DU. After 600 ms of idle, a cleanup thread redraws the burst area with GLRC16, and every 12 non-flashing updates trigger a GCC16 full flash. Posts wait for the previous marker before the next framebuffer write, not inside post. The cleanup thread never draws once `sys.kindle.display` is off. The HAL default is still `full`; the foreground session selects `damage`.
- **OPT-007 swaprect.** The build uses the HWC1 path (`SurfaceFlinger_hwc1.cpp`), and `DisplayDevice` never sets `SWAP_RECTANGLE`, so libagl recomposited the whole 1272×1696 panel even for a clock tick. Patch 0005 enables dirty-bounds composition and `eglSetSwapRectangleANDROID` at runtime via `debug.sf.kindle_swaprect`. This relies on libagl's `EGL_BUFFER_PRESERVED` copy-back.
- **Deployment pitfalls.** `cmd && … && setsid … & echo launched` backgrounds the whole `&&` chain, and ssh exit kills it. One such run neither transferred nor installed anything, and a stale log made it look successful. Use `(setsid … &)` for the background job only. The build host's login shell is zsh, so `==` and unsplit variables break inline scripts; pipe them to `bash -s`. Every installer was rehearsed as root on temporary images on the build host before it touched the Kindle.
