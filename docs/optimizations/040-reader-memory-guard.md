# OPT-040: Reject undersized reading sessions and recover after guest OOM

- Type: runtime reliability.
- Status: deployed; device rejection and supported-budget session checks passed.
- Date: 2026-10-29, America/Los_Angeles.
- Related commits: `74c3c57`; follows `55856cc` and the separate low-budget trial recorded in OPT-039.

## Change

The generic framework budget policy intentionally allows a 320 MiB fallback. In trial `DV5jss`, the host was only 276 KiB below the 384 MiB selection threshold, but the 64 MiB smaller guest could not sustain the shared reader workflow: it recorded an OOM kill and returned to the stock Android home behind the independent session menu. The normal owner previously checked OOM only during bootstrap, so this did not promptly end the reading session.

Normal WeRead and Kairos sessions now require at least the validated 384 MiB guest budget while retaining the full 64 MiB host reserve. Insufficient headroom or an explicit 320 MiB override is rejected before container/cgroup creation and before manager-ready acknowledgement. The caller receives a short instruction to close other applications and retry. This does not force a larger budget or alter host VM, caches, swap, native processes or the generic 320 MiB diagnostic policy.

The owner also checks its own guest OOM counter throughout the active session. Any OOM kill or unavailable/malformed counter stops the session through existing ordered recovery with `guest-memory-failure`. The check neither signals an unowned process nor writes to kernel memory policy.

## Conditions and metrics

The original auto thresholds and reserve are unchanged: 384 MiB needs 458,752 KiB host MemAvailable, while 416 MiB needs 491,520 KiB. A single preflight snapshot is conservative and does not guarantee that a later arbitrary APK will fit. The minimum reflects current validated reader workflows, not a claim that every lightweight app requires 384 MiB.

## Results

| Configuration | Samples n | Result |
|---|---:|---|
| Boundary and override regressions | 1 suite | Exactly 458,752 KiB accepts 384 MiB; 458,751 / 458,476 / 393,216 KiB and explicit 320 MiB are rejected |
| OOM-counter fixtures | 1 suite | Zero accepted; positive, malformed, empty and missing counters rejected |
| Session, power and bootstrap regressions | 1 suite | Existing Linux recovery/power checks and five real-bootstrap fixture cases pass |
| Device minimum-budget rejection, `fdNIL1` | 1 | Explicit 320 MiB request rejected in 0.27 s; no manager-ready acknowledgement, framework/cgroup or container; lease cleared and original power retained |
| Supported-budget Kairos session, `QLgbeh` | 1 | 384 MiB, full repeated virtual navigation/exit, OOM 0; reused sample from OPT-039 |
| Original WeRead profile, `CGuXpR` | 1 | 384 MiB, original direct reader boot/duplicate start/timed recovery passed; OOM 0 |

The direct WeRead regression reached content in 58.29 s from host request and recovered in 1.94 s. Its host MemAvailable was 479,972 KiB, peak 402,657,280 bytes and limit hits 9,064. This is a regression check with uncontrolled caches, not a speed comparison against the earlier Library trial. Raw request/ready/restoring/stopped times were 348182.17 / 348240.46 / 348260.47 / 348262.41. The rejection used an explicit 320 MiB override; its exact preflight MemAvailable snapshot was not retained, so none is inferred from a separate host read.

## Conclusion and limits

The guard fails closed around the observed budget boundary and preserves the host reserve. The real public rejection path and both normal supported-budget profiles pass. Positive/malformed OOM-counter branches were exercised with fixtures; no additional real OOM was deliberately induced. This does not eliminate page faults, prevent all future memory pressure or establish a speed improvement.

## Reproduction and rollback

Run `sh android/tests/memory-budget-test.sh`, reader lifecycle/power regressions and `python3 -B android/tests/test_reader_profiles.py`. On an idle Kindle, request `ANDROID_READER_HEADLESS=1 ANDROID_READER_MEMORY_MB=320 ./android-reader.sh start kairos`; require a clear error, no container/cgroup and complete lease cleanup. Then test a supported-budget headless session and normal exit. Do not lower the host reserve to force acceptance. Restore prior host scripts only while stopped to roll back; data.img and runtime images are unchanged by this repair.

## Evidence

The motivating low-budget trial is retained in [OPT-039](039-kairos-launch-feedback.md). Successful earlier 384 MiB navigation cohorts remain separately recorded in [OPT-038](038-kairos-shared-session.md).
