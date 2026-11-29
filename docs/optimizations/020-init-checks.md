# OPT-020: Startup-helper compatibility and delivery checks

- Type: measurement and delivery correction
- Status: adopted
- Backfilled: 2026-10-27; use commits and session IDs for historical ordering.
- Related commits: `70acad3`, `acaf6c6`

## Change

Fix the init service-name length; build matching Jar, root init, and install manifest. Ship verified early reclaim in incremental/full runtime defaults and add offline configuration checks.

## Conditions and metrics

Kindle Colorsoft, Android 7.1.2, original signed WeRead e-ink 2.1.2 APK. Android N init permits at most 16 characters in a service name. Incremental package about 5 MiB; manifest 35 files. Preserve logged-in data.img, original APK, and speed AOT.

## Results

The 19-character reader-launch-probe was rejected and could not run; reader-launch registered successfully. Two init-configuration tests passed. Installed defaults actually selected 416 MiB, DIO, and early reclaim: body first frame 61.306 s, no OOM, and native service/power/runtime-lock cleanup passed.

## Conclusion and limits

This fixes reliable delivery. The 61.306 s observation is the same OPT-019 validation sample, not another independently attributable speedup.

## Reproduction and rollback

Run test_init_config.py and verify installer PASS and manifest. Restore the matching runtime package from backup; do not update scripts without the required Jar/init.

## Evidence

[Performance history](../performance-bench.md), [working notes](../../notes.md), and the commits above. Raw logs and screenshots remain in the ignored `android/private/` directory; account information and book text are not committed. Same raw validation as OPT-019 default-KoOJdK.
