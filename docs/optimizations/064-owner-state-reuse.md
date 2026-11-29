# OPT-064: Reuse the owner's last successfully published state

- Type: steady-reading host process/file work.
- Status: complete-owner fixture comparison and lifecycle checks passed; device deployment pending.
- Date: 2026-10-29, America/Los_Angeles.
- Related commits: follows `243304a`; implementation and this record are committed together.

## Change and ownership invariant

The live owner wrote preparing/reading/sleeping state but reread its own state file through cat on every reading-loop iteration. It now retains its last successful state publication in a local shell variable. The variable advances only after `reader_state` succeeds; a failed control-lock attempt does not advance it. Public status queries still read the published file.

The cache relies on the existing writer protocol: the public entry writes requested before starting the owner; the owner is the only live-state writer under its control lock; recovery first sets `recovery.requested`, revoking the owner lease, and then publishes restoring/stopped. The owner continues to acquire the control lock and recheck its lease before changing a state. An external writer that bypasses lease revocation is outside this protocol. Android's `sys.kindle.reader_state` property is a different object and is not cached by this change.

No polling interval, touch feedback, readiness condition, power operation, command budget or recovery ordering changes. This removes one cat invocation and state-file read per applicable owner iteration, rather than introducing another polling service or a disk metadata cache shared across processes.

## Complete-owner fixture

`test_reader_owner.py` executes the entire production `android-reader-session.sh`, including the real lease/PID/boot identity functions, control-file locking and managed-command helper. Only its two hardware storage roots are remapped to a temporary directory. Android readiness, namespace/property execution and native LIPC operations are adapters; no Android VM, real cgroup, framebuffer, input or native power operation is created. The independent watchdog and native recovery are replaced at their boundaries, so this does not establish their physical-device behavior.

The source requests the existing 384 MiB budget, but the fixture stores it in a private plain file rather than enforcing a real cgroup limit. That value is not a measured RAM condition. Real host flock supplies the control lock, and real BusyBox supplies command timeouts. An initial fixture run failed because the host BusyBox lacks its flock applet; the fixture now delegates only that applet to the host's real flock. Production code was not changed to accommodate the host.

## Matched work counts

The exact owner at `243304a` was hash-verified and preserved on the build host before replacement. One complete fixture workload per version stops after five awake touch polls, with the same constant property values and mocked native operations.

| Metric per five-poll workload | Control | Candidate |
|---|---:|---:|
| Touch polls | 5 | 5 |
| cat calls reading the owner state file | 5 | 0 |
| State publications | 2 | 2 |
| Mocked native power requests | 4 | 4 |

Both publish preparing → reading and reach the recovery boundary after the controlled exit request. All counts remain in [064-owner-state-work.tsv](data/064-owner-state-work.tsv). The saving is a structural command/file-read count in a headless orchestration fixture; whole-device CPU, memory, battery and interaction latency are not measured. Do not infer a fixed hourly saving from a loop that also spends time running commands.

## Correctness and recovery evidence

Six complete-owner tests pass: fixed reading/exit, reading → sleeping → reading with one publication per transition, recovery revocation preserving an externally published restoring state, a contended first reading write that retries after lock release, and actual owner exit paths for stalled exit/touch queries. The latter two exercise OPT-063 through its real owner call sites and reach the recovery adapter through the owner's EXIT trap; they do not prove physical native recovery. Both stalled commands use real host BusyBox timeouts with controlled sleep processes.

The complete current Linux run passes all 65 Python tests and all twelve existing shell suites. Local macOS execution explicitly skips the owner fixture because it requires Linux procfs, setsid, BusyBox and flock. Device display, touch, live power transitions and long-session/battery acceptance remain pending. Public version stays 0.1.

## Reproduction and rollback

On Linux, run `python3 -m unittest discover -s android/tests -p test_reader_owner.py -v`. For the paired work counts, use `ReaderOwnerTests.start(TEST_STOP_AFTER_TOUCH='5')`, supplying the exported `243304a` owner source for the control. Inspect `touch-count`, `state-reads`, `startup-phases.tsv` and `power-requests` before cleaning up each temporary fixture. The only source substitutions must remain the asserted private framework/cgroup roots.

Raw failed/passed fixture output is retained in ignored `android/private/offline-optimization-20261029/reader-owner-linux.log`, `reader-owner-linux-fixed.log` and `reader-owner-lock-linux.log`. The matched counter harness and full suite outputs are `reader-owner-comparison.log` and `reader-owner-full-linux.log`. Revert this commit and repackage the matching host scripts to restore per-iteration state readback. No APK, Android image, signing, AOT or user-data change is involved.

## Later integrated cancellation-race finding

The later manager-candidate Linux run (`android/private/manager-lifecycle-20261029/final-python-linux.log`) executed 78 Python tests and retained one failure in the contended first-publication test. This does not overwrite the earlier passing run. The fixture requested exit immediately after seeing reading; that publication is mid-iteration. The unchanged owner's next loop condition may end normally with status 0, or its managed-command lease check may reject the newly revoked lease with status 1. Both enter the EXIT recovery boundary.

The fixture now accepts either cancellation status while requiring expected publications and recovery. A separate deterministic gate holds the mocked power-restoration command after reading publication, requests exit, then releases it. It requires status 1, no guest touch query and recovery, exercising the unchanged production command guard. Updated Linux execution is pending explicit authorization to transfer this one changed test file to the existing build host; automatic approval rejected the attempted transfer, and no upload occurred. macOS explicitly skips these seven Linux-only cases. No production code, lease rule or package payload was changed to accommodate the assertion.

The owner subsequently explicitly authorized that single-file upload and execution. All seven updated owner tests pass on Linux (25.575 s), including the gated cancellation case; the following integrated run passes all 79 Python tests (33.712 s). Preserve the original failure and the separate corrected outputs, `owner-cancellation-race-linux.log` and `final-python-linux-cancellation-fixed.log`, in the same private manager-lifecycle directory. This resolves the fixture-verification blocker without changing production scripts.

## Later sleep/wake cancellation assertion

The integrated-bootstrap offline run retained a separate failure in the sleep/wake fixture's final status-zero assertion (`android/private/integrated-bootstrap-20261030/full-linux.log`, 89 cases, one failure). It requested exit immediately after observing the second reading publication, exposing the same documented mid-iteration lease-cancellation status 1 as the contended case. The fixture now accepts status 0/1 while requiring all four expected state publications and the recovery marker. The gated cancellation test continues requiring status 1 at its deterministic boundary. No production return/lease behavior is changed. The corrected full cohort is retained separately rather than overwriting the failure.
