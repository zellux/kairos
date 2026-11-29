# OPT-066: Reuse the version-formatting Pattern

- Type: metadata-formatting allocation and CPU work.
- Status: host equivalence/concurrency/benchmark and Android build passed; device measurements pending.
- Date: 2026-10-29, America/Los_Angeles.
- Related commits: follows `037ead1`; implementation and this record are committed together.

## Change and platform evidence

The version formatter used `String.replaceAll` with the same whitespace/control-character expression for every non-null version. The actual Android 7 build source confirms that String.replaceAll calls Pattern.compile, that compile creates a new Pattern, and that its constructor calls the native ICU compilation path and registers its allocation. This cost was not already removed by a cache at that call site.

The formatter now retains one compiled Pattern per loaded AppDetails class and obtains a fresh Matcher for each call. It preserves the exact expression, replacement, String snapshot, trimming and 40-code-point limit. There is no shared mutable Matcher. The actual build's Pattern.matcher also constructs a new Matcher. No UI text, thread, permission, public version or framework library changes.

This trades one retained Pattern for repeated temporary compiled Patterns. Class initialization/first-use cost and the retained native size are not measured. Null-only use can still initialize this class field; no claim is made that every possible first-use workload is faster.

## Correctness and conditions

The formatter/clock contract passes the original boundaries plus 257 differential inputs against the original algorithm, including whitespace/control characters, Unicode spacing, supplementary and isolated surrogate units, empty/null values and mutable CharSequence snapshots. Four workers complete 4,000 concurrent formatting checks against their expected strings with bounded Future waits. This is a host concurrency check; Android UI/native-ICU execution remains unmeasured.

The benchmark uses the existing Linux Java 8 build container with `-Xms128m -Xmx128m`. Eight short generated version inputs include plain, spaced, control-containing, empty and null values. Each measured batch performs 8,000 normalizations; 7,000 are non-null. Control is the original version algorithm at `037ead1`. Both variants execute in one JVM, alternately first in each of twelve measured pairs. ThreadMXBean measures current-thread allocated bytes and CPU nanoseconds. Results are consumed through a volatile checksum.

An initial run with six warm-up pairs retained a visible CPU warm-up trend. A second JVM uses sixty warm-up pairs. Both complete datasets remain; the first is not discarded or pooled with the second as independent startups.

## Results

| Cohort, twelve batches per mode | Control CPU median / range, ns | Candidate CPU median / range, ns |
|---|---:|---:|
| Initial, 6 warm-up pairs | 1,296,378 / 1,242,630–2,081,737 | 562,177 / 510,954–1,404,644 |
| Repeat, 60 warm-up pairs | 1,275,436 / 1,199,820–1,358,774 | 585,373.5 / 537,231–1,148,875 |

Every measured batch in both cohorts allocates 7,784,000 control bytes versus 2,128,000 candidate bytes: a 5,656,000-byte (72.66%) reduction in cumulative host Java allocation for this workload. This is not live heap, RSS/PSS, native ICU allocation, Android GC or whole-app memory. The candidate's one-time retained Pattern initialization is outside these repeated-batch measurements. CPU ranges and outliers remain visible; no cold-start or real-device speedup is inferred.

All samples are in [066-version-format-initial-host.tsv](data/066-version-format-initial-host.tsv) and [066-version-format-warm-host.tsv](data/066-version-format-warm-host.tsv). All nine existing Java suites pass together against this source. Android 7 Kairos compilation passes in 16 seconds. The public version remains 0.1 with internal code 6. The change is not deployed.

## Reproduction and rollback

Compile AppDetails, AppDetailsTest and VersionFormatBenchmark in the existing JDK environment. Run `org.kairos.launcher.AppDetailsTest`, then `org.kairos.launcher.VersionFormatBenchmark 6` and `60` in separate JVMs with the heap flags above. Build Kairos through the existing product. No disposable benchmark/test code is packaged in the APK.

Raw logs are in ignored `android/private/manager-lifecycle-20261029/version-format-build.log`, `version-format-warm.log` and `version-all-contracts.log`. The platform-source evidence is retained in `android-version-pattern-source.log` from `libcore/ojluni/src/main/java/java/lang/String.java` and `java/util/regex/Pattern.java`. Revert this commit and rebuild Kairos to restore per-call compilation; no data or signing migration is involved. Real list/details latency and native/Java heap behavior still require device measurements.

## Preserved implementation artifact

Implementation `30fa477` produced the 37,914-byte APK, SHA-256 `b89221e62654bed9cd69ac76e7f3617faa0595269c532d9cf767204c8c5e1097`, retained privately as `android/private/manager-lifecycle-20261029/Kairos-pattern.apk`. It has 57 packaged definitions and remains undeployed. The [later combined candidate](manager-checkpoint-20261029.md) has its own APK identity; do not attribute that later payload to this isolated record.
