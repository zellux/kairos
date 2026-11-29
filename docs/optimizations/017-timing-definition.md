# OPT-017: Correct asynchronous refresh timing

- Type: measurement correction
- Status: adopted
- Backfilled: 2026-10-27; use commits and session IDs for historical ordering.
- Related commits: `8e26ef1`

## Change

The analyzer separates driver submit_ms, HAL post_return_ms, and wait_ioctl_ms, removing in-post panel waiting for submission comparisons.

## Conditions and metrics

Kindle Colorsoft, Android 7.1.2, original signed WeRead e-ink 2.1.2 APK. Full refresh waits synchronously inside post; damage returns asynchronously after submission. Their return times have different meanings. Physical panel-completion time has not been measured independently.

## Results

`submit_ms = time from DOWN to post return - wait_ioctl_ms`. One historical full refresh returned after about 1620 ms, including 329.9 ms ioctl wait. Do not directly compare that return time with 366 ms damage submission to calculate a speedup. Analyzer regression checks cover this definition.

## Conclusion and limits

Prevent early asynchronous return from being mistaken for a readable completed page. This improves comparability, without creating performance samples or panel-latency measurements.

## Reproduction and rollback

Reanalyze reviewed samples using current refresh-latency.py, retaining all three timing definitions and n. Do not use the biased old calculation for new conclusions.

## Evidence

[Performance history](../performance-bench.md), [working notes](../../notes.md), and the commits above. Raw logs and screenshots remain in the ignored `android/private/` directory; account information and book text are not committed.
