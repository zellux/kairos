# OPT-053: Resolve managed-app labels once per query

- Type: application-list resource work.
- Status: build and deterministic work-count checks passed; device deployment pending.
- Date: 2026-10-29, America/Los_Angeles.
- Related commits: implementation and this record are committed together after `2546bd2`.

## Change

The installed-app manager previously called `ApplicationInfo.loadLabel` for both operands of every sort comparison, then called it again to construct each row. Resource lookup was coupled to sorting. It also retained the complete `PackageInfo` list for item selection.

The query now resolves each manageable package's label exactly once and retains a lightweight `ManagedApp` snapshot containing only package, normalized label and version strings. The adapter displays that same snapshot and selects its package identity. Sorting compares cached labels; package names break equal-label ties deterministically. Each refresh still reads current package metadata. No persistent metadata cache, new thread, user-facing control or version bump is added.

## Conditions and metrics

The reproducible JVM fixture uses US collation, package-shaped ASCII labels, a shuffle seeded with 53 and the previous comparison/row-construction algorithm as its control. The metric is calls to the fixture's label resolver, not elapsed time, disk reads or Android resource-cache misses. Real `loadLabel` can use cached resources; eliminating a call does not prove an equal reduction in I/O.

| Apps | Previous resolver calls | Candidate resolver calls |
|---:|---:|---:|
| 0 | 0 | 0 |
| 1 | 1 | 1 |
| 16 | 108 | 16 |
| 128 | 1,600 | 128 |
| 256 | 3,712 | 256 |

## Results and limits

One deterministic work-count run passed all five fixture sizes. Package ordering and displayed selection identity match for distinct labels; duplicate labels now have an explicit package-name tie break. Missing versions remain unavailable and blank labels retain their package fallback. Android 7 Kairos compilation passed in 16 seconds. The runtime log now reports managed query count, label loads and elapsed milliseconds without app names.

The device's SSH connection timed out before testing. No device latency, RSS/PSS saving, physical screen result or deployment is claimed. Public versionName remains 0.1 and internal versionCode remains 6. The normal memory budget and host reserve are unchanged.

## Reproduction and rollback

Compile `ManagedApp`, `CatalogLabels`, `AppDetails` and `android/tests/ManagedAppTest.java` with the build environment's Java 8 JDK using `-source 1.7 -target 1.7`, then run `org.kairos.launcher.ManagedAppTest`. Build Kairos through the existing Kindle product. Revert this commit and rebuild Kairos to restore the earlier resource-loading sort; no app data migration is involved.

Raw build and check output is retained in ignored `android/private/offline-optimization-20261029/managed-app-build.log`.

## Row-description follow-up

Review after `3c2a866` found that the initial snapshot's `toString()` rebuilt the full row on every ArrayAdapter bind. The pre-OPT-053 string adapter already retained its row text, so this was a potential regression rather than an additional opportunity to claim a gain over that older baseline. Each immutable snapshot now constructs its description once and returns the identical String on subsequent binds; the separately retained version field is removed. The resource-load counts above remain unchanged.

The added identity contract verifies that repeated row rendering reuses the same description. All nine pure-Java suites pass, including metadata/order, APK/ABI/path, storage, catalog leases, worker lifecycle, pull-down gesture and startup progress. Android 7 Kairos recompilation passes in 16 seconds. Raw output is in `android/private/offline-optimization-20261029/final-java-build.log`. Device deployment and measured scrolling latency remain pending.
