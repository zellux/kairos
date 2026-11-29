# OPT-015: Review every body turn and tap position

- Type: measurement correction
- Status: adopted
- Backfilled: 2026-10-27; use commits and session IDs for historical ordering.
- Related commits: `11c2347`, `9c71795`

## Change

Check the reader Activity, before/after screenshots, and page numbers for every sample. Default to PENDING_REVIEW; only explicitly reviewed IDs enter statistics. Move taps to the blank outside margins.

## Conditions and metrics

Kindle Colorsoft, Android 7.1.2, original signed WeRead e-ink 2.1.2 APK. The device is 1272 by 1696. Historical x coordinates 1100/170 hit paragraph comments; use right x=1250, left x=20, y=850, still reviewing each sample.

## Results

Exclude wrong targets, missing touch windows, static Launcher, and black-screen samples. After correction, 12 body turns alternated 9/664 and 10/664, all 24 screenshots were correct, and same-page body pixels matched.

## Conclusion and limits

This corrects validity, not application speed. A layout change previously moved total pages from 602 to 664; do not blindly compare page numbers across layouts.

## Reproduction and rollback

Produce manifest.tsv and reviewed.txt under the performance protocol, then pass `--verified-samples` to the analyzer. Never lower the review threshold to produce a number.

## Evidence

[Performance history](../performance-bench.md), [working notes](../../notes.md), and the commits above. Raw logs and screenshots remain in the ignored `android/private/` directory; account information and book text are not committed. Private evidence: `android/private/refresh-three-policies/`.
