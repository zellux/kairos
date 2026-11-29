# OPT-032: Locate native callers of main-thread major faults

- Type: diagnostic experiment; no runtime optimization applied.
- Status: main-thread instruction/callchain profile completed; fault-target addresses were not recorded.
- Date: 2026-10-28, America/Los_Angeles.
- Prerequisites: OPT-029, OPT-030, and OPT-031.

## Question

Comment opening still causes substantial local reads and main-thread file faults. The interaction-trained AOT candidate did not reproduce its first favorable result and was rolled back. Identify the native code executing at major faults before choosing another runtime change, such as loader/font or I/O work.

A sampled instruction/callchain identifies a caller, not necessarily the inode whose data faulted. Do not describe a DSO ranking as a direct measurement of backing-file reads or a complete Java stack.

## Existing tool and scope

The current AOSP output already contains system/xbin/simpleperf, 308916 bytes. Primary source checks in system/extras/simpleperf/cmd_record.cpp, cmd_report.cpp, event_selection_set.cpp, and environment.cpp established the supported options and behavior:

- Attach only to the existing application main TID with `-t`, `--no-inherit`, and `major-faults:u`.
- Use `--call-graph fp` explicitly. In this version `-g` defaults to DWARF user-stack dumping, which is not used.
- Use a 64-page event ring and period 1. A helper workload marks recording readiness and exits after 30 seconds; the existing framework watchdog independently bounds the session.
- Root takes the early return in CheckPerfEventLimit without setting security.perf_harden. Record perf_event_paranoid before/after and require it unchanged. Never change global perf/VM policy to make an unavailable event work.

Run a one-second stat preflight before any app click. If unsupported or denied, stop without injection. Otherwise require the exact reviewed reader body, wait for recorder readiness, then run the existing guarded underline trace. Keep physical output zero and host event1 absent. Produce DSO/symbol count reports on-device; raw perf data remains in the guest. Report/trace files stay private unless converted to anonymous code/metric summaries.

This is an instrumented diagnostic, not an unperturbed latency benchmark. Profiler setup, symbol access, event handling, and input sampling can affect the working set.

## Earlier attempts

The initial prepared upload and SSH start both timed out before connection, creating no framework session, perf event, comment input, or result. The last confirmed runtime artifact is the restored accepted 82641320-byte AOT from ODEX_INSTALL_PASS, backup 20261028113447. Do not treat the connection attempt as a failed application/profiler performance sample.

## Recorded instruction profile

After the owner woke the device, wLiMHs / framework 11UQJV rejected fixed 384 MiB admission because host headroom was below the required 458752 KiB. No container started; managed recovery passed. A later read showed 459324 KiB availability, and the unchanged guard admitted the retry Geosa7 / framework FrgDsY with 472232 KiB. The ready handshake was corrected before recording to use the Android shell builtin `[ -f ... ]`; this Android image has no standalone /system/bin/test.

The accepted 82641320-byte AOT, 384 MiB, reviewed reader body, headless display, and no host touch exposure were retained. The idle one-second stat preflight succeeded. The recorder targeted main TID 806 with period 1, a 64-page ring, explicit frame-pointer callchains, no inheritance, and a 30-second helper workload. The reviewed underline opened the comment overlay, confirmed by the static label check.

The report contains **8746 samples and event count 8746**. The adjacent numeric trace measured a main-thread major-fault delta of 8747 over 27.54 seconds, process read_bytes delta 171290624, and main CPU delta 145 ticks at 100 ticks/s. The recording/trace windows are not identical: this agreement does not prove an exact capture-completeness percentage. Sample loss has not been independently counted. These instrumented observations are not comment-completion latency.

| Instruction module / symbol | Samples | Share |
|---|---:|---:|
| libc.so, all symbols | 4286 | 49.01% |
| libc.so: memset | 4214 | 48.18% |
| libart.so, all symbols | 2621 | 29.97% |
| boot-framework.oat | 438 | 5.01% |
| libft2.so | 401 | 4.58% |
| Application base.odex | 106 | 1.21% |

Counts describe the instruction executing at each fault, not CPU-time shares or bytes read from those modules. In particular, an instruction inside memset can fault on its destination. Its percentage cannot be interpreted as repeated reads of libc text. Likewise, 1.21% in app odex does not mean only 1.21% of faulted data came from that file. ART samples include class descriptor lookup, interpreter calls, string comparisons, virtual-method lookup, and related paths.

[All module counts](data/032-major-fault-dso.tsv) and [all flat symbol counts](data/032-major-fault-symbols.tsv) each sum to 8746. [The numeric sample window](data/032-comment-samples.tsv) preserves the separate counter trace. Frame-pointer caller/callee expansion contains many unresolved ancestors, so it does not identify a reliable parent for all memset samples.

## Report-only follow-up and limits

UqaAr0 / framework FiPq09 booted a bounded app-free session solely to expand the saved recording; it did not inject input or record new app events. It used 384 MiB with 462380 KiB host availability. In that later session, /dev/zram0 was reported as 131068 KiB in size and fully used; global swappiness was 60. Kernel version was 5.15.41-lab126. This swap observation is not time-aligned with the earlier comment trace and does not identify how much swap belonged to the application. It motivates collecting per-mapping swap/fault information, not changing global swap policy.

The original sample format includes instruction IP and callchains but not PERF_SAMPLE_ADDR. It cannot reconstruct which data region faulted. The next measurement should record fault addresses and map them to anonymous/shared/file regions. Do not choose a new AOT, font, readahead, or swapping policy from caller percentages alone. read_bytes is task I/O accounting, not a measurement of physical flash traffic.

Geosa7 final cgroup peak was 402653184 bytes, limit hits 188, OOM 0. Both sessions reported framework recovery success and done markers. After the report-only follow-up, container and framework/foreground/display/home-ui/app locks were absent, preventScreenSaver=0, and /var/local had 65460 KiB available. perf_event_paranoid remained 2 before/after recording and in the report-only session. No global perf/VM setting or physical screen/input ownership changed.

## Reproduction and evidence

Private prepared files: android/private/headless-input/fault-profile-controller.sh and fault-profile-master.sh. The admission failure is retained in fault-profile-admission-11UQJV.log. Completed trace/report evidence is in fault-profile-Geosa7/ and fault-callchain-UqaAr0/, with separate boot logs. Deploy and run the bounded master with fixed 384 MiB, collect only the allowlist, and verify recovery. Raw perf data remains in guest /data/local/tmp/weread-major-faults.data; no user-stack memory dump was requested. If the tool is unavailable, retain that result without weakening host policy.
