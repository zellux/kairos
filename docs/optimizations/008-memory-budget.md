# OPT-008: Memory budgets with host headroom

- Type: runtime optimization
- Status: auto policy adopted
- Backfilled: 2026-10-27; use commits and session IDs for historical ordering.
- Related commits: `6263557`; default `c20f4fc`

## Change

For full boot, auto selects 320/384/416 MiB with a 64 MiB host reserve. 448 MiB is explicit-only. The memory+swap limit is budget+64 MiB; host-global VM/swap settings are unchanged.

## Conditions and metrics

Kindle Colorsoft, Android 7.1.2, original signed WeRead e-ink 2.1.2 APK. A budget is a cgroup ceiling, not measured residency. 448 MiB requires at least 512 MiB host availability. Budget labels alone cannot explain performance across different runs.

## Results

| Early 416 MiB trial | First frame | Peak bytes | Limit hits / OOM |
|---|---|---:|---|
| AONe5w | Absent within the bound | 405315584 | 0 / 0 |
| yBrtbN, native wake lock | Absent within 180 s | 402554880 | 0 / 0 |

In yBrtbN the main thread was observed at filemap_fault and cumulative application reads exceeded 3.3 GB. Later successful runs also included direct I/O and launcher reclaim; there is no isolated paired 384/416 experiment.

## Conclusion and limits

A larger budget alone did not solve cold startup. Retain auto with the host reserve; do not enable automatic 448 MiB or global memory tuning.

## Reproduction and rollback

Fix the budget with `ANDROID_TEST_MEMORY_MB`. Preserve memory-budget.txt, host metrics, and cgroup counters. Reject insufficient headroom; use explicit 320/384 for rollback.

## Evidence

[Performance history](../performance-bench.md), [working notes](../../notes.md), and the commits above. Raw logs and screenshots remain in the ignored `android/private/` directory; account information and book text are not committed.
