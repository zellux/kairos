# OPT-083: Stop the native Kindle UI during low-RAM sessions

- Type: runtime memory (host process lifecycle).
- Status: implemented; device measurement pending.
- Date: 2026-11-30, America/Los_Angeles.
- Related commits: this record's commit; builds on [OPT-082](082-host-overcommit.md).

## Change

On the ~474 MiB Paperwhite 5, the native Java framework (`cvm`, upstart job `framework`) and the home/library application (`kppmainapp`) stay resident while Android runs. They compete with Android for RAM and zram, and earlier sessions only paused Xorg/awesome.

With `KINDLE_UI=stop`, the reader session stops `kppmainapp` and then `framework` with `initctl` (and stops `appmgrd` first on non-Library starts, where `KPPMainApp` is still the foreground app and no `sh_integration_launcher` shares `appmgrd`'s process group; stopping `KPPMainApp` under a running `appmgrd` triggers an `appmgrAppFailedFatal` "Application Error" dialog). Only jobs reported `start/running` are touched. Each job is journaled in `kindle-ui.stopped` before it is stopped, so a failed or interrupted stop is still restarted. Xorg and awesome stay up; the foreground layer pauses and resumes them as before.

With `stop`, reader admission runs only after the stop (a pre-stop check refused a start at 181 MB available once the UI was back). Admission uses `MemAvailable` plus two thirds of `SwapFree` (zram stores pages compressed, about 3:1). Low-RAM auto tiers extend to 288 MiB (≥ 320 MiB headroom) and 320 MiB (≥ 352 MiB). It never reduces the 32 MiB host reserve. A refusal exits through recovery, which restarts the UI and requests home. `android-reader.sh` waits up to 90 s for admission instead of 5 s.

The first PW5 run (session CJksyK) admitted 224 MiB; the host still had about 190 MB available while Android hit its cgroup limit 2.5 million times, and a first WeRead launch ANRed while CPU was 85% kernel. The cgroup limit, not host RAM, was the bottleneck. `memory-budget.txt` records `kindle_ui_stopped`.

`android-framework-recover.sh` restarts the journaled jobs in canonical startup order (`appmgrd` if stopped, then `framework`, then `kppmainapp`). This happens after the container stops and after the foreground layer has resumed Xorg/awesome, and before overcommit is restored. Every job is attempted. A failed start leaves recovery incomplete so the watchdog retries it. `kindle-ui.restored` makes the restart happen once, and the journal only accepts the known job names. After a UI restart, `reader_return_home` waits for `com.lab126.kaf frameworkStarted` to become `1` (up to about 90 s, skipping if asleep) before sending the `appmgrd` home request; sending it earlier returns exit status 0 while `appmgrd` drops it with `framework_not_initialized`.

### Power button and sleep/wake while `framework` is stopped

On Kindle firmware, `powerd` queries `com.lab126.kaf:frameworkStarted` when handling power-button presses. When `framework` (`cvm`) is stopped, `com.lab126.kaf` disappears from D-Bus and `powerd` logs `Splash screen is on. Ignoring power button`, silently breaking sleep and screensaver transitions.

To keep native power-button sleep/wake working while `framework` is stopped, `host_kindle_ui_stop` starts a minimal `/usr/bin/lua` stand-in (using Kindle's built-in `liblipclua.so`, ~2.7 MiB RSS) that claims `com.lab126.kaf` and publishes read-only integer property `frameworkStarted = 1`. Its PID and start time are journaled in `kaf-standin.identity`, and `kaf-standin.ready` is written only after verifying `lipc-get-prop com.lab126.kaf frameworkStarted` returns `1`. Before restarting `framework`, `host_kindle_ui_restore` always stops and verifies exit of the stand-in (`TERM`, escalating to `KILL`, marked `kaf-standin.stopped`) so `cvm` reclaims `com.lab126.kaf` cleanly and `reader_return_home` observes the real framework's `frameworkStarted = 1`. Native `blanket` draws the screensaver over Xorg/awesome with `framework`, `kppmainapp`, and `appmgrd` all stopped.

## Policy

`KINDLE_UI=auto|stop|fallback|keep`. `auto` (default) resolves to `stop` on the low-RAM profile (512 MiB) and `fallback` on standard 1 GiB devices (keeps the native UI when `MemAvailable` already meets the 448 MiB admission threshold, and automatically stops it before re-running admission when headroom is short, such as on newer Colorsoft 5.20.x firmware).

## Results

| Date / session / version | Configuration | Samples n | Metric and unit | Correctness / recovery |
|---|---|---:|---|---|
| 2026-11-30 | Host unit test `tests/host-memory-test.sh` | 1 | Journal/stop/restart/retry contract | Pass |
| 2026-12-01 | PW5 emulator (`5.19.2`, `KINDLE_UI=stop`, `kaf` stand-in) | 1 | `powerButton 1` sleep (1.87 s) -> native `blanket` screensaver -> `powerButton 1` wake (1.98 s) -> Kairos frame restored | Pass (`power.journal`: `native-sleep`, `native-wake`; QMP screenshots verified) |
| 2026-12-01 / `vglgx2` / `0aff8ae` | Physical Paperwhite 5 (`5.19.2`, `KINDLE_UI=stop`, `kaf` stand-in) | 1 | Boot to `reading` 59.7 s (320 MiB budget, `cg_failcnt=0`); `powerButton 1` sleep 1.88 s (`Screen Saver`, `defer_suspend=0`) -> wake 2.99 s (`reading`, `active`); exit restore 60 s (`standin_alive=NO`, real `cvm` `frameworkStarted=1`, `appmgrAppFailedFatal=0`) | Pass |

## Conclusion and limits

Not yet run on a device. Open questions to check on PW5:

- Whether `sh_integration_launcher` (the native Scriptlet parent) survives `stop kppmainapp`/`stop framework`. If it does not, native startup ends as `native-startup-abandoned`; use `KINDLE_UI=keep` until resolved.
- Whether other upstart jobs stop along with `framework` and come back with it.
- Whether screensaver drawing during sleep depends on the stopped jobs.
- How long restart takes before the Library is usable again.

First PW5 exit (session CJksyK): both jobs restarted, overcommit restored to 0, all journals marked restored, but home was not drawn until a manual appmgrd home request.

## Reproduction and rollback

Start Kairos on PW5, then check `initctl status framework` / `initctl status kppmainapp` (stopped while reading, running after exit), `kindle-ui.stopped` in the framework session, and `memory-budget.txt`. Roll back with `KINDLE_UI=keep`. If a session is left stopped, `android-reader.sh recover` restarts the jobs. A manual `initctl start framework; initctl start kppmainapp` also works.

## Evidence

`tests/host-memory-test.sh`; device evidence pending.
