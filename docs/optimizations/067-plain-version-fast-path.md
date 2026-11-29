# OPT-067: Avoid regex work for already-normalized short ASCII versions

- Type: common-case metadata formatting allocation/CPU.
- Status: host differential/concurrency/benchmark, all ten Java suites and Android build passed; deployment pending.
- Date: 2026-10-29, America/Los_Angeles.
- Related commits: follows `30fa477`; implementation and this record are committed together.

## Change and exact scope

Many version names already contain only printable, non-space ASCII and fit the existing 40-code-point display limit. Such text needs neither replacement, trimming nor code-point truncation. After preserving the existing CharSequence-to-String snapshot, a bounded check now returns that text directly when its length is at most 40 and every character is in `!` through `~`. Empty and null values retain their existing results.

Whitespace, control characters, non-ASCII, surrogate units and longer text retain the same regex/replacement/trim/Unicode-bound path. This restricted fast path does not guess how Android ICU classifies Unicode whitespace or controls. The retained Pattern moves to a static nested holder so the formatter does not compile its own fallback Pattern until that path is needed. Each fallback still creates its own Matcher; there is no shared mutable matching state.

The fallback holder adds one APK class. The built APK contains 58 definitions, and an explicit type/definition inspection confirms all 58 referenced types in Kairos's own namespace are defined, including the new holder. This is delivery evidence, not a startup-time result. First-use/class-loading and Android native allocation remain unmeasured.

## Conditions and controls

The host benchmark compares against OPT-066's already-cached Pattern algorithm at `30fa477`, not the earlier per-call Pattern compiler. The Linux Java 8 JVM uses `-Xms128m -Xmx128m`, sixty warm-up pairs and twelve measured alternating-order pairs per workload. Each workload runs in its own JVM and performs 8,000 normalizations per batch. ThreadMXBean measures calling-thread CPU and cumulative Java allocation; a volatile checksum consumes results.

The ASCII workload has plain short versions, an exact 40-character version, empty and null values. The mixed workload retains OPT-066's spaced/control-containing/plain/empty/null inputs. Both algorithms are checked for equal text before measuring. The benchmark's control Pattern is initialized outside the measurement; it therefore does not measure pure-candidate cold initialization or the fallback holder's retained footprint.

## Results

| Workload, n=12 batches per mode | Control allocated bytes, median / range | Candidate allocated bytes, median / range |
|---|---:|---:|
| ASCII | 784,000 / 784,000–1,180,992 | 0 / 0–0 |
| Mixed | 2,128,000 / 2,128,000–2,128,000 | 1,424,000 / 1,424,000–1,424,000 |

The first ASCII control sample allocates more than later samples; it remains in the data. Zero observed candidate allocation refers only to these warmed immutable-String batches. Mutable CharSequence snapshots, class initialization, native allocations, live heap and RSS/PSS are outside that result.

| Workload | Control CPU median / range, ns | Candidate CPU median / range, ns |
|---|---:|---:|
| ASCII | 296,171 / 229,985–554,308 | 104,319.5 / 84,069–145,950 |
| Mixed | 633,169 / 520,687–1,196,288 | 435,224.5 / 369,781–888,444 |

All 48 samples remain in [067-version-ascii-host.tsv](data/067-version-ascii-host.tsv). These figures do not establish cold Android startup, list/reader latency or battery improvement. Do not pool these controls with OPT-066's separate JVM benchmark or sum their percentages. All-fallback inputs still pay the original normalization work plus the small eligibility check.

## Correctness and build

Visible formatting checks now cover 355 inputs, including every printable ASCII character, lengths 1/39/40/41, Unicode/control/surrogate cases and mutable snapshots. The existing four-worker 4,000-call differential check passes. A fresh-JVM first-fallback test races four workers for another 4,000 calls and preserves each expected string. All ten Java suites pass together. Android 7 Kairos compilation passes in 27 seconds; public version remains 0.1 and internal code 6.

The preserved APK is 38,092 bytes, SHA-256 `00edc116f97efd938736b5e74739461635c86162b7e37670153c3e3a0ab6de8f`, under ignored `android/private/manager-lifecycle-20261029/Kairos-ascii.apk`. It is not deployed. No framework, host lifecycle, reader APK, AOT, data, permission or UI-text change is included.

## Reproduction and rollback

At this implementation checkpoint, compile AppDetails, AppDetailsTest, VersionFirstUseTest and VersionAsciiBenchmark. Run both tests in separate JVMs, then run `org.kairos.launcher.VersionAsciiBenchmark ascii` and `mixed` separately with the heap flags above. Use the matching implementation commit when reproducing historical results; later candidate changes must not be attributed to this cohort.

Raw output remains in ignored `android/private/manager-lifecycle-20261029/version-ascii-build.log` and `ascii-all-contracts.log`. Revert this commit and rebuild the APK to restore OPT-066's regex path for all non-null input. Future device checks must distinguish source-level avoided Matcher construction from actual Android allocation/GC and application timing.
