# OPT-033: Optional data-address sampling in the existing profiler

- Type: diagnostic tooling; no reader runtime optimization applied.
- Status: device checks passed; flat repeat recorded 9745 samples against a main-fault delta of 9746; earlier gap unexplained.
- Date: 2026-10-28, America/Los_Angeles.
- Related work: [OPT-032](032-major-fault-callers.md).

## Problem and change

An instruction profile placed many comment-opening major faults in memset and ART. Instruction IP does not identify the accessed memory; the existing record omitted PERF_SAMPLE_ADDR. Its frame-pointer ancestors were often unresolved. Add an explicit opt-in `--sample-address` to Android N simpleperf:

- `record --sample-address` adds PERF_SAMPLE_ADDR, includes initial non-executable mappings, and enables mmap_data records for later mappings. It records addresses/mapping metadata, not memory contents. The diagnostic continues to use frame-pointer callchains, without DWARF user-stack dumping.
- `report --sample-address` groups the sampled address instead of the instruction IP and labels that mode in its header. Missing address fields are rejected. Branch/callchain aggregation cannot be combined with this view.
- Without the flag, constructor defaults, event fields, initial executable-only mapping behavior, and instruction reports retain their previous behavior.

Patch: android/patches/system/extras/0001-simpleperf-sample-address.patch. The existing sync script applies project patches by directory, so no separate registration is required. Build an isolated diagnostic binary and stage it under /data/local/tmp; do not replace the installed system profiler, system.img, original APK, or accepted AOT for this experiment.

## Validation

A clean system/extras checkout accepted git apply --check. The build completed host and ARM simpleperf in 21 seconds. ARM artifact: 308916 bytes, SHA256 `fac9b153fcf9fb9cec2754afc755ad9ac66f9b501e5033a653700bb4f2139dc8`; its checksum differs from the preserved original of the same size.

`android/tests/simpleperf-address-test.py ORIGINAL PATCHED` creates synthetic perf files with ten samples: all instruction IPs point to fixture-code.so, seven data addresses point to fixture-data.bin, and three point to an anonymous mapping. It never invokes record/stat or opens kernel perf events.

Ten checks passed:

- Original and patched default reports are byte-identical for both legacy and address-bearing fixtures, attributing all ten IP samples to the code mapping.
- Explicit address mode attributes seven samples to data and three to anonymous memory.
- Legacy records without addresses are rejected.
- Branch, callgraph, and children combinations are each rejected.
- Zero addresses remain unknown rather than falling back to instruction IP.
- Both help pages expose the new option.

The host's Python orchestrated unprivileged, read-only builder containers with networking disabled. This supplies the old tool's libc++/ncurses runtime without installing packages or changing kernel perf permissions. Shell syntax, Python parsing without writing outside the workspace, and patch whitespace are checked separately. The subsequent ARM integration passed the default-record rejection and address-record/report checks described below.

## Device protocol

Use the accepted 82641320-byte AOT and existing bounded headless session. Verify root, frame count 0, no host event1, and the exact reviewed reader body. Stage the separate tool, check help, and run a short stat preflight. A one-second default record must reject address-mode reporting, demonstrating opt-in behavior on ARM.

Then record the existing app main TID only, period 1, 64-page ring, no inheritance, frame-pointer callchains, and a 30-second ready-marked helper workload. Run the guarded underline input/counter trace. Record application VmSwap, cgroup swap, categorized smaps Swap/SwapPss, and time-aligned read-only host swap snapshots. Keep perf_event_paranoid unchanged.

Produce instruction and address reports separately. Aggregate fault addresses into anonymous, managed/zygote/shared memory, native stack, boot image/OAT, app odex/APK, fonts, libraries, or other data categories on-device. Require category counts to sum to reported samples. Raw data-address paths and perf binary records remain on-device; export only category counts and the fixed numeric/code-report allowlist. Recheck exact-size capture, ownership cleanup, and power restoration.

## Device result: ijS1vW / framework dp68Ql

The guarded 384 MiB run was admitted with 477796 KiB host availability and the accepted OPT-026 AOT. The reviewed reader body matched before input. A default one-second recording correctly rejected address-mode reporting; the opt-in recording and incompatible-callgraph rejection both passed. The static comment label was present. Framework/controller exit codes were both zero and managed recovery reported success. No physical frame or host touch ownership was requested.

The address report contains **6905 samples**. [Category counts](data/033-fault-address-categories.tsv) sum to 6905:

| Fault-address mapping category | Samples | Share of recorded samples |
|---|---:|---:|
| Shared memory | 2111 | 30.57% |
| Boot OAT | 1632 | 23.64% |
| Application odex | 1424 | 20.62% |
| System libraries | 583 | 8.44% |
| Other managed memory | 476 | 6.89% |
| System fonts | 469 | 6.79% |
| Other mappings | 156 | 2.26% |
| Application APK | 43 | 0.62% |
| Application libraries | 8 | 0.12% |
| Application data file | 3 | 0.04% |

An on-device query for the source-defined kindle-gralloc mapping name counted 2107 samples. The separate instruction report also counted 2107 memset samples. These are marginal counts, not a joint IP/address table; matching totals alone do not establish that all such samples are the same events. The gralloc allocation path already maps its fresh shared region lazily and has no eager memset to remove. Shared-memory fault counts must not be equated with flash reads.

The [27.98-second numeric window](data/033-comment-samples.tsv) measured 9413 main-thread major faults, 10821 process major faults, 204447744 read_bytes (194.98 MiB), and 159 main-thread CPU ticks at 100 ticks/s. Main state was D in 9 of 26 post-input snapshots; cgroup limit-hit delta was zero. These are instrumented counters, not measured comment-completion latency or a speed comparison.

**6905 samples versus 9413 main-thread faults is an unresolved coverage discrepancy.** The two windows are not identical, but the trace's fault burst ended about 13 seconds into its 28-second window. Do not claim a complete or unbiased fault distribution, or select a runtime change from these percentages, until record timing, loss/throttling and CPU attachment have been checked. This older EventSelectionSet opens an event per currently online CPU; CPU hotplug is a hypothesis requiring evidence, not an established explanation.

App VmSwap and cgroup swap were zero in every numeric snapshot. All categorized Swap/SwapPss values were zero in [before](data/033-smaps-before.tsv) and [after](data/033-smaps-after.tsv) smaps. Host pswpin remained 42307 and pswpout 80528 across the trace. Thus no swap activity was observed in this interval; a full host zram device in an earlier session does not justify a swap-policy experiment here. Shared-memory RSS grew from 16864 to 33720 KiB, while odex RSS grew from 2112 to 9904 KiB. RSS changes do not identify individual fault costs.

perf_event_paranoid remained 2. This diagnostic changed neither the accepted AOT nor global perf, swap or VM policy. The raw recording and address/path report remain on-device. Private exported evidence is android/private/fault-address/run-ijS1vW/; only categorized mappings and numeric samples are checked in.

## Saved-record integrity follow-up

An app-free report-only session, OjeLxD, examined the saved recording without app input. Its numeric record summary contains 6905 sample records, 1602 mmap records, and one comm record. No lost, throttle, or unthrottle record was present. Sample counts by CPU were 4237 on CPU 0 and 2668 on CPU 1. The first and last sample timestamps differ by 11.480672720 seconds. These monotonic sample timestamps cannot be directly compared with /proc/uptime across suspend without aligning clock domains.

This does not establish why the /proc delta is larger: the recorded event was major-faults:u, whereas /proc reports all main-thread major faults. A same-run all-mode/user-mode counter comparison followed. Absence of loss records alone is not a universal guarantee of complete capture.

## Simultaneous event-scope check: 0kUNjQ / framework 8UMar9

A separate guarded 384 MiB session was admitted with 470100 KiB host availability. The exact reader body matched, and the same virtual underline input opened a comment label. simpleperf stat measured major-faults and major-faults:u simultaneously over a 30.057628-second ready-marked helper workload. The CLI printed 17774 and 17772 respectively. These are **CLI-scaled totals**, not raw event counts: this old cmd_stat.cpp sums per-CPU counts and multiplies by summed time_enabled/time_running. Do not compare those values directly with /proc or halve them to invent exact raw counts. Their near equality does not reproduce a large user/all-mode difference in this repeat; it does not retrospectively explain the earlier 2508-sample gap.

The separate 27.96-second numeric trace measured 8715 main faults, 9986 process faults, 166981632 read_bytes, 138 main CPU ticks, and zero additional cgroup limit hits. Main state was D in 2 post-input snapshots. App and cgroup swap stayed zero. These values are another instrumented repeat, not an A/B speed result.

The controller/framework returned zero, the static comment label check passed, and managed recovery completed. Final peak was 395636736 bytes, limit hits zero and OOM kills zero. Afterwards container and framework/foreground/display/home-ui/app locks were absent and preventScreenSaver was zero. The original address session's done marker and owned capture cleanup were also verified. [Numeric integrity, scope and recovery evidence](data/033-coverage-checks.tsv) contains no controller logs or raw mapping names.

Next, repeat address collection without callchains and with a 256-page ring instead of 64. Preserve the earlier recording and compare each new report against its own /proc trace. This reduces per-sample metadata and increases ring capacity; it is a diagnostic protocol change, not a reader optimization, and does not assume ring loss caused the previous gap.

## Flat-record attempt rejected before boot

The prepared repeat used fixed 384 MiB, a 256-page ring and no callchains, with a separate output filename preserving the first recording. Session uURi19 / framework JzYAgq was rejected by the unchanged 458752 KiB host-availability requirement before a container, profiler or app input started. Post-rejection availability reads were 452436 and 450688 KiB; a later final check read 448332 KiB. These later reads are not the exact admission-time value. No runtime/sample result exists for this attempt.

Managed recovery completed. The final check confirmed no container or framework/foreground/display/home-ui/app locks, preventScreenSaver=0, and 64004 KiB root-filesystem space. The repeat remains pending adequate headroom. No cache dropping, native-process killing, reduced reserve, or swap-policy change was used to force admission. Only the scoped diagnostic controllers were staged; installed reader defaults remain unchanged.

## Completed flat repeat: 0AD4JB / framework AFH9nr

After the owner reported returning from KOReader, a read-only check still found its Lua processes. They were left untouched. The unchanged fixed-384 MiB guard admitted the repeat with 473504 KiB host availability. This does not establish how much memory the owner action released. Physical display and host input remained outside the session.

The exact reviewed reader body matched. With no callchains and a 256-page ring, the new report recorded **9745 samples** versus **9746 main-thread major faults** in the adjacent 27.84-second trace. All/user scope, ring size and other recording conditions must not be retrospectively inferred from this agreement: windows are not identical, and the earlier 2508-sample gap remains unexplained. Removing callchains and enlarging the ring changed two protocol parameters together; their individual effects were not isolated.

The saved-record dump has 9745 samples, 1616 mmap records and one comm record, with no lost/throttle/unthrottle record. CPU counts were 1987 and 7758. This provides much closer counter agreement than the first address recording, without proving an exact capture-completeness percentage.

| Fault-address category | Samples | Share of recorded samples |
|---|---:|---:|
| Shared memory | 4218 | 43.28% |
| Boot OAT | 2032 | 20.85% |
| Application odex | 1543 | 15.83% |
| System libraries | 733 | 7.52% |
| Other managed memory | 551 | 5.65% |
| System fonts | 475 | 4.87% |
| Other mappings | 144 | 1.48% |
| Application APK | 39 | 0.40% |
| Application libraries | 8 | 0.08% |
| Application data file | 2 | 0.02% |

The numeric window measured process major faults +11246, read_bytes +205451264 (195.93 MiB), main CPU +161 ticks, and no additional limit hits. Main state was D in 6 of 26 post-input snapshots. App/cgroup swap remained zero. The static comment label check passed. These are instrumented observations, not comment-completion latency or a speed improvement.

Framework/controller returned zero; managed recovery, done marker and absence of all five session locks were checked. Final peak was 399237120 bytes, limit hits zero, OOM kills zero, preventScreenSaver zero, and root-filesystem free space 63752 KiB. The original recording was preserved at its existing filename. New raw addresses and mapping paths remain on-device; private exported numeric evidence and the authorized controller log are under android/private/fault-address/run-0AD4JB/.

[Category totals](data/033-flat-address-categories.tsv), [all numeric snapshots](data/033-flat-comment-samples.tsv), [record integrity](data/033-flat-record-integrity.tsv), and the existing [recovery table](data/033-coverage-checks.tsv) preserve this repeat independently. Application/boot OAT together account for 36.69% of recorded fault addresses, not 36.69% of I/O bytes or delay. A default-off VMA readahead experiment is prepared in [OPT-034](034-oat-mapping-readahead.md); it remains a hypothesis requiring runtime comparison.

## Limits and next decision

This is instrumented diagnosis, not an unperturbed speed benchmark. Mapping names are coarse and the old initial-map reader truncates names at whitespace. An unavailable/zero/unmapped address remains unknown. A count of faulting addresses is neither bytes read nor time blocked. Swap snapshots do not prove which individual faults performed swap I/O. Choose a runtime experiment only after examining the actual data categories; no global swap, VM, or perf-policy change is part of this work.

## Evidence and rollback

Private source snapshots, binaries, build metadata, and prepared controllers are under android/private/fault-address/ and the user's build host aosp/pkg/simpleperf-fault-address/. Original host/ARM tools were preserved before building. Disable this diagnostic by using the installed original profiler; no application or image rollback is needed. Keep private app content and raw memory metadata out of Git.
