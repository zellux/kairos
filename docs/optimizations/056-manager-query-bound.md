# OPT-056: Bound manager background reads to one worker

- Type: application-manager concurrency and stale work.
- Status: host lifecycle stress and Android build passed; device deployment pending.
- Date: 2026-10-29, America/Los_Angeles.
- Related commits: follows `e547e6c`; implementation and this record are committed together.

## Change

Installed-app listing, inbox listing and APK inspection each started a new thread on every render/resume. Generation checks protected the visible page, but discarded callbacks did not prevent old reads from running alongside new parses. Repeated refresh/navigation could therefore accumulate background work and retain obsolete Activity state.

These three read-only queries now share one lazily started worker per manager Activity and a queue with capacity one. A new request replaces any waiting request; the running query is allowed to finish. Navigation/pause discard pending work. Destruction closes the executor, discards queued work and interrupts its worker. Queries reject obsolete generations before work, between installed-app metadata loads and after the expensive APK parse/ABI stages. Existing main-thread generation checks still reject stale UI publication.

Install/uninstall confirmation and user data mutations are not submitted to this replaceable queue. No requested install can be silently superseded by a refresh. No persistent cache or extra service is added.

## Conditions and measurements

The JVM concurrency contract blocks a real first worker, submits 32 subsequent reads, then releases the first. A latch establishes ordering and another latch observes completion; no scheduling sleep or timing threshold is used. Thirty independent Java processes repeat the sequence and pause/resume/shutdown cases.

| Metric per burst | Result in all 30 runs |
|---|---:|
| Submitted reads | 33 |
| Executed reads | 2 (running first + newest waiting) |
| Superseded waiting reads | 31 |
| Observed worker threads | 1 |

The old implementation's source creates one thread per request; this test does not claim a measured old-device peak. The bound applies per Activity instance, not across separate instances whose old blocking platform calls have not returned.

## Correctness and limits

All 30 runs verify latest-request selection, no concurrent worker, pending-page removal on pause, resumed work, interrupt on destruction and rejection after close. Android 7 Kairos compilation passes in 17 seconds. VersionName remains 0.1 and versionCode remains 6.

A blocking PackageManager call can ignore interruption and delay the newest query until it returns. The change bounds parallelism; it does not make arbitrary platform parsing interruptible or prove shorter individual parse latency. The generation checks still prevent an old result from replacing the current page. Real UI stress, device memory/latency, rendering and deployment remain pending because Kindle is offline. Normal memory limits and the host reserve are unchanged.

## Reproduction and rollback

Compile `LatestQuery.java` and `android/tests/LatestQueryTest.java` with the existing host JDK and run `org.kairos.launcher.LatestQueryTest` 30 times, then build Kairos. Revert this commit and rebuild to restore separate query threads; there is no app-data or preference migration.

Raw output remains in ignored `android/private/offline-optimization-20261029/latest-query-build.log`.

## Idle-worker follow-up

The initial bounded executor retained its core thread until Activity destruction, including when the manager stayed hidden behind a reading app. The follow-up enables its existing executor's core-thread timeout with a one-second keep-alive. An inactive manager now retains zero query worker threads; the executor creates a worker lazily for the next request. There is no recurring timer or background polling task. The one-running/one-waiting bound is unchanged.

Ten independent JVM runs repeat the burst, observe the actual worker thread terminate during a bounded join, then verify new work after idle expiry, pause/resume and shutdown. All ten report 33 submitted / 2 executed / 1 worker in the burst and 0 live query workers after expiry. Android 7 Kairos compilation passes in 15 seconds. This is a host thread-lifecycle result, not measured device stack/PSS or battery savings. Raw output is in `android/private/offline-optimization-20261029/idle-query-build.log`. Actual device deployment and UI validation remain pending.
