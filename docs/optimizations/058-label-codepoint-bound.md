# OPT-058: Skip full code-point counts for oversized labels

- Type: worst-case metadata CPU work.
- Status: Unicode equivalence checks, host CPU comparison and Android build passed; deployment pending.
- Date: 2026-10-29, America/Los_Angeles.
- Related commits: follows `fcff681`; implementation and this record are committed together.

## Change

Application labels are retained at at most 128 code points. The old normalizer nevertheless counted code points across the entire trimmed label before truncating it. A Java code point uses at most two UTF-16 units, so a label longer than 256 units necessarily exceeds that limit. The normalizer now takes the existing truncation path immediately for that case; shorter labels still use the exact code-point count.

The same first 127 code points plus an ellipsis are retained for every oversized label. Trimming, fallback, supplementary characters and isolated surrogate handling remain unchanged. This bounds the code-point-count phase, not resource loading, CharSequence conversion or scanning arbitrarily long leading/trailing whitespace.

## Conditions and measurements

The existing Java 8 Linux build container runs a pure-function benchmark with `-Xms128m -Xmx128m`. A deliberately pathological label repeats an ASCII/supplementary-character pair 50,000 times: 100,000 code points in 150,000 UTF-16 units, with no outer whitespace. The control is the original full-count function. Five warm-up pairs precede twelve measured pairs, alternating order. Each measurement performs 100 normalizations and uses ThreadMXBean current-thread CPU nanoseconds. A volatile checksum consumes the results.

| Metric for 100 normalizations | Full-count control | Candidate |
|---|---:|---:|
| Measured samples | 12 | 12 |
| CPU median | 5,538,252 ns | 82,853.5 ns |
| CPU range | 5,527,891–5,670,014 ns | 76,022–115,044 ns |

Both return identical label text. All samples remain in [058-label-bound-host.tsv](data/058-label-bound-host.tsv). These are host results for an extreme generated string, not an Android APK acceptance result, a normal-label speedup or whole-device startup timing.

## Correctness and limits

Catalog contracts pass unchanged cache/invalidation/lifecycle checks plus exact old/new normalization equivalence for 1/127/128/129/256/100,000 repetitions of ASCII, supplementary and isolated-surrogate units. This covers labels that fit in 256 units yet have exactly 128 supplementary code points. Android 7 Kairos compilation passes in 16 seconds. VersionName remains 0.1 and versionCode remains 6.

Ordinary short application names take the same path plus a constant-time length comparison. No measurable ordinary-list gain or device deployment is claimed; the Kindle remains offline. Memory budgets, reading behavior and physical display policy are unchanged.

## Reproduction and rollback

Compile `CatalogState`, `CatalogLabels`, `CatalogStateTest` and `CatalogLabelBenchmark` with the build container's JDK. Run the contract test, then run `org.kairos.launcher.CatalogLabelBenchmark` with the heap flags above. Revert this commit and rebuild Kairos to restore the full-count path. No app-data migration is involved.

Raw output is in ignored `android/private/offline-optimization-20261029/label-bound-build.log`.
