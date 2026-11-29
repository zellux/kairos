# OPT-027: Expand AOT methods of resolved classes

- Type: runtime candidate.
- Status: foreground comparison completed; not adopted; OPT-026 restored and verified.
- Date: 2026-10-27, America/Los_Angeles.
- Related commits: implementation `f2b4c02`; baselines `233719b`, `6ac467d`.

## Change

OPT-026 improved startup, but initial foreground turns still required about 0.9–2.9 s to driver submission. This does not show all reading methods were compiled. Retain original methods/types/checksums and add method_id entries whose declaring types belong to the resolved-type set in 13 DEX files, testing whether less cold interpretation/JIT helps. APK and type set are unchanged.

expand-art-profile.py validates ART v001, APK location CRC32, DEX bounds, indices, and output count limits, refusing existing output. It generates only a code profile. Method IDs include references; dex2oat compiles actual definitions, so added IDs are not a count of newly compiled methods.

The build tool adds optional third argument VARIANT: up to 48 lowercase letters/digits/hyphens, isolating multiple candidates with the same filter. Existing/default directories are unchanged. This uses weread-aot-speed-profile-class-coverage; the accepted 82641320-byte artifact was preserved and its hash unchanged.

## Conditions and metrics

Use the validated 11696-byte snapshot, same original APK/boot.oat, speed-profile/PIC/ARM Cortex-A7. SSH timed out after foreground work, so no new runtime profile was obtained for this build. Expanding the old snapshot is not observing 12226 new hotspots.

Compare actual matching budgets, DIO, early reclaim, animations off, serial checks, and image-review rules. Check startup regression, reading benefit, memory/faults, and recovery. Keep 384 and 416 MiB cohorts separate.

## Results

| Metric | Accepted profile AOT, OPT-026 | Class-coverage candidate |
|---|---:|---:|
| Profile bytes | 11696 | 27330 |
| DEX / resolved-type entries | 13 / 1237 | 13 / 1237 |
| method_id entries, including references | 4409 | 12226 |
| base.odex bytes | 82641320 | 85057960 |
| Build-host seconds | 2 | 3 |
| compiler-filter / PIC | speed-profile / true | speed-profile / true |
| 384 MiB content Displayed total s | 20.061 / 18.968 / 18.557 | 17.014, first s2n1m5 |
| 384 MiB total validation s | 104.47 / 108.07 / 103.35 | 98.98 |
| Startup major faults | 11045 / 12790 / 11950 | 10208 |
| First-frame cache+rss MiB | 356.30 / 352.03 / 369.47 | 369.91 |
| Cumulative limit hits / OOM at sampling | 2816/0, 4044/0, 3853/0 | 10792 / 0 |
| Page-turn benefit | See OPT-026 | Not established |

[Structured results](data/027-aot-class-coverage.tsv) include reused OPT-026 sessions, not additional samples. s2n1m5 confirmed the 85057960-byte odex r-xp mapping, physical frames=0, and an on-device full-frame comparison identical to the verified reader body. Comparison followed timing/memory sampling; no image export. Shutdown/recovery passed.

416 MiB 3m9ccA: content 19.341 s, validation 106.07 s, startup major faults 12039, first-frame cache+rss 371.85 MiB, peak 427638784 bytes, limit hits 0, OOM 0, physical frames 0; full frame again identical. Record budgets separately.

The first startup was slightly shorter, but limit hits rose substantially. Do not adopt from 17.014 s alone: cumulative hits include boot/HOLD and differ from startup fault deltas. First-frame cache+rss did not fall. One candidate run is not randomized A/B evidence.

A later cumulative runtime profile had 17686 bytes, 6481 method IDs, 2160 resolved types, and 13 matching DEX checksums. It includes recent startup/reading, not only page turns. This candidate still used the original 11696-byte input. The compiled file grew about 2.9%, without establishing RSS/latency benefit. Encoded output matched an independent prototype; actual dex2oat/oatdump checks passed.

Local checks rejected truncated profiles, wrong location CRC, and existing output without overwriting. VARIANT traversal, semicolons, spaces, and overlong values were rejected before SSH; shell syntax passed. The initial offline work did not change device AOT. After the owner observed the current version and confirmed recovery, installation verified APK/boot.oat, owner=1000:39999, mode=644, and backup `odex-backup/20261027231051`.

## Foreground reading and comments

framework.tRW2Qu / foreground.PlCyoN used 416 MiB, damage, swaprect=0. With explicit owner readiness, display began, followed by a 10 s lead and the same two-pair/8 s gap protocol as the OPT-026 repeat. An earlier expired framework correctly rejected foreground startup; a fresh session's remaining lifetime was checked. Actual duration was 180 s.

[Four raw turn values](data/027-reading-latency.tsv) all passed pixel cycles. Owner feedback, translated: responsive; initially slow, faster after several pages; underlined comments stalled again; the screen went black at the end.

| Direction | Driver submit ms | Last submit ms | Application ms |
|---|---:|---:|---:|
| First forward | 2556 | 3144 | 2506 |
| First back | 916 | 916 | 848 |
| Second forward | 455 | 455 | 386 |
| Second back | 525 | 525 | 455 |

Median submission was about 0.721 s versus about 1.075 s for the older same-budget, paced repeat. First forward remained 2.556 versus 2.553 s: no cold-first-turn benefit. Four observations per cohort and differing startup states do not establish a fixed improvement. First forward still had two large natural frames; physical completion is unmeasured.

Full-session peak 434774016 bytes, cgroup limit hits 0, OOM 0, no filtered ANR/fatal markers. The manual stage included a 20.578 s Displayed for generic WeReadFragmentActivity. Its broad use prevents attributing all 20.578 s to a particular comment request, network, or compilation.

The black-screen report overlapped timed exit: reason time-limit, recovery journal complete. After an extra native xrefresh, the owner confirmed normal home display/taps. First physical frame was 06:30:31.501; the slow page Displayed was 06:33:30.775, 179.274 s later, near the 180 s cutoff. The cause is unresolved; do not call it ordinary exit flashing, equate resumed processes with restored display, or claim AOT caused a crash. Further comment diagnosis moved to headless mode.

The first planned restoration of accepted 82641320-byte AOT timed out before SSH connected; without ODEX_INSTALL_PASS it was not a rollback. The last known installed candidate then remained 85057960 bytes, with native home confirmed normal. After the owner woke the device on 2026-10-28, ODEX_INSTALL_PASS restored and verified OPT-026, backup 20261028002933. Keep the earlier failure distinct.

## Conclusion and limits

Later warm turns were lower, but cold first turn and comment stalls persisted; low-budget limit hits rose. Not adopted; OPT-026 was restored on 2026-10-28. Larger compiled coverage can reduce interpretation/JIT and increase memory/code-page demand. The OPT-026 owner-observed repeat established clear text, not an independently reported speed/flashing benefit. Its 8 s pauses also prevent comparison with older unobserved pacing.

## Reproduction and rollback

```sh
python3 android/expand-art-profile.py PRIVATE_INPUT.prof ORIGINAL.apk PRIVATE_OUTPUT.prof
# Place the new profile as input.prof in the separate host class-coverage directory.
android/aot-weread-on-build-host.sh speed-profile "$KAIROS_BUILD_HOST" class-coverage
```

Install with android-odex-install.sh only when online, Android stopped, and locks absent. Keep both pkg-odex-speed-profile (82641320 bytes) and original pkg-odex speed rollback kits. The installer validates APK/boot.oat and preserves backups. Compare background images on-device; physical tests require owner presence and recovery confirmation.

## Evidence

The 3m9ccA 300 s HOLD had expired during foreground preparation; missing framework.lock rejected startup before display/touch ownership. It is not a foreground sample. The owner was informed and preparation restarted.

`android/private/profile-aot/class-coverage-summary.json`, class-coverage-tool.prof, class-coverage-oat-header.txt; host weread-aot-speed-profile-class-coverage/. Public records contain code counts/results, not profiles or compiled artifacts.
