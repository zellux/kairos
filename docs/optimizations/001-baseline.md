# OPT-001: Memory-thrashing baseline and invalid samples

- Type: baseline
- Status: historical baseline
- Backfilled: 2026-10-27; use commits and session IDs for historical ordering.
- Related commits: `f75f1cc`, `c9b120e`

## Change

Establish separate application, software-composition, refresh-wait, and memory-pressure baselines. Preserve failure reasons so invalid taps cannot later appear to be speedups.

## Conditions and metrics

Kindle Colorsoft, Android 7.1.2, original signed WeRead e-ink 2.1.2 APK. Early 384 MiB budget, CheckJNI enabled, before the later speed AOT artifact. Foreground sessions were time-limited and the owner was present. No body-page-turn comparison passed review in this cohort.

## Results

| Observation | Result |
|---|---|
| Software composition / full-frame comparison and copy | Approximately 93–160 / 15–22 ms per frame |
| Frame after input | Up to 15 s; an older tool once separated DOWN and UP by 23 s |
| CPU during ANR | 54% kernel, 28% iowait |
| Application major faults reported by ANR | 3666 |
| Failed injections | 9 |
| Another wrong-screen transition | 50.8 s; not a body page turn |

DBDataService ANR, missing input windows, and a return to Launcher occurred. The subsequent swaprect cohort was invalid. Historical phase limit-hit counts of 7064–31671 were quoted in later notes; they cannot be mixed with arbitrary whole-session cumulative totals.

## Conclusion and limits

The application/memory path dominated the observed waiting. Frame logs describe component costs, but there is no valid input-to-body-refresh sample and no refresh-policy speed ranking.

## Reproduction and rollback

Retest using the current screenshot-review protocol and per-turn logging. Do not redeploy the old system merely to reproduce this historical baseline.

## Evidence

[Performance history](../performance-bench.md), [working notes](../../notes.md), and the commits above. Raw logs and screenshots remain in the ignored `android/private/` directory; account information and book text are not committed. Private baseline directory: `android/private/bench-20261027-1227/`.
