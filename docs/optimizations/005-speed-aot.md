# OPT-005: Compile speed AOT on the build host

- Type: runtime optimization
- Status: adopted baseline
- Backfilled: 2026-10-27; use commits and session IDs for historical ordering.
- Related commits: `2aca43b`; retest `c9b120e`

## Change

Use 32-bit host dex2oat, a matching boot.oat, speed, and compile-pic to generate ARM code for the original signed APK. Validate APK and boot.oat before installation and preserve a backup.

## Conditions and metrics

Kindle Colorsoft, Android 7.1.2, original signed WeRead e-ink 2.1.2 APK. 13 DEX entries, unchanged APK; device retests combined trimming, CheckJNI disabling, and AOT at 384 MiB. The 64-bit host tool could not map the 32-bit boot image at the required address, so the 32-bit tool was used.

## Results

| Metric | Result |
|---|---:|
| Original APK / extracted DEX total | Approximately 121.6 / 67.2 MiB |
| speed base.odex | 170148264 bytes, approximately 162.3 MiB |
| Historical build-host compilation | Approximately 5 s; not Kindle startup time |
| Combined device first frame | Approximately 110 / 108 s |
| Combined device limit hits / OOM kills | 1677, 4816 / 0 |

Device maps confirmed an r-xp segment for base.odex and actual AOT use. The historical note about 13 DEX entries and 163 MB describes the compiled output, not DEX input size.

## Conclusion and limits

Keep speed as a baseline. AOT was active and the combined memory pressure improved, but cold startup did not clearly improve in this early cohort. There is no isolated AOT on/off attribution.

## Reproduction and rollback

Use `android-odex-install.sh` to validate installation or restore a matching backup. Never mix artifacts across boot.oat versions. See OPT-016 for the space candidate.

## Evidence

[Performance history](../performance-bench.md), [working notes](../../notes.md), and the commits above. Raw logs and screenshots remain in the ignored `android/private/` directory; account information and book text are not committed.
