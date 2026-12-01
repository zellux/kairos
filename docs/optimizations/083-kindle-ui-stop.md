# OPT-083: Stop the native Kindle UI during low-RAM sessions

- Type: runtime memory (host process lifecycle).
- Status: implemented; device measurement pending.
- Date: 2026-11-30, America/Los_Angeles.
- Related commits: this record's commit; builds on [OPT-082](082-host-overcommit.md).

## Change

On the ~474 MiB Paperwhite 5, the native Java framework (`cvm`, upstart job `framework`) and the home/library application (`kppmainapp`) stay resident while Android runs. They compete with Android for RAM and zram, and earlier sessions only paused Xorg/awesome.

With `KINDLE_UI=stop`, the reader session stops `kppmainapp` and then `framework` with `initctl`, after the framework layer exists and before the cgroup is created. Only jobs reported `start/running` are touched. Each job is journaled in `kindle-ui.stopped` before it is stopped, so a failed or interrupted stop is still restarted. Xorg and awesome stay up; the foreground layer pauses and resumes them as before.

After the stop, the session reads `MemAvailable` again and re-runs reader admission. It keeps the larger budget, never a smaller one, and never reduces the 32 MiB host reserve. `memory-budget.txt` records `kindle_ui_stopped`.

`android-framework-recover.sh` restarts the journaled jobs in reverse order (`framework`, then `kppmainapp`). This happens after the container stops and after the foreground layer has resumed Xorg/awesome, and before overcommit is restored. Every job is attempted. A failed start leaves recovery incomplete so the watchdog retries it. `kindle-ui.restored` makes the restart happen once, and the journal only accepts the two known job names. A restarted UI opens its own home screen, so the appmgrd return-home request is skipped in that case.

## Policy

`KINDLE_UI=auto|stop|keep`. `auto` (default) stops on the low-RAM profile and keeps the UI otherwise.

## Results

| Date / session / version | Configuration | Samples n | Metric and unit | Correctness / recovery |
|---|---|---:|---|---|
| 2026-11-30 | Host unit test `tests/host-memory-test.sh` | 1 | Journal/stop/restart/retry contract | Pass |
| Pending | PW5, KINDLE_UI keep vs stop | 0 | MemAvailable KiB before/after stop, selected budget, startup, OOM | Not tested |

## Conclusion and limits

Not yet run on a device. Open questions to check on PW5:

- Whether `sh_integration_launcher` (the native Scriptlet parent) survives `stop kppmainapp`/`stop framework`. If it does not, native startup ends as `native-startup-abandoned`; use `KINDLE_UI=keep` until resolved.
- Whether other upstart jobs stop along with `framework` and come back with it.
- Whether screensaver drawing during sleep depends on the stopped jobs.
- How long restart takes before the Library is usable again.

## Reproduction and rollback

Start Kairos on PW5, then check `initctl status framework` / `initctl status kppmainapp` (stopped while reading, running after exit), `kindle-ui.stopped` in the framework session, and `memory-budget.txt`. Roll back with `KINDLE_UI=keep`. If a session is left stopped, `android-reader.sh recover` restarts the jobs. A manual `initctl start framework; initctl start kppmainapp` also works.

## Evidence

`tests/host-memory-test.sh`; device evidence pending.
