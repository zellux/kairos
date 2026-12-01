# OPT-082: Permissive overcommit during low-RAM sessions

- Type: runtime reliability (host-wide VM setting).
- Status: implemented; device measurement pending.
- Date: 2026-11-30, America/Los_Angeles.
- Related commits: this record's commit.

## Change

Earlier records (OPT-008, OPT-032 to OPT-035, OPT-040, OPT-071) kept every host-wide VM and swap setting unchanged. That constraint is lifted for this specific setting.

On the Paperwhite 5 (Linux 4.9), the default heuristic overcommit (`vm.overcommit_memory=0`) counts only free memory, file cache minus shmem, and free swap as available. Kairos backs ashmem with memfd (patch `system/core/0001`), so ART heaps count as shmem. Once the 128 MiB zram device fills, large private mappings such as 64 MiB ART heap reservations, the JIT code cache and zygote forks are refused, even though the Android cgroup still has room. Newer kernels (5.x, Colorsoft) use a simpler heuristic and are not affected the same way.

`android-host-memory.sh` sets `overcommit_memory=1` for the life of a reader session. The previous value is journaled in the framework session directory (`overcommit.original`) before the write. `android-framework-recover.sh` restores it after the container is stopped and its cgroup removed, and marks `overcommit.restored`, so retried recovery and owner-death recovery both restore it exactly once. A host already at 1 is left alone and nothing is journaled. A reboot resets the kernel default.

The cgroup memory and memory+swap limits still bound Android. Overcommit only removes the false refusals of virtual reservations.

## Policy

`ANDROID_HOST_OVERCOMMIT=auto|always|keep`. `auto` (default) applies on the low-RAM profile (MemTotal ≤ 600000 KiB or `ANDROID_MEMORY_PROFILE=lowram`) and keeps the host value otherwise. `memory-budget.txt` records `overcommit_original` (`unchanged` when nothing was written).

## Results

| Date / session / version | Configuration | Samples n | Metric and unit | Correctness / recovery |
|---|---|---:|---|---|
| 2026-11-30 | Host unit test `tests/host-memory-test.sh` | 1 | Journal/apply/restore contract | Pass |
| Pending | PW5, overcommit 0 vs 1 | 0 | mmap failures, startup success, OOM kills | Not tested |

## Conclusion and limits

Device behaviour is unmeasured. Expected effect: no `mmap` ENOMEM for ART heaps/JIT/zygote fork once zram is full. Risk: with mode 1, native host processes can also overcommit during the session; real exhaustion is then handled by the OOM killer instead of an allocation failure.

## Reproduction and rollback

Run a PW5 reader session and check `cat /proc/sys/vm/overcommit_memory` (1 while running, original after exit) and `overcommit.original` in the framework session. Roll back with `ANDROID_HOST_OVERCOMMIT=keep`.

## Evidence

`tests/host-memory-test.sh`; device evidence pending.
