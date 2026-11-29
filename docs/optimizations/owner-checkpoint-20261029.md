# Offline owner and power candidate, 2026-10-29

The later [manager checkpoint](manager-checkpoint-20261029.md) retains this exact host archive and records its newer APK, delivery gate and retained integrated-test finding and corrected result. The artifact identities and earlier successful run below remain historical evidence.

This prepared host candidate extends the [initial offline checkpoint](offline-checkpoint-20261029.md). It includes OPT-062–064 on top of the earlier candidate and preserves the exact same Android runtime archive. Nothing from this checkpoint has been installed on the Kindle. The owner has no physical access; no unlock, display/touch acquisition or native power operation was requested.

Public versionName remains 0.1, internal versionCode remains 6. Runtime source is `9912d6f`; current host source is `a9bcc11`. Later documentation commits do not change these payloads.

## Changes and evidence

| Record | Independently verified result |
|---|---|
| [OPT-062](062-power-command-identity.md) | Power commands delegate identity validation to execution. The fixed 20-command fixture removes duplicate validation calls (40 → 20) with the same 20 lease checks, timeouts and command executions. Explicit `--expect-init` prevents an old wrapper from silently ignoring an environment-only condition. |
| [OPT-063](063-managed-command-deadlines.md) | Normal owner exit/touch polls now share the lease/identity policy and a five-second command budget. Real host BusyBox ends an interruptible stalled command after 5.004 s and runs its caller's EXIT trap. Boot/install budgets remain 20/120 s. |
| [OPT-064](064-owner-state-reuse.md) | The live owner retains its last successful state write. A fixed five-poll complete-owner fixture removes state-file cat calls (5 → 0), with the same two state publications and four mocked native power requests. |

The first two records address redundant work and stalled-command containment; neither establishes a physical wake improvement. The owner deadline adds timeout/lease machinery to previously unbounded polls, whose steady-state overhead needs device measurement. The final change removes a state-file command from the reading loop but does not establish battery savings. Do not combine these fixture counts with earlier benchmarks as a single startup percentage.

## Current verification

- All 65 Python tests and all 12 unprivileged shell suites pass on Linux. The latest run is retained privately as `android/private/offline-optimization-20261029/reader-owner-full-linux.log`.
- Six new tests execute the complete production owner with private hardware-I/O adapters: fixed reading/exit, sleep/wake state publication, real control-lock contention/retry, recovery lease revocation, and both owner property-query stall paths. These reach the recovery adapter through the actual owner EXIT trap.
- The fixture substitutes private framework/cgroup storage roots, simulated Android readiness/property I/O and native LIPC boundaries. Real PID/starttime/boot identity, file locks and BusyBox timeouts run on the host. No Android VM, real cgroup or physical device runs. This is not native UI recovery or memory-pressure acceptance.
- The old wrapper exported from `2546bd2` exits 127 rather than executing a controlled command when given the new explicit option. The new wrapper executes the same controlled command after validating/consuming the option. Earlier environment-based callers and generic diagnostics retain their tests.
- The exact `243304a` owner was hash-verified and preserved for the five-poll comparison. State publication, touched lease metadata and generated observations remain temporary/private; anonymous counts are committed in OPT-064.
- The host BusyBox lacks flock. The owner fixture delegates only that operation to the real host flock and uses real BusyBox for timeouts. The initial fixture failure remains in `reader-owner-linux.log`; corrected runs are retained separately. No production workaround for that host difference is included.
- All 55 host payload hashes pass, and every one of the 49 packaged Kindle shell scripts exactly matches the current worktree. The package directory contains exactly four archive/checksum files and no disposable test APKs.
- The copied runtime archive is byte-identical to the initial candidate with 38 previously verified payloads, nine passed Java suites, 57 packaged DEX definitions and AAPT-confirmed 0.1/code 6. No Java/Android change occurred in OPT-062–064, so those results are reused explicitly rather than counted as new runs. Accepted ART, controls, repaired services, signed reader and AOT remain unchanged.

## Prepared artifacts

Package-only directory: ignored `android/private/kairos-owner-candidate-20261029/package/`. Its private parent `BUILD.json` records source identities, checksums and `deployed: false`. The earlier candidate remains preserved in its original directory.

| Artifact | Bytes | SHA-256 |
|---|---:|---|
| runtime-update.tgz, reused unchanged | 7,686,510 | `03f881ffe23c2d14290a710a83054e0b2862ac3b7a9965bdfe68b579f615add9` |
| reader-host-update.tgz | 133,805 | `9f3546792e20a843bfb636434df13cebf8b28b4fb6f68ca29424a38ac216c672` |
| Kairos.apk, unchanged within runtime | 37,536 | `26778cf3da2572cf65d0720e867318dd1b7f25dc7c3f7b6e4268d85acf3a381b` |

Against the initial offline host kit, the changed payloads are `android-reader-boot.sh`, `android-reader-common.sh`, `android-reader-power-common.sh`, `android-reader-session.sh`, `android-shell.sh` and `READER_SHA256SUMS`. Archive member sets and the 55-file manifest count are unchanged. The rejected OPT-060 OOM parser is absent; its original production implementation remains intact. OPT-061 changes only the local PNG tool and is not a device payload.

## Remaining device work

When the device is available, verify it is stopped and that the existing memory/headroom requirements hold before installing the full matching host kit and unchanged runtime. Run bounded virtual-only startup/cancel/recovery and owner/property-query checks before any physical review. Preserve the original power value, all failed attempts and the existing package rollback. Do not mix individual host scripts from different candidates.

The same 384 MiB minimum and 64 MiB native reserve remain. No global VM/swap, memory admission, refresh waveform, polling interval or app data changes are included. Actual steady-reading CPU/battery, startup/wake latency, native restoration from a stalled query and physical usability remain pending. This checkpoint schedules no foreground test and requires no owner action now.
