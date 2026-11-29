# OPT-002: Read-only mapping of the original APK

- Type: runtime path
- Status: adopted
- Backfilled: 2026-10-27; use commits and session IDs for historical ordering.
- Related commits: `b3046c5`

## Change

Expose the original host APK at guest `/data/local/tmp/package-under-test.apk` using a read-only bind mount for validation or installation.

## Conditions and metrics

Kindle Colorsoft, Android 7.1.2, original signed WeRead e-ink 2.1.2 APK. This behavior already existed in the early implementation: later starts did not first copy the APK on every run. Installed `/data/app/base.apk` remains a separate file.

## Results

The original APK is approximately 121.6 MiB. Source and mount paths confirm `ro_bind`. There is no before/after time or memory A/B against a copy-first implementation.

## Conclusion and limits

Keep the read-only mapping. It avoids an extra staging copy; it does not establish a later 121.6 MiB resident-memory reduction or a measured copy-time improvement.

## Reproduction and rollback

Check `ro_bind` and guest mounts in `android-ns.sh`; use the immutable original APK at startup. No performance rollback comparison is required.

## Evidence

[Performance history](../performance-bench.md), [working notes](../../notes.md), and the commits above. Raw logs and screenshots remain in the ignored `android/private/` directory; account information and book text are not committed.
