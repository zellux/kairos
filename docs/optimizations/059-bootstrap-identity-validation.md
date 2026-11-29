# OPT-059: Validate each managed container command at execution

- Type: startup validation work.
- Status: offline wrapper/bootstrap contracts passed; device deployment pending.
- Date: 2026-10-29, America/Los_Angeles.
- Related commits: follows `9912d6f`; implementation and this record are committed together.

## Change

Each bootstrap `android()` invocation previously ran a full `container_running` check, compared the saved framework identity and entered `android-shell.sh`, which ran the full check again. The repeated check includes process identity, PID/mount namespaces, namespace PID 1, process liveness and root inode validation.

The managed bootstrap now supplies its expected identity file to `android-shell.sh` through `ANDROID_EXPECT_INIT_IDENTITY`. The execution wrapper performs its existing live-container validation, then compares that saved identity to the current init identity before namespace entry. The parent retains its reader lease check and existing timeout, without repeating the wrapper's live-container validation. The original WeRead fallback installation now also supplies the expected identity under its existing 120-second bound. Generic diagnostics without this optional environment variable still perform their original live-container validation.

No container identity is cached across commands, no namespace/root check is removed from the execution wrapper, and a mismatched/missing identity cannot execute a guest command. As before, this is a point-in-time validation rather than an atomic kernel transaction spanning validation and exec.

## Conditions and measurements

The production bootstrap executes against the guest-service fixtures with counters at the outer validation function and wrapper boundary. The control is the exact script at `9912d6f`, after OPT-054 batching; both paths use an immediately ready Kairos boot and publish `app.ready`. The legacy control fixture permits its historical absence of the new environment variable. Separate real-wrapper tests verify the candidate's validation and expected-identity handling.

| Fixture run (n=1 each) | Outer validation calls | Wrapper validation calls | Total attempts |
|---|---:|---:|---:|
| Control at 9912d6f | 25 | 21 | 46 |
| Candidate | 4 | 21 | 25 |

Twenty-one repeated validation calls are removed; container command entries remain 21. The initial absent-container check is included as an attempt, not a successful full validation. This is deterministic validation work, not elapsed-time or physical boot evidence. Do not add this reduction to OPT-054 as if both used its earlier control.

## Correctness and limits

Fourteen focused offline tests pass: the eight bootstrap/profile contracts and six executions of the actual namespace wrapper with validation/exec adapters. The latter cover a matching identity with one validation, mismatched identity, missing identity file, dead container, identity replacement during validation and the diagnostic path without an expected identity. Rejected cases never invoke the fake namespace executor. The profile fixtures require the expected identity on every candidate call, including the original WeRead fallback installation.

Shell syntax and whitespace checks pass. These adapters do not establish real kernel namespace races, device startup timing or physical recovery acceptance. Device deployment remains pending; the public version stays 0.1 and memory/display policies are unchanged.

## Reproduction and rollback

Run `python3 -m unittest android.tests.test_container_shell android.tests.test_reader_profiles` and shell syntax checks for `android-shell.sh` and `android-reader-boot.sh`. For the counters, run `ReaderProfileTests.boot('kairos', TEST_ALLOW_LEGACY='1')` with the current bootstrap and with only its fixture copy replaced by `git show 9912d6f:android/kindle/android-reader-boot.sh`. Count `outer-validations` and `wrapper-validations` lines; both runs must return zero.

Package and update both host scripts together while Android is stopped. Revert this commit and repackage to restore the earlier duplicate validation; no Android APK, image, signing or user-data changes are required for this host-only change.

## Explicit-option follow-up

[OPT-062](062-power-command-identity.md) replaces the bootstrap's environment-only handoff with `--expect-init IDENTITY_FILE -- COMMAND`. The wrapper retains environment compatibility for earlier development callers, but current managed calls use the explicit form so a legacy pass-through wrapper fails instead of silently ignoring the expected identity. OPT-059's recorded fixture counts remain historical evidence for its implementation; the complete matching host kit remains required.
