# OPT-063: Give normal reader polling an explicit command deadline

- Type: runtime responsiveness/failure containment and shared command policy.
- Status: offline BusyBox timeout and recovery-adapter tests passed; device deployment pending.
- Date: 2026-10-29, America/Los_Angeles.
- Related commits: follows `6d7d3eb`; implementation and this record are committed together.

## Problem and change

The normal owner read exit requests and touch epochs by invoking `android-shell.sh` directly. Neither call had a command timeout or the saved framework-identity condition. An owner blocked in one of these queries could retain a live PID: the independent watchdog's owner-death check alone does not prove that the owner is making progress. This is a source-level failure mode, not an explanation established for previous owner-reported comment delays.

A shared `reader_android` helper now keeps the reader lease check, explicit saved-init identity and command timeout in one place. The two owner polls use its five-second budget and propagate failure to the existing owner exit/recovery path. Bootstrap uses the unchanged 20-second command budget and 120-second fallback-install budget; power commands retain five seconds. The fallback installer now also rechecks the reader lease immediately before execution. Unknown, zero or unbounded budget values are rejected.

The helper lives in the existing reader common module; it adds no executable, daemon or persistent thread. Query frequency, sleep/wake ordering, physical input gates, native power policy and memory admission remain unchanged. This is failure containment, not a measured steady-state speedup. Owner polls now pay the existing BusyBox timeout/lease machinery, whose CPU and battery cost needs device measurement.

## Evidence and measurements

The actual shared helper and namespace wrapper run through controlled identity/namespace adapters. The Linux-only stalled-command test uses the host's real `/usr/bin/busybox timeout`, a controlled `/bin/sleep 30` command and a caller EXIT trap that writes a private marker.

| Observation | Result |
|---|---|
| Configured owner command deadline | 5 s |
| Interruptible stalled-command run (n=1) | Nonzero return after 5.004 s |
| Caller EXIT trap | Executed |
| Existing boot/install budgets | 20/120 s preserved by focused checks |
| Invalid budgets | 0, -1, 10000 and invalid rejected before guest execution |

The current Linux fixture run passes all 59 Python tests and 12 unprivileged shell suites, including reader recovery/lease/identity, power ordering, partial entry/retry and stale ownership. Local focused tests pass 28 cases with the real-BusyBox case explicitly skipped because BusyBox is not available on that macOS test PATH. The bootstrap fixtures now source the real reader common implementation and override only their reader-lease adapter; they no longer duplicate the shared command policy.

These observations prove the tested helper deadline and caller-trap behavior. They do not prove that arbitrary uninterruptible kernel I/O can be killed in five seconds, that all descendants of an arbitrary hung command disappear, or that a real Kindle returns home within five seconds. Actual owner/native recovery from a stalled property command, steady-state overhead, physical display/touch and long-sleep/battery behavior remain unmeasured. Device deployment has not occurred.

## Reproduction and rollback

Run `python3 -m unittest android.tests.test_power_command android.tests.test_reader_profiles android.tests.test_container_shell`. On Linux with BusyBox on PATH, the stalled-command case runs rather than skipping. Run the full current Python suite and the twelve existing unprivileged shell suites for recovery contracts. The controlled command and marker are temporary; no device, mount, native power or physical input is used.

Raw output is retained in ignored `android/private/offline-optimization-20261029/managed-deadlines-linux.log`. Revert this commit and repackage the matching host scripts to restore the earlier separate command helpers and unbounded owner polls. No Android APK, signed reader, AOT or data migration is involved. Public version remains 0.1.

## Complete-owner follow-up

[OPT-064](064-owner-state-reuse.md) adds execution of the entire owner with private hardware-I/O adapters. Its separate stalled exit-query and stalled touch-query cases both leave the actual owner through its EXIT trap and reach the recovery adapter. This strengthens the call-site evidence beyond the isolated helper test; real native UI restoration and arbitrary uninterruptible kernel I/O remain unverified.
