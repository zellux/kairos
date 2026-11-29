# OPT-016: Smaller space AOT candidate

- Type: runtime experiment
- Status: rejected; speed restored
- Backfilled: 2026-10-27; use commits and session IDs for historical ordering.
- Related commits: `9312473`, `a747571`

## Change

Build space and speed in separate directories with the same original APK and boot.oat, trying a smaller Thumb2 artifact without overwriting the rollback baseline.

## Conditions and metrics

Kindle Colorsoft, Android 7.1.2, original signed WeRead e-ink 2.1.2 APK. 416 MiB, direct I/O, animations disabled; speed is the preceding control. Displayed excludes boot and diagnostics, and private composites checked the body. One run each with different cache states. oatdump and actual r-xp maps confirmed candidate use.

## Results

| Metric | Preceding speed run | space ogQ8xx |
|---|---:|---:|
| base.odex bytes | 170148264 | 126697896 |
| Content-window first frame, s | 118.620 | 128.702 |
| Limit hits | 778 | 357 |
| OOM | 0 | 0 |

space was about 25.5% smaller and retained 13 DEX entries. Peak was 436207616 bytes and the screenshot showed actual reader content.

## Conclusion and limits

No speed advantage was established. Smaller files or fewer limit hits alone do not justify adoption. The installer restored and validated original speed; retain the candidate separately.

## Reproduction and rollback

Try the separate space directory with `android-odex-install.sh`, matching boot.oat and APK. Restore speed and verify its checksum afterward.

## Evidence

[Performance history](../performance-bench.md), [working notes](../../notes.md), and the commits above. Raw logs and screenshots remain in the ignored `android/private/` directory; account information and book text are not committed. framework.ogQ8xx; build-host weread-aot-space candidate.
