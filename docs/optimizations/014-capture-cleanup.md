# OPT-014: Remove the guest capture after export

- Type: diagnostic resource optimization
- Status: adopted
- Backfilled: 2026-10-27; use commits and session IDs for historical ordering.
- Related commits: `11c2347` foreground; `31336b4` headless

## Change

After exporting the host-private P6, remove guest `/data/misc/kindle-capture/frame.ppm` in both foreground and headless capture paths.

## Conditions and metrics

Kindle Colorsoft, Android 7.1.2, original signed WeRead e-ink 2.1.2 APK. This is an application composite diagnostic snapshot, not the native Kindle screen. Remove the internal copy only after successful external storage.

## Results

The external P6 was verified as 6471953 bytes and the internal temporary file was absent: about 6.2 MiB of duplicate file data removed. No isolated before/after RSS, PSS, or cgroup release was measured.

## Conclusion and limits

Reduce leftover diagnostic files and opportunities for duplicate cache use. File size is not a measured resident-memory saving. Keep external evidence for page review.

## Reproduction and rollback

After retrieval and P6 validation, confirm the guest file is gone. Preserve failure logs; do not delete before fetching. Restore the old behavior only for necessary debugging.

## Evidence

[Performance history](../performance-bench.md), [working notes](../../notes.md), and the commits above. Raw logs and screenshots remain in the ignored `android/private/` directory; account information and book text are not committed.
