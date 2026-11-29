# OPT-019: Reclaim Android Launcher before the application first frame

- Type: runtime optimization
- Status: adopted and packaged by default
- Backfilled: 2026-10-27; use commits and session IDs for historical ordering.
- Related commits: `0e62548`, `70acad3`, `acaf6c6`; summary `5a2e7fa`

## Change

A system-UID reader-launch helper requests application startup. Once WeRead owns the foreground task, AMS killApplication reclaims guest Launcher activities/processes and verifies its stopped flag is unchanged. This runs only during headless startup.

## Conditions and metrics

Kindle Colorsoft, Android 7.1.2, original signed WeRead e-ink 2.1.2 APK. 416 MiB, direct I/O, speed AOT, animations disabled. Displayed excludes Android boot and diagnostics. All four reader P6 images were byte-identical. Exclude LauncherActivity placeholders. The native Kindle home was never paused or reclaimed.

## Results

| Session / configuration | Displayed s | Startup major-fault delta | First-frame cache+rss MiB | Limit hits |
|---|---:|---:|---:|---:|
| bXjPTu / late | 119.208 | 93610 | 395.1 | 0 |
| ZCWcC1 / early | 43.453 | 31220 | 365.1 | 139, already present before app; no further increase |
| 6lR82K / early repeat | 48.858 | 38862 | 367.2 | 0 |
| KoOJdK / installed auto default | 61.306 | 45019 | 371.9 | 0 |

All four had OOM=0. On the first early request, cache+rss changed from 304.0 to 246.5 MiB, rounded; Launcher exited while installed=true, stopped=false, enabled=0, and worked on the next boot. The default validation peak was 410763264 bytes.

The first deployment used reader-launch-probe, exceeding Android N init's 16-character limit: the service did not register and the app never launched. Exclude that failure from timing. Rename to reader-launch and add length, uniqueness, and ctl.start-target checks.

## Conclusion and limits

Same-body comparisons support early reclaim, with much lower startup wait and faults in this cohort. Few samples and differing cache/background conditions do not establish a fixed percentage. These are not Kindle-icon-to-reader total times.

## Reproduction and rollback

Use `ANDROID_TEST_LAUNCHER_RECLAIM=early|late|auto`; auto chooses early only with the matching Jar. Roll back to late. Keep image, scripts, and Jar matched, validate installation, and preserve backups.

## Evidence

[Performance history](../performance-bench.md), [working notes](../../notes.md), and the commits above. Raw logs and screenshots remain in the ignored `android/private/` directory; account information and book text are not committed. `android/private/early-launch/late-bXjPTu`, `early-ZCWcC1`, `early-6lR82K`, `default-KoOJdK/`: phase memory, launch events, and screenshots.
