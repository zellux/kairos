# OPT-084: Raise vm.swappiness to 100 during low-RAM sessions

- Type: runtime memory (host-wide VM setting).
- Status: implemented; verified in unit tests, PW5 emulator, and physical Paperwhite 5.
- Date: 2026-12-01, America/Los_Angeles.
- Related commits: this record's commit; builds on [OPT-082](082-host-overcommit.md).

## Change

On the ~474 MiB Paperwhite 5 (Linux 4.9), swap is backed by a 128 MiB in-RAM compressed `/dev/zram0` device rather than flash storage, and `/proc/sys/vm/swappiness` defaults to `60`. Under memory pressure during Android app startup and reading, `swappiness=60` evicts file-backed pages (APK, OAT/odex, and font pages on eMMC) sooner than necessary while cold anonymous pages (unused Android/zygote/system_server pages) stay uncompressed in RAM.

`android-host-memory.sh` raises `/proc/sys/vm/swappiness` to `100` for the duration of a low-RAM reader session so cold anonymous pages compress into zram eagerly while hot file cache stays resident. The original sysctl value is read with `cat` (matching the Linux 4.9 sysctl constraint from OPT-082) and journaled atomically to `swappiness.original` before writing. `android-framework-recover.sh` restores the original value after the container stops and marks `swappiness.restored`, so retried recovery and owner-death recovery both restore it exactly once. A host already at the target value is left untouched and unjournaled.

## Policy

`ANDROID_HOST_SWAPPINESS=auto|keep|<0..100>`. `auto` (default) applies `100` on the low-RAM profile (`MemTotal <= 600000 KiB` or `ANDROID_MEMORY_PROFILE=lowram`) and keeps the host value on standard 1 GiB devices (Colorsoft). `memory-budget.txt` records `swappiness_original` (`unchanged` when nothing was written).

## Results

| Date / session / version | Configuration | Samples n | Metric and unit | Correctness / recovery |
|---|---|---:|---|---|
| 2026-12-01 | Host unit test `tests/host-memory-test.sh` | 1 | Journal/apply/restore/bounds contract | Pass |
| 2026-12-01 | PW5 emulator (`5.19.2`, Linux 4.9, 128 MiB zram0) | 1 | `/proc/sys/vm/swappiness` `60 -> 100 -> 60` across apply/restore | Pass |
| 2026-12-01 / `vglgx2` / `0aff8ae` | Physical Paperwhite 5 (`5.19.2`, Linux 4.9, 128 MiB zram0) | 1 | `/proc/sys/vm/swappiness` `60 -> 100 -> 60`, `memory-budget.txt` `swappiness_original=60`, reading state `cg_failcnt=0`, peak 284 MiB / 320 MiB, zram used 54 MiB / 127 MiB | Pass |

## Reproduction and rollback

Run a PW5 reader session and check `cat /proc/sys/vm/swappiness` (`100` while running, `60` after exit) and `swappiness.original` / `swappiness.restored` in the framework session. Roll back with `ANDROID_HOST_SWAPPINESS=keep`.
