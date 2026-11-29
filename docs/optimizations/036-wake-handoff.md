# OPT-036: Physical sleep and wake handoff

Status: warm-panel handoff adopted after short physical sleep/wake acceptance; long suspend/hibernation and battery remain unmeasured.

## Observed baseline

In physical trial 9JXDGN (2026-10-28), the native-sleep/native-wake journal completed, Android resumed, and the owner used the pull-down menu to return home. The owner reported an automatic sequence on wake: Kindle home for about one second, black screen, then WeRead after roughly three more seconds. This is a visual handoff failure, not a crash or a measured acceptable wake latency.

The existing flow wakes Android's virtual display and waits for its controls acknowledgement before pausing native Xorg/window manager. Native home can therefore draw during that wait. Recreating/resuming the guest display may explain the later black frame; this remains an inference until the candidate comparison.

The bounded status-only recorder is retained in [baseline-power-observation.tsv](data/036/baseline-power-observation.tsv). It samples at roughly one-second intervals, with command overhead, and cannot resolve panel completion or exact button timestamps. Selected observations:

| Host uptime | Native state | Guest state |
|---|---|---|
| 333307.75 | screenSaver | display enabled, 4 physical frames |
| 333309.78 | screenSaver | posting disabled, headless, driver idle |
| 333311.57 | screenSaver | virtual display asleep |
| 333313.86 | active | virtual display awake; posting still disabled |
| 333315.74 | active | first observed restored driver submission, frame 5 |
| 333329.53 | active | pull-down menu visible |

The guest used 384 MiB, with host MemAvailable 482264 KiB before launch. The guest peak was 402657280 bytes, with 27013 memory-limit hits and zero OOM kills. These resource counts cover a different interaction workload from the earlier menu trial and are not a controlled performance comparison. The session stopped and released all owned layers; native UI processes were running and preventScreenSaver returned to zero. The owner subsequently confirmed post-wake page turns and final home taps/menus normal; the remaining failure is the visible wake transition.

## Planned comparison

First pause the owned native processes immediately on the wake event, before any guest wake RPC. Then evaluate keeping only the guest virtual display awake while native powerd sleeps the physical device. Physical posting remains gated and drained; touch must be blocked independently while asleep. On wake, require the forced book frame to be submitted before re-enabling touch. Preserve native power ownership, normal power settings and the independent return path.

The existing virtual-sleep path remains available for comparison. A five-second screen-off test does not establish kernel suspend, hibernation, battery draw or long-sleep networking. No global power/VM policy changes, cache drops or reboots are part of this optimization.

## Implemented candidate

Commit 79d4c6d pauses the native UI before guest wake RPCs and records monotonic power stages. An additional opt-in path, ANDROID_READER_KEEP_VIRTUAL_AWAKE=1, keeps the guest's virtual display active while native powerd owns physical sleep. It first blocks real touch through the independent filter, cancels delivered/held streams, drains physical posting and lets native clients draw the screensaver. Wake pauses native drawing first, requests a forced book frame, requires the HAL submission acknowledgement, then re-enables touch. The legacy virtual-sleep path remains the default until the candidate is accepted.

The controls publish a separate physical-panel input acknowledgement. Filter tests cover blocked taps/swipes, cancellation of a delivered DOWN and normal input after unblocking. Shell tests require native pause first, forbid guest sleep/wake calls in the warm path and refuse to re-enable input if the forced frame fails. ARM controls compilation and Linux ordering tests passed; this candidate still needs Android-native and owner-watched device comparison.

The native event protocol was cross-checked against the installed firmware and [KOReader's platform source](https://github.com/koreader/koreader/blob/master/frontend/device/kindle/device.lua). This is a protocol reference, not a runtime dependency; no KOReader files are loaded by the reader.

The handoff poller also replaces one-second native STOP/CONT checks with 50 ms checks and guest acknowledgements with 100 ms checks. The approximate three-/five-second failure bounds remain; missing BusyBox usleep falls back to the original one-second cadence with correspondingly larger elapsed increments. Real-process Linux pause/resume, ordered recovery, crash mutex and power failure-path regressions passed. No latency improvement is claimed until a device trace is available.

The controls-only runtime kit and checksummed host helpers are prepared. After device wake, the candidate was installed and its Android-native checks passed; physical comparison is in progress. The accepted real pull-down/menu return remains available independently of this opt-in power experiment.

## Headless warm-panel acceptance

Trial wSxC2J passed on 2026-10-28. The updated direct filter tests ran inside the owned cgroup and covered physical-panel blocking, cancellation of an already-delivered touch, blocked taps/swipes and normal input after unblocking. The live controls acknowledged panel blocked while controls_power stayed awake and host_sleep stayed zero, then acknowledged active again. Physical frames remained zero, /dev/input/event1 was absent, and the container/locks were released normally.

The 384 MiB trial began with 471752 KiB host MemAvailable; guest peak was 402657280 bytes, limit hits 9013 and OOM kills zero. These are functional-trial resource counts, not a speed or battery comparison. Controls readiness was 28.53 s, application readiness 58.90 s and cleanup 2.22 s. The warm profile remains opt-in while the owner-watched comparison is evaluated.

## Accepted short physical wake

Trial EvPWZG passed at 384 MiB on 2026-10-28. The owner reported direct return to the reader, normal post-wake page turns and normal pull-down exit/native-home interaction. The earlier home/black/reader sequence did not recur in this trial. The power profile recorded keep_virtual_awake=1. Virtual host_sleep remained zero and controls_power stayed awake while physical posting was off, the driver idle and the touch gate blocked.

The native wake event to software stages, relative to wake.begin at uptime 335150.43:

| Stage | Relative time |
|---|---:|
| Native UI paused | 0.57 s |
| Guest readiness acknowledged | 0.76 s |
| Full frame requested | 1.23 s |
| Forced frame submitted | 1.77 s |
| Touch gate acknowledged active | 2.20 s |
| Host wake path complete | 2.23 s |

See [exact phases](data/036/warm-power-phases.tsv) and [status observations](data/036/warm-power-observation.tsv). These intervals begin at the host event handler, not the physical button, and frame submission is not panel completion. This is one functional comparison, not a latency distribution or a precise comparison with the owner's approximate baseline timings.

Host MemAvailable before launch was 487560 KiB; guest peak 402653184 bytes, limit hits 10052 and OOM kills zero. Restoration took 4.70 s. All foreground/framework/reader locks, Android and its private resources were gone afterwards; native UI processes ran normally and preventScreenSaver returned to zero. Resource differences from the baseline are not a controlled memory comparison.

The power worker now selects warm-panel mode by default. ANDROID_READER_KEEP_VIRTUAL_AWAKE=0 retains the legacy virtual-sleep path for explicit comparison. Actual Library launch remains a separate acceptance step. This short screen-off test does not establish kernel suspend, hibernation, long-sleep networking or battery behavior.
