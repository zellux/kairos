# OPT-022: Release the completed Java probe after native wake handoff

- Type: runtime resource optimization
- Status: adopted
- Backfilled: 2026-10-27; use commits and session IDs for historical ordering.
- Related commits: `a7c9fd0`

## Change

Only after native KindleLaunchHold is confirmed, stop the boot-probe that has completed unlock/FUSE checks. Verify init reports stopped, native hold remains, and the virtual screen is Awake.

## Conditions and metrics

Kindle Colorsoft, Android 7.1.2, original signed WeRead e-ink 2.1.2 APK. 416 MiB, direct I/O, speed AOT, animations disabled. Displayed excludes boot and diagnostics; private composites checked the body. The control probe held an additional 45 s; native hold began around second 31, overlapping app loading by about 10 s. No system/application process is stopped by this change.

## Results

| Metric | Before stopping old probe | After |
|---|---:|---:|
| cache bytes | 182538240 | 182231040 |
| rss bytes | 106876928 | 102481920 |
| cache+rss difference | — | 4.484375 MiB lower |

lV38a4 content first frame was 41.395 s; inspect control was 41.560 s. Peak 417705984 bytes, limit hits 0, OOM 0. Body bytes matched; native-lock and Awake assertions passed.

## Conclusion and limits

Adopt timely release of completed diagnostic resources, with about 4.5 MiB measured reduction in cache+rss. Timings are essentially equal; do not claim a measured speedup.

## Reproduction and rollback

Default `ANDROID_TEST_STOP_BOOT_PROBE=1`; 0 restores overlapping behavior. Preserve boot-probe-handoff and before/after memory/power logs.

## Evidence

[Performance history](../performance-bench.md), [working notes](../../notes.md), and the commits above. Raw logs and screenshots remain in the ignored `android/private/` directory; account information and book text are not committed. `android/private/apk-cache/probe-stop-lV38a4/`.
