# OPT-010: A single native wake-lock process

- Type: runtime optimization
- Status: adopted
- Backfilled: 2026-10-27; use commits and session IDs for historical ordering.
- Related commits: `1d07ed8`; later handoff `a7c9fd0`

## Change

Replace repeated Java/FUSE wake probes with one native PowerManager Binder holder. It is bounded to 600 s and releases on exit or process death.

## Conditions and metrics

Kindle Colorsoft, Android 7.1.2, original signed WeRead e-ink 2.1.2 APK. The lock holds the Android virtual display, without replacing host power management. In the early 416 MiB trial, dumpsys power confirmed KindleLaunchHold.

## Results

Native-holder trial yBrtbN still had no first frame within 180 s: peak 402554880 bytes, limit hits 0, OOM 0. No paired old/new wake-tool residency measurement was available then.

## Conclusion and limits

Wake-lock correctness and the structural reduction in repeated Java VM startup were established; this alone did not solve startup. See OPT-022 for overlapping release of the old completed probe.

## Reproduction and rollback

Check `sys.kindle.native_awake=held` and dumpsys power. On bounded exit, verify the original host preventScreenSaver value is restored and no unbounded wake lock remains.

## Evidence

[Performance history](../performance-bench.md), [working notes](../../notes.md), and the commits above. Raw logs and screenshots remain in the ignored `android/private/` directory; account information and book text are not committed.
