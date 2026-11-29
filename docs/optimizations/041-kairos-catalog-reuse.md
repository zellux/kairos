# OPT-041: Event-driven catalog and row reuse

- Type: launcher performance and allocations.
- Status: adopted; real package events, cache reuse, row recycling and background trim verified on the virtual display.
- Date: 2026-10-29, America/Los_Angeles.
- Related commits: `67d4452` baseline instrumentation; catalog/list optimization is in the accompanying commit.

## Change

The original launcher queries PackageManager, loads/sorts every label, creates a worker thread and replaces every app row/separator on every resume. The candidate retains a valid immutable snapshot, reuses unchanged rows and serializes refreshes. Package add/remove/replace/change, external-availability, suspension and locale broadcasts invalidate the snapshot. An event arriving during a query makes that result stale and schedules at most one fresh query when the home is active. Pausing or opening an app does not itself invalidate the catalog. Background query results may be retained without rebuilding hidden views.

ListView replaces the eager ScrollView/LinearLayout. Only visible rows and its normal recycle pool are instantiated, and native dividers replace separate separator Views. Unchanged labels skip setText/layout work; catalog updates preserve the first visible component/offset where possible. Labels are bounded to 128 Unicode code points without splitting supplementary characters. No third-party UI library, permanent executor thread or decoded app-icon cache is added.

Normal UI-hidden notifications preserve the fast-return snapshot. A background-or-worse trim while paused releases snapshot references and detaches the adapter/recycle pool; the next visible home reloads safely. A visible home is not blanked during a trim. Installed-app correctness after real PackageManager operations still requires device integration checks.

## Conditions and metrics

The baseline adds one anonymous KAIROS_CATALOG_BOUND log per completed refresh, recording query_ms, bind_ms, count and rows_created. The candidate separates query tokens/acceptance, synchronous snapshot binding, cumulative actual row creation, valid-cache reuse and trim markers. ListView binding can continue during later layout, so baseline and candidate bind_ms are not directly equivalent rendering metrics. None of these markers is frame completion. They contain no app labels, components or user content. Real private composites must separately verify the list and selected app.

Use the same Android 7 guest, 384 MiB budget and original WeRead/AOT for comparisons. Record resume/query/binding counts and process PSS separately from whole-cgroup peaks. PackageManager cache temperature and background workload must be identified; no speedup is inferred from compilation.

## Results

| Version | Samples n | Result |
|---|---:|---|
| Instrumentation build | 1 | Android 7 Kairos target passed in 20 s; packaged DEX gate passed, 11 classes |
| Device baseline | 0 | Pending |
| Catalog/row reuse build | 1 | Android 7 target passed in 20 s |
| Query-state/label contracts | 1 suite | Concurrent-query exclusion, event races, cache hits, retry tokens, destroy and bounded supplementary-Unicode labels pass |
| Real PackageManager/row reuse | 0 | Pending device availability |

## Conclusion and limits

The candidate and its concurrency/label contracts are verified at build/JVM level. Device counts, app-list correctness, row recycling and real memory effects remain unmeasured. Later results must distinguish skipped work from actual display latency and verify PackageManager event routing rather than relying only on the state-machine test.

## Reproduction and rollback

Build Kairos, verify its packaged Activity definition, install the stopped-runtime kit, and run bounded headless app/list round trips. Save Kairos logs and private composites, then restore the native power state through normal session exit. Runtime and host source commits identify each cohort. No physical screen or touch acquisition is required.

## Evidence

Private logs/images and baseline artifacts are stored only under ignored android/private/. Anonymous measurements will be appended after complete trials.

## Device results, 2026-10-29

All cohorts used the same 384 MiB guest, signed WeRead installation and accepted ART/AOT. The old-layout baseline is instrumented `67d4452`, APK SHA-256 `ccba50290ca35f47db2bf7b71891d4eb6e03164dd7c0008e99b1cf658f8d90fe`, session `X0cUBQ`. The branded/recycled-list control uses `bfc3ddd` + `c30a133`, APK `016a69b6ba2917ea77bc171f35cd08db0e39fc85f5bd2fc2723658f1691df758`, session `Bya0w2`. The format-only follow-up `GkErOd` reproduces the cache result; see OPT-043 for its identities and separate graphics measurements.

| Work | Old baseline, one boot | Reused catalog, one boot |
|---|---:|---:|
| Initial query | 127 ms | 160 ms |
| Queries on three Settings/home returns | 3 (31 / 3 / 6 ms) | 0 |
| New app rows on those three returns | 3 | 0 |
| Initial row count | 1 | 1 |
| Synchronous cached binding on three returns | Not equivalent to old eager binding | 1 / 0 / 0 ms; notify=0 each time |

The anonymous per-resume counters are retained in [041-kairos-resume-work.tsv](data/041-kairos-resume-work.tsv). Here -1 means a reused snapshot with no query; rows_created is per-binding in the old baseline, while rows_created_total is cumulative actual ListView allocation in the candidate. The initial bind counter can be zero before ListView layout creates its first row.

This removes repeated work; it is not a cold-start or physical-display latency result. The initial query did not improve, the home layouts differ and ListView creates rows during layout rather than synchronous binding. The RGB565 follow-up also made zero extra queries/rows on three returns, with 0 / 0 / 0 ms synchronous binding. Both retained the same launcher PID within their respective boots. A broad startup speedup is not claimed.

### Actual PackageManager and recycling integration

A separate bounded virtual-only trial, output `catalog-test.RYoHwM`, installed a permission-free disposable APK with 14 launch aliases, alongside the existing WeRead row. Its build SHA-256 was `ed3fa3f7d4c33fe5c32eb0accd155dc080abf67a62b80efd629094ba28ef5002`.

| Operation | Observed result |
|---|---|
| Install | Catalog 1 → 15; query 11 ms |
| Update identical package | Two replacement-event queries, 6 / 5 ms; both notify=0, no new rows |
| Disable Fixture01 / enable Fixture01 | Catalog 15 → 14 → 15; 5 / 5 ms queries |
| Scroll two gestures | Total rows created 9 for 15 entries, including the original WeRead-only row; long label wraps to two lines with ellipsis |
| Tap privately reviewed recycled Fixture12 row | Activity and rendered body both identify Fixture12; native submission 3.948 ms, not launch completion |
| Return from fixture | Cached catalog reused, queries=6, rows_created_total=9, notify=0 |
| Background MODERATE trim | Actual level=60 callback releases snapshot/adapter; next resume queries in 6 ms and recreates visible rows |
| Uninstall fixture | Catalog 15 → 1, query 3 ms; final rendered list contains WeRead; fixture absent |

The foreground COMPLETE trim request was declined by ActivityManager with its generic unknown-process/level message; its unchanged image does not prove delivery of a foreground callback. The source guard preserves visible rows, while the actual paused-home release/reload is device verified. Replacement broadcasts may cause more than one small query after an update; their unchanged snapshots skip row/layout notifications. The test does not claim all package/locale/suspension combinations have been exercised.

The test ended normally with no owned session locks, zero OOM kills, failcnt 0 and cgroup peak 402,112,512 bytes. That peak belongs to a different boot/workload and is not an isolated memory saving. The initial preflight attempt `pLCzY3` stopped safely because Android's pm path returns nonzero for an absent package; the driver now uses a package-list absence check. No fixture was installed in that failed attempt. The fixture was removed in the successful run and is never staged into product images.

Reproduce with `android/tests/build-kairos-fixture.sh`, build `kindle_tap_test`, copy both artifacts under the runtime root, then run `android-catalog-test.sh --headless FIXTURE_APK NATIVE_INPUT`. The driver uses an isolated reader-state root, a 900-second independent expiry, cgroup-budgeted helpers, and strict virtual/no-host-input checks. It pauses for at most 180 seconds at selection.ready so the operator can inspect the private scrolled image and supply selection.coords as X Y FixtureNN. Guard tests reject physical-mode tap and out-of-bounds swipe; the native DOWN/MOVE timing parcel round-trip passed. This exercises virtual app input; physical top-edge gesture acceptance remains deferred.

Raw logs and images are under ignored `android/private/kairos-ui-20261029/{baseline,rgb8888,rgb565,catalog}/`. Only anonymous counters and results are committed. Adoption covers catalog reuse, row recycling and safe background trim; user-facing APK installation remains a separate unimplemented feature.

## Heavy-reader return limit

The final packaged navigation trial `ui-profile-final-navigation.WBPaqW` opened the actual WeRead reader, continued reading and returned through the root menu. Android delivered a level=80 trim to the hidden launcher and later reclaimed its process (PID 731 → 1115). Returning correctly created a new launcher, queried in 518 ms and rendered one row. Its initial query had been 71 ms. The same guest instance remained running. This demonstrates the intended low-memory fallback, not a valid-cache hit: row/catalog reuse only saves work while the Activity/process and snapshot survive. Kairos does not pin a launcher process or reserve extra memory to preserve that optimization. Physical app-switch latency remains unmeasured.
