# OPT-060: Builtin-only OOM polling candidate rejected

- Type: host polling process experiment.
- Status: rejected before commit/deployment; original implementation retained.
- Date: 2026-10-29, America/Los_Angeles.
- Related commits: evaluated after `751ba03`; only this result record is committed.

## Hypothesis and candidate

The reader owner checks `memory.oom_control` once per second through `android_memory_oom_free`. Its current implementation captures awk's output and checks both its exit status and the exact zero count. A candidate replaced awk with a shell `read` loop to avoid an external utility on each check. No memory budget, reserve, sleep or display behavior was changed.

The candidate accepted exactly one `oom_kill 0` record and rejected duplicate, missing, malformed or nonzero counters. It also handled a last line without a newline. Existing budget/OOM checks and added malformed/duplicate cases passed locally. A function override confirmed ordinary polling did not invoke awk. These were structural checks, not a device CPU or battery measurement.

## Decisive failed check

A local fixture supplies a valid `oom_kill 0` record. A narrow adapter around the real shell read builtin closes only that test process's input after the first successful read. The next real read reports `Bad file descriptor`. The candidate loop treats that nonzero read status like end-of-file, accepts the previously seen zero and returns success:

```text
read: read error: 0: Bad file descriptor
BUILTIN_CANDIDATE_ACCEPTED_AFTER_READ_ERROR
```

This deterministic fault-injection run (n=1) fails the required handling of unavailable/error state. It is not a real cgroup failure or device run. The loop's `done ... || return 1` does not repair the problem because its condition already consumed the read error as normal loop termination. Adding more ordinary input fixtures cannot establish the missing I/O-error distinction.

## Decision and retained state

Reject the candidate. Restore the exact `751ba03` memory-budget implementation and its test file; retain awk's explicit failure propagation. No change is packaged or deployed from this experiment. No speedup, process-count improvement on device, memory saving or battery result is claimed. The prepared 0.1 candidate from OPT-053–059 is unaffected.

A future implementation would need an interface that separately reports complete read, EOF and I/O error, with fault-injection coverage. Introducing a new persistent native helper solely for this tiny check has not been justified by measurements and is not part of this work.

## Evidence and reproduction

The rejected source, ordinary test extension, fault adapter and exact output remain in ignored `android/private/offline-optimization-20261029/oom-builtin-candidate.sh`, `oom-builtin-tests.sh`, `oom-read-error.sh` and `oom-read-error.log`. Run the private `oom-read-error.sh` in an isolated shell to reproduce; it creates only a temporary file and affects its own stdin. The original test remains reproducible with `sh android/tests/memory-budget-test.sh`. No root, device, kernel policy or physical access is needed.
