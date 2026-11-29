# OPT-011: Direct I/O for owned loop images

- Type: runtime optimization
- Status: auto policy adopted
- Backfilled: 2026-10-27; use commits and session IDs for historical ordering.
- Related commits: `f5c18dd`; default `c20f4fc`

## Change

After matching the system/data image device, inode, zero offset, and complete range, enable direct I/O only on those loops and release their duplicate outer cache.

## Conditions and metrics

Kindle Colorsoft, Android 7.1.2, original signed WeRead e-ink 2.1.2 APK. 416 MiB, before early launcher reclaim. An independent Linux 32 MiB image test verified wrong-inode rejection, writable/read-only transitions, and remounted contents.

## Results

| Observation | Result |
|---|---|
| System outer cache | 3989504 to 0 bytes |
| Data outer cache | 26636288 to 0 bytes |
| eoZtdq bookshelf first frame | 58.766 s; actual bookshelf screenshot |
| Cgroup peak / limit hits / OOM | 435789824 bytes / 0 / 0 |
| Subsequent reader opening | SegmentService ANR and transient black screen; page-turn trial invalid |

Two preceding non-DIO trials had no first frame within 180 s. Cache/background differences prevent a strict isolated A/B. Later starts still included values around 118 s.

## Conclusion and limits

Duplicate-cache release and data integrity were verified; retain DIO. Do not claim a stable 58.766 s startup or an isolated speedup percentage.

## Reproduction and rollback

Use `ANDROID_TEST_DIRECT_IO=inspect/1/0`; auto enables it only with the matching helper and outside preload mode. Roll back by tearing down owned loops through project scripts. Never change host loop0 or drop_caches.

## Evidence

[Performance history](../performance-bench.md), [working notes](../../notes.md), and the commits above. Raw logs and screenshots remain in the ignored `android/private/` directory; account information and book text are not committed.
