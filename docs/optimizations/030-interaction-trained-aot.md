# OPT-030: AOT trained on observed reading and comment interactions

- Type: runtime optimization candidate.
- Status: not adopted; accepted OPT-026 AOT restored and verified.
- Date: 2026-10-28, America/Los_Angeles.
- Prerequisite: [OPT-029](029-comment-file-faults.md).

## Change

Compile an isolated `speed-profile` artifact from the profile saved after actual reading and comment interactions. This replaces the older training snapshot for the trial, rather than expanding every method of previously resolved classes as in OPT-027. It does not modify the signed APK, boot image, or application data.

| Property | Accepted OPT-026 artifact | Interaction-trained candidate |
|---|---:|---:|
| Profile bytes | 11696 | 19274 |
| Method IDs | 4409 | 7218 |
| Resolved types | 1237 | 2217 |
| DEX entries | 13 | 13 |
| `base.odex` bytes | 82641320 | 83329448 |

The file grows by 688128 bytes, about 0.83%; this is not an RSS or latency result. All candidate DEX location checksums match the original APK's ZIP CRC32 values, all indices are in bounds, and the profile ends at the expected offset.

## Build and installation

Build command: `sh android/aot-weread-on-build-host.sh speed-profile "$KAIROS_BUILD_HOST" interaction-trained`. The separate host directory is `~/aosp/pkg/weread-aot-speed-profile-interaction-trained/`; the accepted artifact directory is untouched. Host `dex2oat` completed in 3 seconds.

The existing installer validated the artifact hash, installed APK hash, and boot.oat hash, then preserved owner `1000:39999` and mode `644`. `ODEX_INSTALL_PASS` retained the previous artifact in device backup `20261028105959`. Candidate kit: `/mnt/base-us/android/pkg-odex-speed-profile-interaction-trained`; accepted rollback kit: `/mnt/base-us/android/pkg-odex-speed-profile`.

## Measurement and decision

Use the automatic protocol from OPT-029: identical visually reviewed reader body, first comment opening, numeric sampling, close overlay, require body restoration, then repeat. Keep the signed APK, budget, I/O, animation, and framework settings fixed. Record actual auto-selected memory and host headroom; do not silently combine different budgets or startup pages.

### Initial control-candidate-control sequence

All three runs used 384 MiB and the same reviewed reader body and automatic comment protocol. ACnuID is the reused OPT-029 baseline, not an additional independent control.

| Run / artifact | Cold reads MiB | Cold main major faults | Cold main D samples / 26 | Warm reads MiB | Warm main major faults |
|---|---:|---:|---:|---:|---:|
| ACnuID / accepted | 206.14 | 9704 | 9 | 63.10 | 5686 |
| qHbUDM / interaction-trained | 140.62 | 8324 | 4 | 52.94 | 5708 |
| avZ7BQ / accepted repeat | 183.94 | 9170 | 8 | 72.61 | 5889 |

The candidate showed fewer sampled cold file-fault waits and less reading than either control. Warm main-thread faults did not clearly improve. These are first/repeat opens within one process, not controlled system-wide cold/warm caches. Read totals cover approximately 27-second sampling windows, not measured comment-opening latency; D-state counts are sampled observations, not time spent blocked.

Host availability was 460036 / 479192 / 467284 KiB. Reader Displayed totals were 38.558 / 18.819 / 30.558 s, respectively. The candidate had more host headroom, so startup differences are not attributed to the artifact. Final peaks were 402653184 / 402653184 / 401747968 bytes, limit hits 3493 / 1501 / 0, OOM kills all 0. All comment-label checks, body restoration between phases, and framework/container/lock/power cleanup passed. No physical screen or host input was acquired.

After qHbUDM, the accepted kit was restored with ODEX_INSTALL_PASS, backup 20261028110539, before avZ7BQ. The unchanged candidate was then reinstalled for a second comparison, backup 20261028111411. It remains a trial, not an accepted default. More profile entries or a favorable single candidate run alone do not establish an improvement; restore the accepted kit if results are inconclusive or correctness/recovery regresses.

[Per-phase summary](data/030-comment-summary.tsv) and [new-run samples](data/030-comment-samples.tsv) preserve observations separately. Original ACnuID samples remain in OPT-029. The completed repeat is recorded below.

The attempted repeat Pn6tJf / framework 45oXgo completed a cold trace but ran out of native temporary storage during reader-return capture, before the warm phase. It is excluded from the clean comparison. Its actual executable odex mapping matched the installed 83329448-byte inode, but that identity check does not make a storage-interfered trial valid. Numeric evidence remains private in pair-Pn6tJf/. Managed recovery was explicitly completed after freeing verified diagnostic copies. See [OPT-031](031-capture-storage-guard.md) for the failure, recovery, and storage guard. A fresh complete pair runs with prompt capture cleanup and the same frozen AOT input; this protocol difference is labeled rather than silently attributed to AOT.

## Clean repeat and final decision

1pQqYk / framework LszuPP used the same frozen 83329448-byte candidate, fixed 384 MiB, and 460580 KiB initial host availability. Its capture protocol used OPT-031 atomic publication and immediate cleanup. Initial reader body, reader restoration between phases, and both resulting comment bodies matched their respective verified references exactly. Both comment-label checks passed.

| Metric | Cold | Warm |
|---|---:|---:|
| Sampling window s | 28.03 | 27.09 |
| Process reads MiB | 216.40 | 38.29 |
| Main major faults | 10191 | 5266 |
| Main CPU s, 100 ticks/s | 1.54 | 0.50 |
| Main D-state samples / 26 | 8 | 2 |
| Network RX bytes | 1003 | 593 |
| Cgroup limit-hit delta | 1752 | 622 |

Cold reads/faults did not reproduce the first candidate advantage: reads exceeded both accepted controls, approximately 183.94–206.14 MiB. The lower warm read count is insufficient for adoption, especially because immediate capture deletion changed retained-file pressure between phases. Startup Displayed total was 29.748 s; total and cache-state differences do not establish a startup benefit.

Final peak was 402653184 bytes, limit hits 2374, OOM 0. Automatic recovery passed: no container or session locks, preventScreenSaver=0, no retained trial PPM files, and 66620 KiB available on /var/local. The failed storage-interfered Pn6tJf run remains excluded rather than being substituted for this clean repeat.

**Do not adopt this candidate.** The initially favorable cold sample was not robust. The installer restored the accepted 82641320-byte kit with ODEX_INSTALL_PASS and backup 20261028113447. Code-profile expansion alone has not solved the file-fault stall. Keep the isolated candidate and all observations for reference; further work must identify the faulting code/I/O path rather than claim success from one favorable run.

## Private evidence

`android/private/headless-input/pair-ACnuID/` contains the validated profile summary, build/install logs, and isolated kit. Candidate outputs include interaction-candidate-boot.log, interaction-candidate-clean-repeat-boot.log, and the pair-1pQqYk/ trace directory. The restore log is pair-1pQqYk/restore-accepted.log. Only anonymous measurements and protocol descriptions belong in this repository.
