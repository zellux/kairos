# OPT-021: Release APK pages after validation

- Type: runtime experiment
- Status: rejected; default keep
- Backfilled: 2026-10-27; use commits and session IDs for historical ordering.
- Related commits: `11ba2dd`

## Change

Add `ANDROID_TEST_APK_CACHE=keep|inspect|release`. Inspect residency or advise DONTNEED only for the fixed staged original APK and numeric installed base.apk path; never modify APK data or clear global caches.

## Conditions and metrics

Kindle Colorsoft, Android 7.1.2, original signed WeRead e-ink 2.1.2 APK. 416 MiB, direct I/O, speed AOT, animations disabled. Displayed excludes boot/diagnostics; private composites checked the body. Guards require root/container marker, canonical nonsymlink paths, and a regular ZIP file. Independent 8 MiB Linux and ARM fixtures both changed cached bytes from 8388608 to 0 and retained identical reread contents.

## Results

| Mode / session | APK residency before to after | Displayed s | Startup major faults | First-frame cache+rss MiB |
|---|---|---:|---:|---:|
| inspect / 8tu98U | About 55.7 to 55.7 MiB | 41.560 | 30696 | 361.9 |
| release / U0YGad | About 16.0 to 0 MiB | 42.958 | 33139 | 368.0 |

The two inspect files began at 45035520 + 13320192 cached bytes; release began at 15200256 + 1560576. Both had OOM=0 and body bytes identical to the existing baseline. Initial caches differed.

## Conclusion and limits

The release mechanism works, but startup benefit is not established. Keep default keep. cached_after=0 alone does not show a successful optimization.

## Reproduction and rollback

Explicitly compare inspect/release, preserving apk-cache.txt and memory/host.before-apk-cache and after. Roll back to keep; do not replace the APK or clear login data.

## Evidence

[Performance history](../performance-bench.md), [working notes](../../notes.md), and the commits above. Raw logs and screenshots remain in the ignored `android/private/` directory; account information and book text are not committed. `android/private/apk-cache/inspect-8tu98U/`, `release-U0YGad/`.
