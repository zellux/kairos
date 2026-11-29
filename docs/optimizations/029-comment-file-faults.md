# OPT-029: Comment-opening file-fault baseline

- Type: diagnosis and measurement; no runtime optimization adopted.
- Date: 2026-10-28, America/Los_Angeles.
- Related work: [OPT-028](028-headless-input-diagnostics.md), [OPT-026](026-profile-guided-aot.md).

## Problem and protocol

The owner reported slow initial page turns and another stall when opening underlined comments. Earlier foreground trials could not isolate that operation. A headless screenshot, transferred with explicit owner authorization, identified a current underline at `(850,674)`. The body was compared on-device with that reviewed screenshot immediately before injection. The resulting screenshot and the static comment-label check confirmed that the comment overlay opened. No comments were posted and no reactions were submitted.

The original signed WeRead e-ink 2.1.2 APK, Android 7.1.2, accepted 82,641,320-byte profile AOT, and automatic 384 MiB budget were retained. Physical output stayed at zero; the host input device was absent. Samples recorded monotonic time, process/main-thread CPU and major faults, main-thread wait channel, process read bytes, cgroup counters, network counters, and RSS. A sample interval includes collection overhead and is not exactly one second.

The automatic pair opened comments once, sampled points 0–25, inspected the overlay, closed it with the visually verified bottom-left back control, required the original reader body to return, then repeated the same underline click. Each trace has a `before` row and 26 subsequent rows. This compares the first and second comment opening within one process, not controlled OS-wide cold and warm caches. UI inspection and software capture occurred between phases.

## Results

| Run / phase | Complete | Sample window (s) | Process reads (bytes) | Process major faults | Main major faults | Main CPU ticks | Network RX / TX (bytes) | Cgroup limit-hit delta |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| 2vvL1d / cold | yes | 27.55 | 199286784 | 11455 | 9177 | 141 | 284183 / 14810 | 0 |
| 2vvL1d / warm | no | 22.83 valid prefix | 44982272 | 5997 | 5147 | 48 | 5626 / 1663 | 0 |
| ACnuID / cold | yes | 27.40 | 216154112 | 11176 | 9704 | 151 | 1003 / 576 | 1743 |
| ACnuID / warm | yes | 27.08 | 66162688 | 6545 | 5686 | 57 | 593 / 357 | 1330 |

ACnuID confirmed `AT_CLKTCK=100` from the target process's 32-bit auxiliary vector: its main-thread CPU deltas are 1.51 and 0.57 seconds. Main-thread state was `D` in 9/26 cold samples and 2/26 warm samples; `filemap_fault` appeared repeatedly. A thread-state sample is not a duration measurement. The approximately 27-second trace window is **not** comment-opening latency, and neither input acceptance nor a return to `do_epoll_wait` proves a completed display update.

These observations establish a substantial local mapped-file/read cost. The automatic cold run used about 206.14 MiB of reads with only 1003 received network bytes; its repeat still used about 63.10 MiB. This does not identify the particular inode or distinguish all global reclaim, cgroup reclaim, swap, verification, and readahead effects. Network is not shown to dominate these sampled runs; the first run did receive more data. No OOM was observed. Absence of OOM or unchanged limit-hit counters does not exclude memory-related stalls.

Memory-map snapshots currently use coarse categories. In particular, `other_file` can include encoded dalvik-cache paths and ashmem, so it must not be interpreted as a measured amount of ordinary file-backed code. GC logs are ring-buffer snapshots that can lose older events; their line counts are not a phase-local GC comparison.

## Failed and partial attempts

- 2vvL1d / framework oRWBq2: the first overlay trace and screenshot succeeded. The interactive controller's 240-second waiting bound expired during the repeat. Rows through point 21 form a valid prefix; the final row has 18 rather than 19 fields and is excluded. The trace remains marked incomplete, even though a useful prefix exists. Framework recovery completed.
- 7EDgkW / framework Df4Jre: a BusyBox awk regex used by the new memory-category snapshot failed before comment injection. It is not a performance sample. The expression was corrected and executed against on-device `/proc/self/smaps` before retrying.
- ACnuID / framework uZKPqn: both traces and comment-label checks completed automatically, with reader-body restoration between phases. The final cgroup peak was 402653184 bytes, limit hits 3493, and OOM kills 0. The container and framework/foreground/display/home-ui/app locks were gone afterward; `preventScreenSaver=0`.

## Evidence and next experiment

[Summary](data/029-comment-summary.tsv), [individual samples](data/029-comment-samples.tsv), and [excluded-row record](data/029-comment-anomalies.tsv) retain all complete traces and the valid partial prefix separately. Private source evidence is in `android/private/headless-input/interactive-2vvL1d/` and `pair-ACnuID/`; screenshots, UI XML, code profiles, and binaries stay out of Git.

The completed interaction workload produced a 19274-byte ART v001 profile with 7218 method IDs, 2217 resolved types, and 13 DEX entries. Every ZIP CRC32 location checksum and index bound matched the original APK. This is a mixed reading/comment workload, not a profile containing only comment methods. An isolated interaction-trained AOT comparison is recorded separately in [OPT-030](030-interaction-trained-aot.md). No runtime or readahead setting was changed by this diagnosis.
