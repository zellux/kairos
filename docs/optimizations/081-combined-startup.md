# OPT-081: Final same-artifact startup comparison

- Type: combined acceptance of the separately measured startup changes.
- Status: four measured virtual starts pass; new-path mean 30.645 → 22.63 s.
- Date: 2026-10-30, America/Los_Angeles.

Compare the complete old/new orchestration on the identical HOME-capable Kairos APK ce2c6f28, controls cc1af0a1, ART ae998600, services b9f3685f and probe a19e9e8a. The native installed-package query is already present in both configurations, so its separate OPT-074 query saving is not included in this difference. Fixed memory is 384 MiB with the unchanged 64 MiB host reserve. Every reading/graphics hint is explicitly 0.

The old path uses legacy boot/storage/settings/network probes, one-second property polling, Launcher2 preferred HOME and explicit Kairos launch. The new path uses capability-gated integrated controls bootstrap, 200-ms property polling, persisted Kairos HOME and verified reuse. Both retain drawn/resumed/OOM readiness checks and the existing native handover/progress protocol. PackageManager selection is verified, with twelve seconds for its deferred write between runs; actual resolved HOME and reuse evidence are checked during each run.

| Measured pair | Old request → app.ready | New request → app.ready | Saving |
|---|---:|---:|---:|
| First | 30.59 s | 22.62 s | 7.97 s |
| Second | 30.70 s | 22.64 s | 8.06 s |
| Mean (two per mode) | 30.645 s | 22.63 s | 8.015 s / 26.2% |

Post-boot means are 13.895 → 6.675 s. At the readiness snapshot, old runs reach 402,653,184 bytes with 2983/2843 limit hits; new runs peak at 375,185,408 / 382,611,456 bytes with zero limit hits. Snapshots precede preference updates/recovery; they are not whole-session final counters. OOM kills are zero throughout the captured checks. A new-path warmup at 23.28 s is excluded.

All starts complete expected network/readiness evidence, normal stopped recovery and original power value 0. No physical panel or touch is acquired by this cohort. This is request-to-software-app-ready on a warm-install same-device sequence, not a cold-install distribution, Library-tap timing or measured panel completion. Do not add earlier per-change mean differences to this direct combined result.

The final preferred HOME remains Kairos; Launcher2 and SystemUI remain installed. Public data: data/081-combined-startup-summary.tsv and data/081-combined-startup-phases.tsv. Private source cohort: /mnt/base-us/android/final-perf.Nxau3a/startup; completed numeric/log exports are under memory-trials-fixed-20261030/final-numeric/startup/. Individual implementation/compatibility/failure records remain OPT-074 through OPT-078.
