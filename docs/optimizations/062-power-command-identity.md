# OPT-062: Reuse an explicit execution-time identity gate for power commands

- Type: power-transition validation work and partial-update compatibility.
- Status: offline execution/ordering checks passed; device deployment and timing pending.
- Date: 2026-10-29, America/Los_Angeles.
- Related commits: follows `194d3c6`; implementation and this record are committed together.

## Change

The power command helper repeated the same complete container validation as its `android-shell.sh` child. It now retains the reader lease check and existing five-second timeout, and supplies the saved framework identity to the execution wrapper. The wrapper performs its live PID/starttime/namespace/root checks and compares the saved identity immediately before namespace execution, as already used by the bootstrap in OPT-059.

Review also exposed a partial-update weakness in the environment-only interface introduced by OPT-059: an older wrapper silently ignores an environment variable it does not understand. Managed bootstrap and power calls now use explicit arguments:

```text
android-shell.sh --expect-init IDENTITY_FILE -- COMMAND [ARG...]
```

The new wrapper consumes and validates that option before forwarding the command. An old pass-through wrapper forwards the unrecognized option as the guest command and cannot execute the intended command. This avoids silently dropping the expected-identity condition if only some host files have been updated. The wrapper retains its environment form for earlier development callers; ordinary diagnostics without either form retain their original live-container validation. Incomplete explicit options fail before execution.

Sleep/wake state transitions, polling intervals, retries, guest properties, physical input gates and recovery ordering are unchanged. This change introduces no new process/service, APK, public version or memory-budget change. Deploy the complete matching host kit while stopped.

## Conditions and work counts

The real power helper and real execution wrapper run against identity/namespace-execution adapters. The control is the helper at `194d3c6`; the candidate uses the explicit identity option. One workload per version issues 20 identical property-read commands. The metric counts function/execution boundaries, not actual namespace syscalls or CPU time.

| Per 20-command workload | Control | Candidate |
|---|---:|---:|
| Reader lease checks | 20 | 20 |
| Five-second timeout invocations | 20 | 20 |
| Container validation calls | 40 | 20 |
| Guest command executions | 20 | 20 |

All counts are retained in [062-power-validation-work.tsv](data/062-power-validation-work.tsv). Twenty duplicate validation calls are removed. No wake-latency, steady-reading CPU, process-RSS or battery improvement is inferred from this fixture.

## Correctness and compatibility

The 25 focused wrapper/bootstrap/power tests pass locally. They cover valid identities, stale/missing identities, dead containers, expired reader leases before any timeout/entry, identity replacement during live validation, exact timeout preservation, malformed explicit options, option removal before guest execution, legacy environment compatibility and generic diagnostics.

The execution adapter runs a controlled shell command through the host's real env program to prove both sides: the new wrapper executes the intended command after consuming the option, while the legacy forwarding adapter fails without executing it. A separate run uses the exact old wrapper exported from `2546bd2`; it exits 127 and does not create the controlled target. No real namespace, power, screen or input operation occurs in these tests.

The complete Linux fixture run contains 56 Python tests and all 12 existing unprivileged shell suites; it also covers the real sleep/wake ordering and recovery adapters. The initial attempt to run the ordering shell suite on macOS could not read `/proc/uptime`; that platform mismatch is not a production power result. Local execution-only tests and Linux ordering tests are the applicable evidence. Shell syntax and whitespace checks pass.

Actual kernel namespace races remain outside these adapters. Validation is point-in-time, not a kernel transaction across exec. Device timing, live wake/recovery acceptance and deployment remain pending because the owner has no physical access.

## Reproduction and rollback

Run `python3 -m unittest android.tests.test_power_command android.tests.test_container_shell android.tests.test_reader_profiles`. On Linux, run the full existing Python suite and `sh android/tests/reader-power-test.sh`; the complete checkpoint also runs all twelve unprivileged shell suites. For work counts, use `PowerCommandTests.execute(repeat=20)` with the current helper and with a private control exported from `194d3c6:android/kindle/android-reader-power-common.sh`.

Raw Linux results are in ignored `android/private/offline-optimization-20261029/explicit-identity-linux.log`; the actual legacy-wrapper check is in `legacy-wrapper-explicit-option.log`. Revert this commit and repackage the matching host scripts to restore the previous candidate. No Android image, signing or user-data migration is involved.
