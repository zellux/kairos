# OPT-035: Readiness-driven production startup

Status: implemented; first headless managed startup and cancellation passed. Physical icon-to-reading timing remains pending. No comparative speedup is established.

## Change

Commit 45719b6 adds android-reader-boot.sh and a persistent host owner. Production startup waits for service registration, boot completion, user/storage readiness, a drawn independent controls view and the actual WeRead content window. It skips the diagnostic framework's ten-second health observation, fifteen-second desktop stability observation, network HTTPS validation, full APK byte comparison, repeated diagnostic dumps and UI XML capture. Original signed package installation is still performed if absent; existing app data is retained.

Private guest Ethernet setup is separated from Internet validation, allowing cached offline reading. The loading view can take foreground ownership before the application finishes drawing. Early launcher reclaim, direct image I/O, accepted OPT-026 AOT and default OPT-034 OAT advice remain in place. Memory selection retains the 64 MiB host reserve.

The new path adds separate controls and native-power workers. Their memory and scheduling costs must be included in the production measurement; subtracting deliberate diagnostic waits is not an experimental latency result.

## Evidence so far

- Java controls/probe, ARM inputflinger and graphics HAL builds passed.
- Linux lease, native UI, power and foreground recovery regressions passed.
- On-device headless controls: Cancel and Kindle requests both delivered; virtual asleep/awake acknowledgements passed; physical frames remained zero; framework and controller exit codes were zero.
- Initial device trials exposed a displaced system-error window and a stale generated init table. The fixes and failed attempts are retained in [the acceptance ledger](../reader-acceptance.tsv).
- Namespace lease verification was corrected to use inherited host proc identity rather than a guest kill(0) lookup (a945f93).

## First complete managed headless trial

The updated host release was deployed on 2026-10-28 after device wake. The production owner/bootstrap completed, rejected a duplicate start, held reading for a bounded development interval, and automatically released the container, framework/reader locks and private cgroup. No physical frame was posted and /dev/input/event1 remained absent. Original preventScreenSaver=0 was restored. Read-only installation preflight passed after correcting the installed Scriptlet launcher path to kindlehf/bin/sh_integration_launcher (1c3521e).

Raw monotonic milestones and limits are in [managed-startup.tsv](data/035/managed-startup.tsv). First complete trial: 384 MiB, host MemAvailable 461060 KiB, peak 402653184 bytes, 6775 memory-limit hits, zero OOM kills.

| Interval | Observed time |
|---|---:|
| Request to controls ready | 26.68 s |
| Request to application content ready | 51.16 s |
| Request to reading state | 51.51 s |
| Restoration start to stopped | 1.85 s |
| WeRead AMS content-window total | 18.176 s |

In these first two recorded trials, the app.launch milestone follows the launch probe acknowledgement; it is not the exact launch-request timestamp. The AMS value uses Android's own launch timing. Neither includes physical panel completion. This single headless trial cannot be compared directly with earlier diagnostic totals, different restored viewports or cache cohorts.

A second launch was cancelled while still starting. Request to stopped was 2.72 s, with no late orphan container after a further five-second check. The independent owner-death watchdog trial also passed: after verifying PID/starttime, the controller killed only the reader owner while reading. The detached watchdog restored the native state, removed the owned locks/cgroup and stopped Android without the owner's EXIT trap. This second 384 MiB trial reached application readiness in 57.28 s, with zero OOM kills; restoration itself took 2.22 s. That interval excludes the unknown exact crash-detection delay. Both native UI processes remained running and preventScreenSaver returned to zero.

The reusable android-reader-smoke-test.sh requires --headless and provides boot, cancel and owner-death cases. It verifies zero physical frames, no physical touch node, original power restoration, cleanup and no delayed cancelled container. Each case has a cleanup trap. Physical foreground/native sleep-wake/Library indexing remain pending.

## Measurement plan

Record the budget, host MemAvailable, exact runtime/script hashes, start request, container.ready, controls.ready, app.launch, app.ready and first physical frame. Preserve start failures and cleanup results separately. Application AMS Displayed time excludes Android boot and panel completion; neither it nor a successful input submission substitutes for total icon-to-reading time.

Keep headless and physical cohorts separate. Compare equal budgets, the same restored application screen and accepted AOT. Report cache state without dropping host caches. No reboot, global VM/swap changes or native-service termination is part of this optimization.

Commit 81b72e1 adds container/services/boot/storage readiness milestones, moves app.launch immediately before the launch service request, and records foreground.active only after a physical-frame counter increase. The latter records driver submission observed by the host, not panel completion. Keep the earlier acknowledgement-based launch milestones above separate from the new boundary.
