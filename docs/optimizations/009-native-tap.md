# OPT-009: Native asynchronous input reduces measurement overhead

- Type: measurement optimization
- Status: adopted
- Backfilled: 2026-10-27; use commits and session IDs for historical ordering.
- Related commits: `11c2347`

## Change

Replace per-tap Java input startup with Android N IInputManager Binder MotionEvent in kindle_tap_test. Submit DOWN/UP asynchronously and record submission time.

## Conditions and metrics

Kindle Colorsoft, Android 7.1.2, original signed WeRead e-ink 2.1.2 APK. The original command requires the container marker, root, physical display enabled, and headless disabled. It never writes the physical touch device. Serialization and device tests passed.

## Results

The older Java tool once separated DOWN and UP by 23 s. Valid native submissions measured 5.417 ms and, in a separately verified full-refresh case, 2.177 ms. Different scenarios do not form a matched distribution.

## Conclusion and limits

Tool overhead is lower. Return means request submission, not application response or page completion; the application can still ANR or lose events.

## Reproduction and rollback

Run `--self-test`, sample in a bounded foreground session, and review screenshots. Preserve DOWN time and submission result. Use the old input tool separately when debugging, without mixing timing definitions.

## Evidence

[Performance history](../performance-bench.md), [working notes](../../notes.md), and the commits above. Raw logs and screenshots remain in the ignored `android/private/` directory; account information and book text are not committed.
