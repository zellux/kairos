# OPT-074: Check installed packages through the native Binder command

- Type: startup VM launch reduction.
- Status: host installed; query-only benefit measured; no end-to-end speedup established by single startup observations.
- Date: 2026-10-30, America/Los_Angeles.
- Related commits: follows `39d15c5`; legacy control is the installed bootstrap before this change.

## Change

Normal bootstrap used pm path only to decide whether the selected package is installed. On this target, pm launches app_process and a Java VM. The native cmd program delegates package list packages --user 0 to PackageManager's shell implementation inside the already-running system process. Android 7's command table does not provide cmd package path.

The bootstrap now queries cmd package list packages --user 0 PACKAGE and requires an exact package:PACKAGE output line. PackageManager's substring filter alone is insufficient: a similarly prefixed package must not count as the target. Missing Kairos still fails before launch/installation; the original WeRead installation fallback, signature-preserving APK path, readiness and recovery remain. No package metadata/XML is read directly, no package is enabled/disabled and no app data or version changes.

## On-device query comparison

Private controller `/var/local/kairos-package-bench.xql1Qn` creates a bounded virtual-only Kairos session with fixed 384 MiB and a 60-second reading limit. After the app is ready, four query pairs alternate legacy/native execution order. Both use the real existing namespace wrapper and target org.kairos.launcher in the same guest. Every query must return success and its expected nonempty/exact package output. Legacy installed host scripts remain unchanged during this query-only comparison. No physical display/input or book content is involved.

| Query | n | Median elapsed | Range |
|---|---:|---:|---:|
| Java pm path | 4 | 950 ms | 940–970 ms |
| Native cmd package list | 4 | 80 ms | 70–90 ms |

The observed median difference is 870 ms for this warmed-session query workload, not a measured cold-start saving. /proc/uptime has 10 ms precision here. Wrapper validation, process execution and Binder output are included; CPU time, I/O, live memory and physical completion are not measured. Both modes share one guest/cache history and are not independent cold-boot samples. All eight samples are in [074-native-package-query.tsv](data/074-native-package-query.tsv). The controller requests normal stop after the samples, requires done and observes preventScreenSaver=0.

## Correctness and scope

Nine local real-bootstrap fixture tests pass: both profiles, the existing 21-container-entry assertion, service/setup failures, missing Kairos, prefix-only package mismatch, WeRead installation fallback, splash rejection and invalid profile. The exact-match test requires the native command and rejects the launch when only PACKAGE.extra is listed. There is still one namespace entry for the query; one Java VM invocation is replaced, not seven readiness waits removed.

Raw baseline/query/fixture output is private under `android/private/startup-optimization-20261030/`. A full-startup before/after cohort is still needed for end-to-end attribution. Keep this saving separate from HOME, consolidated bootstrap and polling candidates; do not add their estimated milliseconds.

## Reproduction and rollback

Run `python3 -m unittest discover -s android/tests -p test_reader_profiles.py -v`. On a bounded virtual session, compare pm path org.kairos.launcher with cmd package list packages --user 0 org.kairos.launcher, validate outputs and alternate order. To roll back, restore the complete preceding host kit while stopped. No Android APK/jar/library rebuild or user-data change is required.

## Verified host deployment and whole-startup observations

Host implementation `ec8db0d` is installed as a complete 57-payload kit while stopped, with retained full host rollback. The archive is 164,798 bytes, SHA-256 `88e271e9c35837d9308bffeb8e57d5d5da0830db2fd325fe65fd57e9cd1ec5d0`; no Android runtime/APK or data was updated. Nine matching Linux profile tests pass in 1.713 s. Private package/install data is under `android/private/kairos-native-query-candidate-20261030/` and `android/private/native-query-deploy-20261030/`.

The first post-install attempt was cancelled by startup-sleep before container.ready. Its original private controller incorrectly printed a completion label merely because recovery reached done; that attempt is excluded and retained. The repeat controller additionally requires app.ready. The later full startup reaches app.ready in 31.92 s versus the earlier baseline's 29.64 s. Java-service and storage phases varied, so the native query has not demonstrated an end-to-end startup speedup in these single, uncontrolled samples. The pre-launch phase was 2.77 s versus 3.56 s, but that is likewise not an isolated effect estimate. Preserve all three outcomes in [074-full-startup-observations.tsv](data/074-full-startup-observations.tsv).

The repeat uses a bounded idle-activity observer because the device had automatically slept between tests. It pulses the existing native idle timeout only while powerd reports active, stops on manual sleep/deadline, does not inject keys/input and leaves preventScreenSaver unchanged. Both measured sessions use fixed 384 MiB and automatic normal recovery; neither acquires physical input/display. The 870 ms query-only median difference remains the supported isolated result; do not replace it with a whole-boot claim or discard the slower end-to-end observation.
