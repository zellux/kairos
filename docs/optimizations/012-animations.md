# OPT-012: Disable system transition animations

- Type: runtime optimization
- Status: adopted
- Backfilled: 2026-10-27; use commits and session IDs for historical ordering.
- Related commits: `3c9bd28`

## Change

android-eink-settings.sh sets window/transition/animator global scales to 0 and reads them back, reducing intermediate software frames without changing resolution.

## Conditions and metrics

Kindle Colorsoft, Android 7.1.2, original signed WeRead e-ink 2.1.2 APK. 416 MiB, direct I/O, speed AOT. Application-specific animations need not obey global settings.

## Results

All three settings were verified as 0; the following content-window first frame was 64.252 s. Manual UI trimming followed, and a later run was 118.620 s. No isolated animation on/off A/B exists. Later phase timing found 3.73 s per settings stage (OPT-023).

## Conclusion and limits

Keep unnecessary transitions disabled as a reading configuration. Existing data does not establish a standalone cold-start benefit. Repeated Java startup in the settings helper is a separate optimization target.

## Reproduction and rollback

Check `settings list global`. When rolling back, record and restore the original three values rather than assuming all were 1.

## Evidence

[Performance history](../performance-bench.md), [working notes](../../notes.md), and the commits above. Raw logs and screenshots remain in the ignored `android/private/` directory; account information and book text are not committed.
