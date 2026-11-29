# Offline manager candidate, 2026-10-29

The newer [startup-handoff candidate](070-native-startup-handoff-gap.md) retains this runtime byte-for-byte and has its own matching host kit and verification results. Artifact identities and earlier results below remain preserved.

This prepared candidate extends the [owner/power checkpoint](owner-checkpoint-20261029.md) with OPT-065–067 and the OPT-068 delivery gate. Public versionName remains 0.1 and internal versionCode remains 6. Runtime source is `ae6538e`, host source remains `a9bcc11`, and the packaging gate is `7f32ada`. Nothing in this checkpoint has been deployed. No Kindle unlock, display/touch acquisition or power operation was requested.

## Changes and evidence

| Record | Independently verified result |
|---|---|
| [OPT-065](065-storage-timeout-lifecycle.md), `037ead1` | The manager removes completed/obsolete storage deadlines from its existing main Looper. Android compilation and framework-source review pass; actual queue/heap observations remain zero. |
| [OPT-066](066-version-pattern-reuse.md), `30fa477` | A shared compiled Pattern replaces per-call compilation. In each warmed host batch of 8,000 normalizations, cumulative allocated Java bytes fall from 7,784,000 to 2,128,000. Both independent JVM cohorts are preserved. |
| [OPT-067](067-plain-version-fast-path.md), `ae6538e` | Bounded printable ASCII String versions bypass the matcher, with a lazy fallback Pattern. Against the already-cached control, warmed host ASCII batches allocate zero measured bytes rather than at least 784,000; mixed batches fall from 2,128,000 to 1,424,000. |
| [OPT-068](068-packaged-type-definitions.md), `7f32ada` | The package gate rejects missing definitions for referenced Kairos types, including array components and contiguous secondary DEX entries. Thirteen focused tests and all three real positive APKs pass; the preserved stripped-holder counterexample changes from accepted to rejected. |

Allocation figures are cumulative host Java allocations in fixed synthetic workloads, not retained Android heap or device latency. OPT-066 and OPT-067 have different controls; do not add their percentages. First-use, native ICU allocation, real metadata distributions, physical startup, reading and battery effects remain unmeasured. OPT-068 changes delivery validation, not runtime behavior or APK signing.

## Verification and retained regression finding

Ten pure Java contract suites pass on the build host, including 355 differential version inputs, 4,000 concurrent normalization calls and a separate fresh-JVM first-use fallback test. Raw output is retained in ignored `android/private/manager-lifecycle-20261029/ascii-all-contracts.log`. Each APK compiled for Android 7; its build metadata remains 0.1/code 6 and SDK 25. The new package gate accepts the extracted candidate with 58 definitions, including the lazy Pattern holder.

The integrated Linux Python run executed 78 tests: 77 passed and one owner-fixture assertion failed. The contended-publication test observes reading mid-iteration, then writes an exit marker. Cancellation can reach either the next loop condition (status 0) or the managed-command lease check (status 1), both entering the existing EXIT recovery path. That fixture incorrectly required only status 0. Preserve the failed run as `android/private/manager-lifecycle-20261029/final-python-linux.log`; it is not a green full-suite result.

Test correction `b869134` accepts those two cancellation statuses while requiring the recovery boundary and expected state publications. A new gated fixture requests exit after reading publication but before the touch query and requires status 1, no guest touch query and recovery. These seven owner tests are Linux-only and explicitly skip on macOS. Automatic approval initially rejected uploading the one updated test file to the existing build host without explicit source-transfer authorization. No upload occurred on that attempt and no alternate transfer was attempted. The owner then explicitly authorized that file and its execution. All seven owner cases pass in 25.575 s, followed by all 79 integrated Python tests passing in 33.712 s. Preserve `owner-cancellation-race-linux.log` and `final-python-linux-cancellation-fixed.log` alongside the original failure. No production owner/lease behavior or host payload changed.

Local macOS discovery initially failed four native-startup fixtures because they unconditionally read Linux procfs. Commit `67ce767` marks that already Linux-specific class explicitly; no test body or Linux assertion changes. The corrected local run executes 79 discovered tests: 67 pass and twelve explicitly skip (seven owner, four native-startup, one BusyBox-dependent timeout). Preserve both `final-python-macos.log` and `final-python-macos-platform-fixed.log`. These skips do not accept Linux behavior.

The twelve shell-suite results from the earlier `a9bcc11` host checkpoint are reused explicitly, because that payload is byte-identical. They are not new executions. Real Android manager lifecycle, queue retention and device performance remain pending; host fixture success would not substitute for them.

## Prepared artifacts

Ignored package-only directory: `android/private/kairos-manager-candidate-20261029/package/`. It contains exactly the four archive/checksum files. Private `BUILD.json`, the extracted APK, logs and counterexample artifacts stay outside that directory and outside Git.

| Artifact | Bytes | SHA-256 |
|---|---:|---|
| runtime-update.tgz | 7,686,791 | `fcbed37e2f1cc8dfabf13dd75055f8ca375632b54b536942342b7e37bbdab7d7` |
| reader-host-update.tgz, reused unchanged | 133,805 | `9f3546792e20a843bfb636434df13cebf8b28b4fb6f68ca29424a38ac216c672` |
| Kairos.apk within runtime | 38,092 | `00edc116f97efd938736b5e74739461635c86162b7e37670153c3e3a0ab6de8f` |

Both external archive checksums and all 38 runtime/55 host payload hashes pass. The member sets are unchanged. Against the owner candidate, only Kairos.apk and RUNTIME_SHA256SUMS differ; the host archive is byte-identical and its packaged scripts match the worktree. Accepted ART, repaired services and controls hashes remain unchanged. No disposable test APK, screenshot, account/book content or user data is packaged.

## Remaining work

The corrected Linux regression is complete; the failed initial run remains preserved. Before any future installation, confirm the device is stopped and the unchanged memory/headroom requirements hold, then use the complete matching package pair and preserve rollback. Begin with bounded virtual-only startup/cancel/recovery and manager navigation/stats observations. Physical testing is deferred while the owner has no device access. No deployment or foreground test is scheduled by this checkpoint.
