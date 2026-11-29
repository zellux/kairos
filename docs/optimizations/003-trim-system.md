# OPT-003: Remove unused Android system applications

- Type: runtime optimization
- Status: adopted
- Backfilled: 2026-10-27; use commits and session IDs for historical ordering.
- Related commits: `bf2a218`; retest `c9b120e`

## Change

Remove telephony, SMS, LatinIME, email, calendar, and other system applications unnecessary for this reading container, reducing installed content and background processes.

## Conditions and metrics

Kindle Colorsoft, Android 7.1.2, original signed WeRead e-ink 2.1.2 APK. Compare the system staging directory after installclean. Device retests deployed trimming, CheckJNI disabling, and speed AOT together at 384 MiB.

## Results

| Metric | Before | After |
|---|---:|---:|
| System staging size, historical MB units | 356 | 306 |
| Limit hits for the combined changes, phase counts | 7064–31671 | 1677; retest 4816 |
| Application first frame for the combined changes | No strictly matched baseline | Approximately 110 s; retest 108 s |

Combined retests had no OOM kill. MB retains the original directory-statistics convention and is not an exact byte measurement.

## Conclusion and limits

The disk-size reduction was verified. Memory-pressure results belong to the combination of trimming, CheckJNI, and AOT; trimming alone has no measured RSS or startup benefit.

## Reproduction and rollback

Rebuild and verify installation using `android/README.md`. Restore a matching system image through the installer while preserving data.img; do not reproduce this by manually deleting device system files.

## Evidence

[Performance history](../performance-bench.md), [working notes](../../notes.md), and the commits above. Raw logs and screenshots remain in the ignored `android/private/` directory; account information and book text are not committed.
