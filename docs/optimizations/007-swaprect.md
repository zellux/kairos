# OPT-007: Compose only the swap rectangle

- Type: runtime candidate
- Status: not enabled by default
- Backfilled: 2026-10-27; use commits and session IDs for historical ordering.
- Related commits: `e1ed633`; default decision `c20f4fc`

## Change

Add SurfaceFlinger `debug.sf.kindle_swaprect` to reduce software composition area, controlled separately from panel damage refresh.

## Conditions and metrics

Kindle Colorsoft, Android 7.1.2, original signed WeRead e-ink 2.1.2 APK. 416 MiB cgroup, direct image I/O, speed AOT, animations disabled. Displayed excludes Android boot and diagnostics. Private composites checked body content. Four correct swaprect turns came from one bounded foreground trial; ordering, caches, and surviving ordinary damage sample counts were unequal.

## Results

Four submit_ms samples: 501, 1007, 1139, 477; median 754 ms. Median application component about 654 ms, composition about 32 ms, diff about 19 ms. Ordinary damage retained only n=1 at 366 ms.

## Conclusion and limits

Correctness samples exist, but no fair speed advantage is established. Unequal cohorts also do not prove swaprect is slower. Keep default 0.

## Reproduction and rollback

Add randomized/interleaved comparison with the swaprect cohort in `android-refresh-bench.sh`, preserving each log; restore swaprect=0 afterward.

## Evidence

[Performance history](../performance-bench.md), [working notes](../../notes.md), and the commits above. Raw logs and screenshots remain in the ignored `android/private/` directory; account information and book text are not committed. Raw evidence is shared with OPT-006.
