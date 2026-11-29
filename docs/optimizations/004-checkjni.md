# OPT-004: Disable CheckJNI in the eng build

- Type: runtime optimization
- Status: adopted
- Backfilled: 2026-10-27; use commits and session IDs for historical ordering.
- Related commits: `2aca43b`; retest `c9b120e`

## Change

Explicitly set `dalvik.vm.checkjni=false`. Switching only to userdebug is insufficient to disable Android N default checks.

## Conditions and metrics

Kindle Colorsoft, Android 7.1.2, original signed WeRead e-ink 2.1.2 APK. 384 MiB; deployed together with system trimming and speed AOT. See OPT-003 and OPT-005.

## Results

Device logs confirmed `CheckJNI is OFF`. Combined limit hits fell to 1677 / 4816, application first frames were approximately 110 / 108 s, and OOM kills were 0. There was no isolated CheckJNI on/off A/B.

## Conclusion and limits

The setting took effect and remains disabled. Do not attribute the same combined memory result to three independent improvements; no isolated millisecond saving was measured.

## Reproduction and rollback

Verify OFF in actual runtime logs. Re-enable checks in a separate debugging build when needed, then revalidate performance.

## Evidence

[Performance history](../performance-bench.md), [working notes](../../notes.md), and the commits above. Raw logs and screenshots remain in the ignored `android/private/` directory; account information and book text are not committed.
