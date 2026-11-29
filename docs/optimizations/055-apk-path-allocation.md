# OPT-055: Avoid splitting every APK resource path

- Type: APK-inspection allocation work.
- Status: host allocation benchmark and Android build passed; device deployment pending.
- Date: 2026-10-29, America/Los_Angeles.
- Related commits: follows `a399529`; implementation and this record are committed together.

## Change

Native-ABI inspection previously called `String.split("/")` for every ZIP entry, including all images, layouts and other resources. The candidate first checks the `lib/` prefix and `.so` suffix, then checks the exact path depth with character indexes. Only a direct native-library path needs an ABI substring. Trailing empty path components preserve the previous split behavior. No ZIP entry is extracted or executed.

The scan still visits and counts the entire archive, including after discovering a supported library. The 100,000-entry bound, supported ABI set, Java-only acceptance, legacy ARM and universal APK handling remain unchanged. This change does not bypass Android's signature, package or installation checks.

## Conditions and measurements

`ApkCompatibilityBenchmark` runs on the existing Linux x86_64 Android build container's Java 8 HotSpot JVM with `-Xms128m -Xmx128m`. A generated ZIP contains 20,000 one-byte resource files and three native-library entries. The control is the prior split implementation, retained in the benchmark. Both variants run in the same process with six warm-up pairs and twelve measured pairs, alternating first position each pair. The archive and OS cache are warm; these are not first-read Kindle measurements.

ThreadMXBean reports Java bytes allocated by the calling thread during each complete scan, including ZipFile enumeration. This is cumulative allocation, not live heap, native ZIP allocations, RSS/PSS or whole-runtime peak memory.

| Metric | Previous split scan | Candidate indexed scan |
|---|---:|---:|
| Measured scans | 12 | 12 |
| Thread allocation, every scan | 12,866,728 bytes | 6,225,912 bytes |
| Host elapsed median | 4.842094 ms | 4.173097 ms |
| Host elapsed range | 4.576480–9.279438 ms | 3.980048–13.444507 ms |

The fixture's measured allocation decreases by 6,640,816 bytes (51.61%). Timing has substantial overlapping noise, including a slower candidate outlier, and is not a device speedup claim. All measured samples are retained in [055-apk-scan-host.tsv](data/055-apk-scan-host.tsv).

## Correctness and limits

The expanded archive tests pass ARMv7/legacy ARM/universal and Java-only acceptance, ARM64/x86 rejection, non-library resources ending in .so, nested library paths, irrelevant text files, trailing path separators and the 100,001-entry failure even when its first entry is a compatible library. Android 7 Kairos compilation passes in 16 seconds. Public versionName stays 0.1 and versionCode stays 6.

The Kindle is offline. Actual APK-inspection latency, Android ART allocation/GC behavior, device deployment and physical management ergonomics remain unmeasured. Archive enumeration and label/signature/package parsing still have costs; this optimization only removes needless path splitting in the ABI check.

## Reproduction and rollback

Compile `ApkCompatibility.java`, `ApkCompatibilityTest.java` and `ApkCompatibilityBenchmark.java` with the build container's JDK, run the test and benchmark with the heap flags above, then build Kairos. The benchmark requires the host HotSpot allocation counter and is not packaged in the Android application. Revert this commit and rebuild Kairos to restore the old scan; no data migration or signing change is involved.

Raw output remains in ignored `android/private/offline-optimization-20261029/apk-scan-build.log`.
