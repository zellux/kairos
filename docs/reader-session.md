# Standalone reader session

The reader is launched independently from Kindle home. KOReader is not a runtime dependency. The current requested interaction is a full-size app with a pull-down exit menu; [gesture integration](reader-gestures.md) supersedes the permanent toolbar prototype described in the historical sections below. The development foreground trial remains bounded; the production session uses an owner lease instead of ending normal reading after three minutes.

## Implemented foundation

The reader lease lives in a private /var/local/wereader-session.XXXXXX directory and owns run/reader.lock. Process identities include PID and /proc starttime. A kernel file lock serializes recovery and disappears if the recovery process dies. Cancellation and recovery markers invalidate the lease before stopping workers.

The independent watchdog bounds startup and detects manager death, while normal reading has no trial deadline. Recovery stops only recorded worker process groups, waits for an in-progress start, restores foreground ownership first, then cleans up the Android framework and original power policy. A layer's successful return is insufficient: its done marker is required before releasing the reader lease. Failures retain the request and state for retry.

The optional namespace lifetime gate checks the lease before changing mounts and again before execing Android init. A delayed bootstrap cannot start a new container after cancellation/recovery. Existing diagnostic starts without a reader lease retain their behavior.

The unprivileged Linux regression covers live/cancelled/stale leases, malformed state paths, ordered recovery, foreground failure, missing layer completion, retries, idempotence and replacement-lock protection. No device screen or input ownership is exercised by those checks.

## Remaining integration

Production bootstrap, independent Android loading/exit controls and native powerd sleep/wake are implemented. Underlying foreground gesture and short wake acceptance now pass. The installed Scriptlet passed actual owner-operated Library launch/reading/return after native caller-boundary repair. OPT-037 records the 63.08-second request-to-content observation and full cleanup.

## Retired prototype: permanent loading and return controls

The root reader-controls service has its own Java/UI thread and a small software-rendered window. A 96-pixel strip is reserved using Android's private overscan setting, so the Kindle return control does not cover reader menus. Startup uses a white loading view with Cancel; once content is ready the window shrinks to the strip. Exit requests use sys.kindle.exit_request and are handled by the host owner, independently of the book application's responsiveness.

The control service publishes readiness only after its first software draw, plus a heartbeat and its virtual power state. It releases the virtual-screen wake lock on native sleep and reacquires it on wake. Native powerd, not Android, remains responsible for the physical power key. The new boot probe resets the private display inset before each session; foreground recovery also attempts a bounded reset before stopping Android.

The network-setup probe configures only private guest Ethernet and does not require Internet reachability, permitting cached offline reading. The original diagnostic probe retains its certificate-verified HTTPS check. Managed launches require an active controls view; ordinary diagnostic launches retain the existing headless guards.

Host/ARM Java builds and the init contract checks passed. The first headless device trial (2026-10-28) exposed a 96-pixel control-window displacement: Android 7 does not honor LAYOUT_IN_OVERSCAN on a system-error window. Loading cancellation worked, but the return tap missed the displaced strip. The controls now use the private root boot-progress window layer, whose policy uses physical display bounds. The corrected ARM build passed; button delivery and real sleep/wake must be checked again before installing a home entry.

The corrected headless trial passed loading cancellation at (636,1170), toolbar return at (1140,48), and virtual asleep/awake acknowledgements. Both private captures were visually inspected; the strip starts at physical y=0 and the Android app region starts below it. The physical frame counter remained zero and framework/controller exits were both zero. An intermediate trial had a stale generated init file with no controls service: runtime packaging now rejects source/generated init mismatches. These are functional checks, not physical latency or suspend measurements.

## Native sleep and input activity primitives

A persistent powerd event listener stays outside the Android cgroup. Startup sleep cancels the pending launch. During reading, sleep first disables physical Android posting, switches to headless composition, requests a redraw and requires a driver-idle acknowledgement before suspending Android's virtual display. Wake first restores the virtual display and then requests exactly one complete physical frame, even if the book's pixels equal the HAL's old shadow. The host power key is never exposed to Android or grabbed.

The HAL rechecks display ownership under its compositor mutex and acknowledges idle only after draining its pending update. Native screensaver changes are handled by a one-shot full refresh on wake. EventHub publishes a touch-activity timestamp at most once per second for the host idle timer; it exports no coordinates and injects no native input.

An unprivileged shell regression checks cancellation, ordering, missing idle acknowledgements, one-shot wake and repeat wake. ARM inputflinger/HAL builds passed. Actual powerd event delivery, suspend and wake still require device acceptance; these primitives alone are not a completed power-key test.

The real lipc-wait-event process was checked against an isolated org.wereader.eventtest source: its event line reached the output file before the persistent listener exited. No physical power event was synthesized. Sleep also resumes the owned native Xorg/window manager after the Android driver drains, allowing native screensaver clients to draw; wake journals a new pause of those same verified processes before enabling Android posting. Linux tests exercise the repeated real-process pause/resume cycle and recovery markers. Physical sleep/wake is still pending.

Managed recovery recognizes when native clients already own the sleeping panel. After Android stops, it retires the old home snapshot without writing it over a native screensaver. The native process identities must still match. The Linux recovery regression covers this exit branch as well as the original paused-panel restoration path.

## Production owner and bootstrap

android-reader.sh provides start, stop, toggle, status and recovery. Requests are serialized with a kernel lock; a second tap requests return/cancellation. The detached owner records kernel boot identity as well as PID/starttime, arms recovery before changing power/cgroups, and preserves the existing 64 MiB host reserve. A previous-boot lease retires only matching metadata and never replays old process signals, pixels or power values.

The production bootstrap waits for actual framework, unlock/storage, controls and application readiness. It omits the diagnostic ten/fifteen-second stability sleeps, full APK comparison, UI XML capture and repeated diagnostic dumps. Private Ethernet setup works offline. The existing early launcher reclaim, original APK and AOT, direct image I/O and OAT access advice are retained.

Managed foreground entry uses the reader control lock until its first physical frame. Its owner watchdog detects cancelled/dead leases and absent controls; a stalled controls heartbeat exits safely. A physical sleep pauses heartbeat deadlines, and wake has a fresh grace period. The native power listener starts before handing over the screen; real touch activity resets the native idle timer. Normal reading is unlimited, with an optional explicitly bounded development limit. The public stop/recover path works independently of Android.

Linux lease, power, stale-container, native UI and foreground recovery regressions pass. On-device managed headless bootstrap, duplicate-start rejection, startup cancellation and owner-death watchdog recovery now pass. Two 384 MiB launches reached content readiness in 51.16 / 57.28 seconds, without physical frames, a physical touch node or OOM kills; all owned resources and the original power value were restored. Exact conditions and raw milestones are recorded in [OPT-035](optimizations/035-production-startup.md) and the [acceptance ledger](reader-acceptance.tsv).

The reusable device command is android-reader-smoke-test.sh --headless followed by boot, cancel or owner-death. The final case intentionally kills only the PID/starttime-verified reader owner so the detached watchdog must restore the session. The subsequent real gesture and short wake trials pass; see OPT-036 and the acceptance ledger. Actual Library entry now passes after caller-boundary repair; long reading and deep sleep remain unmeasured.

## Physical recovery failure and correction

The first managed physical trial on 2026-10-28 reached a driver frame at 33.55 s and content readiness at 50.39 s. The owner confirmed normal content/page turns and a visible top control. Timed recovery then failed: competing supervisors terminated the foreground process group while its EXIT recovery was running, leaving a stale recovering directory. Android and native paused UI ownership remained pending until the recovery wrapper was repaired to use a kernel file lock. The independent watchdog then completed the existing journal: Android stopped, pixels restored, native UI resumed/redrawn, power restored and layers released.

The new Linux regression executes the actual wrapper, rejects a concurrent contender, kills the holder's process group, and verifies a new recovery succeeds even with legacy mkdir state. This physical trial is not a successful automatic-return acceptance. The owner subsequently requested removal of the permanent toolbar/inset in favor of a pull-down exit menu; that supersedes the original control layout.
