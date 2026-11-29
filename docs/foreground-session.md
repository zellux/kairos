# Foreground session display and touch handoff

This design, drafted on 2026-10-27, describes a bounded trial that placed the Android WeRead app in the Kindle foreground and then returned control to the native interface. See [launch and return](launch-and-return.md) for the production flow.

| Capability | Prior validation |
|---|---|
| Pause and resume Xorg and awesome | `android-home-ui-test.sh --cycle` paused the interface for two seconds. The owner confirmed native Home responded to touch afterwards. |
| Exclusive touch | `android-touch-test.sh --exclusive` confirmed that the native interface did not hold an EVIOCGRAB and that closing the file descriptor released the grab. |
| Physical Android display | `android-framework-display-test.sh` posted application output through hwtcon and restored the original pixels. |

The trial started over SSH during the diagnostic hold of `android-framework-test.sh --boot`. A deadline bounded the session. Work on the Library Scriptlet, exit control, and persistent session manager followed this trial.

## Interaction with the earlier display probe

The earlier framework display probe drew over KOReader while leaving it running and ignoring touch. KOReader stopped responding to touch afterwards. The cause remained unresolved, so `run/display.blocked` gated that probe.

The foreground trial required KOReader to be stopped and the device owner to be present via `--owner-present`. Android EventHub grabbed touch so that taps could not queue in the background native interface. Pausing Xorg and awesome prevented the two environments from drawing simultaneously. Recovery stopped Android before restoring pixels, resuming the native interface, and requesting a redraw.

## Input ownership

- The [EventHub patch](../android/patches/frameworks/native/0004-eventhub-container-exclusive-input.patch) grabs the device as soon as it opens it in container mode, identified by `/.android_container`. A failed EVIOCGRAB rejects the device.
- Closing the EventHub descriptor releases the grab, including after a crash.
- The container starts without input devices. After boot, the session creates private `event1` with mode 0660 and ownership root:input. EventHub opens it via inotify. Kindle powerd retains `event0`, the power key.
- Before pausing the native interface, the host runs `kindle-input-test --expect-held`. The command opens the device and requires EVIOCGRAB to return EBUSY. It neither reads nor injects events.
- `pt_mt.idc` declares a touchscreen. Coordinates 0–1271 and 0–1695 match panel pixels directly.

## Entry sequence

The trial requires root, a held framework session with matching identity, headless mode, zero physical frames, physical display disabled, WeRead as the resumed Activity, an active native interface, KOReader stopped, no competing display/foreground/home-ui locks, and the required tools.

1. Create `run/foreground.lock` and a mode-0700 session directory under `/var/local`. Record the framework session, init identity, and original sleep-prevention setting.
2. Start a watchdog in its own session, outside the Android cgroup and independent of SSH.
3. Use `host_ui_prepare` to record each native UI process's PID, start time, and executable.
4. Expose `event1` and wait up to 10 seconds for the exclusive grab. The native UI remains visible during this wait.
5. Use `host_ui_pause` to journal the intent, then send SIGSTOP to awesome and Xorg.
6. Back up the visible framebuffer in the session directory with mode 0600.
7. Set `sys.kindle.display=1` and `sys.kindle.headless=0`, request a SurfaceFlinger redraw, and verify at least one completed frame.

The session's `journal` records the steps so recovery can reverse the work that actually occurred.

## Exit conditions

Exit occurs at the deadline (60 seconds by default, up to 300 seconds), when the host creates `$SESSION/exit`, when Android sets `sys.kindle.exit_request=1`, when the container ends unexpectedly, or when SSH disconnects or signals the script.

## Recovery sequence

The EXIT trap and the watchdog use the same idempotent recovery routine.

1. Disable `sys.kindle.display` on a best-effort basis.
2. Stop Android after verifying its identity. If shutdown fails, retain the lock for retry and defer pixel restoration and native UI resume. Android may still own display and touch.
3. Write back the backup pixels, issue a full GC16 refresh, and delete the backup after success.
4. Verify identities and send SIGCONT to Xorg, then awesome. Attempt both and retain enough state for retry.
5. If pause was attempted, use `xrefresh` to request a native redraw.
6. Restore the original sleep-prevention setting.
7. After all steps succeed, mark `done`, remove the lock, and release the framework hold so it can clean up its cgroup and network.

If steps 3–6 fail, completed steps remain recorded, the lock stays in place, and the watchdog retries every 10 seconds up to six times. Device acceptance requires the owner to confirm that native Home responds to touch.

## Trial limitations

The earlier KOReader failure may have involved an hwtcon marker or panel state. Application-level restart was available as a fallback during the trial. Power-button behavior was unverified in this design, and powerd could attempt to draw a screensaver over the foreground session. The trial kept the device awake and used the deadline or host exit signal because there was no visible Android exit control yet.

## Offline regression

Run `sh android/tests/foreground-recovery-test.sh` on Linux without root. The test uses temporary processes for Xorg and awesome and stubs Android, panel, and power operations. It covers ordered and repeatable full recovery, retry after a failed Android stop, retry after a failed pixel restore, partial entry, and refusal to act on a stale session whose lock has changed ownership.
