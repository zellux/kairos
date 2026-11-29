# OPT-018: Preserve and deduplicate per-turn logs

- Type: measurement optimization
- Status: adopted
- Backfilled: 2026-10-27; use commits and session IDs for historical ordering.
- Related commits: `aaad7cc`

## Change

Capture relevant logcat tags immediately after each natural frame and before diagnostic screenshots. Merge overlapping snapshots, deduplicate original lines, and sort in the analyzer.

## Conditions and metrics

Kindle Colorsoft, Android 7.1.2, original signed WeRead e-ink 2.1.2 APK. Android N chatty can truncate early SurfaceFlinger logs before session end; final logcat alone is not complete evidence.

## Results

Of 12 historically image-valid turns, only five retained complete frame timing: one damage and four swaprect. Full refresh and three other damage turns lacked complete timing. Regression checks verify overlapping snapshots do not double-count. A complete new three-policy benchmark using this fix is still pending.

## Conclusion and limits

Improve future evidence collection. Do not invent missing historical timing or treat passing analyzer tests as a refresh-policy speedup.

## Reproduction and rollback

Pass the session log, bench/*.logcat.txt, and reviewed IDs together. Preserve source files and output aggregate statistics.

## Evidence

[Performance history](../performance-bench.md), [working notes](../../notes.md), and the commits above. Raw logs and screenshots remain in the ignored `android/private/` directory; account information and book text are not committed.
