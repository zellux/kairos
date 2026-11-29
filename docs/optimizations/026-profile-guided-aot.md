# OPT-026: AOT compiled from the ART hot profile

- Type: runtime experiment.
- Status: adopted on this device after three startup/pixel checks; long-term reading/menus pending; original speed rollback kit retained.
- Date: 2026-10-27, America/Los_Angeles.
- Related commits: build support `233719b`; speed baseline `2aca43b`; candidate isolation `9312473`.

## Change

Add speed-profile compilation for the existing ART hot set, leaving other methods to normal ART execution. Keep the original signed APK, boot.oat, ARM ISA, and compile-pic. Output to weread-aot-speed-profile without overwriting weread-aot speed. This differs from the earlier space candidate, OPT-016.

## Conditions and metrics

The existing primary.prof is 11696 bytes, ART N v001. The AOSP art/runtime/jit/offline_profiling_info.cc format contains only DEX location keys, checksums, and method/type indices: 13 DEX entries, 4409 methods, 1237 classes, all matching the fixed APK with valid bounds. APK DEX location checksums are ZIP entry CRC32, not DEX-header Adler32; see art/runtime/dex_file.cc. Only code-profile data was exported, without book text, screenshots, or account content.

Candidate trials used 384 MiB, DIO, animations off/OPT-024, early reclaim, APK cache keep, STOP_BOOT_PROBE=1, serial stability checks (overlap=0), and CAPTURE=0. The matching VrkbGd control is reused from OPT-025, not an extra sample. Compare content Displayed total, memory/faults, active AOT maps, and recovery; a smaller file alone is not a speed benefit.

## Results

| Metric | Original speed | speed-profile candidate |
|---|---:|---:|
| base.odex bytes | 170148264 | 82641320 |
| DEX count | 13 | 13 |
| compiler-filter | speed | speed-profile, verified by oatdump |
| Build-host compile, s | Historically about 5 | 2 |
| 384 MiB content Displayed total, s | 43.432, VrkbGd | 20.061, 2QILDQ |
| 384 MiB total validation, s | 129.95, VrkbGd | 104.47, 2QILDQ |
| Limit hits / OOM | 2672 / 0 | 2816 / 0 |
| Startup-to-first-frame major-fault delta | 33682 | 11045 |
| First-frame cache+rss MiB | 368.13 | 356.30 |

2QILDQ installed the 82641320-byte file, confirmed base.odex r-xp mapping and app stability, with physical output 0. After timed validation/memory sampling, an on-device P6 was compared against the verified speed reader frame KoOJdK: the whole frame matched byte-for-byte. Only booleans returned to the Mac; image checks were excluded from startup timing. [Individual measurements](data/026-aot-profile.tsv).

Repeat 3EewBn: Displayed total 18.968 s, validation 108.07 s, startup faults 12790, first-frame cache+rss 352.03 MiB, OOM 0, physical output 0. The full frame again matched KoOJdK. Comparisons stayed on-device; new temporary P6 files were deleted afterward, retaining summaries to avoid filling native /var/local.

Cumulative limit-hit samples taken after validation and before extra image checks were 2816 / 4044 / 3853. One repeat stability log showed 3894 before later background activity. Do not mix cumulative limit hits with startup-only major-fault deltas or infer that memory pressure disappeared.

Auto-budget BEv35P had 490504 KiB host availability, below 416 MiB+64 MiB admission; auto correctly selected 384 MiB. Other strategies were not overridden, and observations remained serial. Displayed total 18.557 s, validation 103.35 s, faults 11950, cache+rss 369.47 MiB, OOM 0, physical output 0; third byte-identical full frame. Full validation includes core/desktop/application waits and UI diagnostics, not icon-to-reader startup.

| 384 MiB sample | Content Displayed total s | Validation s | Major-fault delta | First-frame cache+rss MiB |
|---|---:|---:|---:|---:|
| speed VrkbGd | 43.432 | 129.95 | 33682 | 368.13 |
| profile 2QILDQ | 20.061 | 104.47 | 11045 | 356.30 |
| profile 3EewBn | 18.968 | 108.07 | 12790 | 352.03 |
| profile auto BEv35P | 18.557 | 103.35 | 11950 | 369.47 |

File size and startup faults fell, but cache+rss did not fall in every run. The file is about 51.4% smaller; this is not a residency saving. There is one same-budget speed control and three sequential candidates without cache reset/randomized interleaving. No fixed speedup ratio is established. Build-host compile time is not user startup time. The existing reading profile may not represent other interactions.

## First foreground reading trial: owner did not observe

framework.CMJmqw / foreground.bFxOwl ran for 180 s after owner-presence confirmation: auto selected 416 MiB, profile AOT, damage, swaprect=0. Background content first frame was 16.038 s, no OOM/limit hits. Keep this separate from the 384 MiB cohort. Four inputs in two forward/back pairs produced eight private composites. On-device comparisons covered 4964352 bytes from offset 761856, approximately full width y=200–1500, verifying A to the same distinct B to A. The owner later requested another run because they had not watched. These four remain unobserved and outside reviewed aggregates.

[Per-turn data and review labels](data/026-reading-latency.tsv).

| Direction | Driver submit ms | Application ms | Compose ms | Diff ms |
|---|---:|---:|---:|---:|
| First forward | 2679 | 2500 | 73 | 17 |
| First back | 917 | 843 | 32 | 23 |
| Second forward | 1401 | 1329 | 50 | 21 |
| Second back | 2852 | 2700 | 46 | 17 |

All wait ioctls were 0; physical panel completion is unmeasured. First forward had two body-sized natural frames, with last submission at 3310 ms; first submission does not establish stable final content. Other turns had one frame each. Per-sample snapshots retained only generated numeric/event lines, without dropping valid earlier frames or double-counting.

Before/after memory windows include diagnostic capture costs. Major-fault deltas were 3726/1694/1059/2470, with cgroup limit-hit deltas 0. These are not pure-turn attribution and do not exclude I/O waiting. Old speed retained only one complete 366 ms damage sample with unequal count/order/state; this trial proves neither faster turns nor an AOT regression.

The three-minute timeout stopped Android, restored pixels, resumed/redrew Xorg/awesome, restored preventScreenSaver=0, and released framework locks. The owner confirmed normal native-home display/taps/menus. Reading semantics and subjective speed were not reviewed in this run; further physical tests require owner presence.

## Owner-observed repeat: 2026-10-27

framework.vaT6J5 / foreground.b9P2q1 used the same 82641320-byte artifact, 416 MiB, damage, swaprect=0; content window 18.713 s. Wait for explicit confirmation that the reader was visible, then run two forward/back pairs separated by 8 s. This is not a software-change A/B; different idle periods/pacing cannot be counted as a speedup.

All four pixel cycles passed. Owner feedback translated: clear. Combined pixels, reader Activity, and actual observation put these four IDs in the reviewed set. No separate waiting/flashing comparison was supplied; do not interpret this as faster or ghost-free. The earlier unobserved samples remain unreviewed.

| Direction | Driver submit ms | Last submit ms | Application ms | Compose ms | Diff ms |
|---|---:|---:|---:|---:|---:|
| First forward | 2553 | 3720 | 2448 | 34 | 18 |
| First back | 974 | 974 | 900 | 38 | 18 |
| Second forward | 1175 | 1175 | 1109 | 32 | 17 |
| Second back | 596 | 596 | 530 | 32 | 16 |

Median submission about 1.075 s; first forward remains slow, with two large natural frames versus one on other turns. Wait ioctls were 0. Physical completion is unmeasured. Full values/cohort labels are appended to the same TSV. At 180 s recovery completed; the owner confirmed normal home display/taps/menus. OPT-027 preparation followed; this repeat changed neither AOT nor refresh algorithm.

## Conclusion and limits

Three actual 384 MiB runs reduced startup waiting and faults with identical full reader frames. Device adoption applies to this artifact; original speed remains a rollback. The build tool still defaults to speed, rather than requiring a matching local profile for every new build. Small samples, uncontrolled cache/order, initial foreground delays around 0.9–2.9 s, and limited subjective feedback prevent a page-turn improvement claim. Long reading and other menus remain pending. A smaller working set may help memory while uncompiled paths can add interpretation/JIT cost; retain failures and rollbacks.

## Reproduction and rollback

Before `android/aot-weread-on-build-host.sh speed-profile`, place the matching input.prof in its independent host output directory and retain SHA256. With Android stopped/no locks, android-odex-install.sh validates original APK/boot.oat and backs up the old odex. Use device pkg-odex for original speed rollback. Do not replace APK, system.img, or logged-in data. The startup script preserves the same installed APK and device profile AOT, without forcing profile compilation on every new build. Background trials do not own physical display/input.

## Evidence

`android/private/profile-aot/`: input.prof, summarize-profile.py, profile-summary.json, oat-header.txt, kit/, install-profile.txt. Code profiles and compiled artifacts stay ignored/on the user's build host. Installer confirmed hashes, owner=1000:39999, mode=644; original odex backup: `odex-backup/20261027195741`.
