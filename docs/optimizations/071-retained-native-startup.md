# OPT-071: Retain the native caller until foreground recovery completes

- Type: startup continuity and native caller lifetime.
- Status: installed; owner confirms no startup home repaint; normal exit is now corroborated by completed recovery markers.
- Date: 2026-10-30, America/Los_Angeles.
- Related commits: follows installed OPT-070 (`6bf4a7c`, deployment `1658acb`).

## Remaining observed problem

The owner still sees Kindle home briefly during startup with OPT-070 installed. Session s6dTv6 confirms the new protocol ran: native.foreground.prepared 73009.60 s, native.startup.release 73010.32 s, native.foreground.released 73011.54 s, native.startup.covered 73012.21 s and foreground.active 73016.15 s. Its release-to-cover interval is 1.89 s. This is a single uncontrolled observation with physical feedback, not a matched startup benchmark or panel-completion measurement. Raw phase/journal output is private in `android/private/startup-progress-20261030/observed-startup.log`.

The prior change moved preflight earlier and covered the final wait, but still intentionally returned from the native Scriptlet during startup. [SH_Integration's launcher](https://github.com/KindleModding/sh_integration/blob/master/launcher/main.c) waits for its child, then requests its native app stop and executes xrefresh. Waiting for that teardown to finish cannot prevent its intermediate home repaint. The previous result is retained as partial improvement rather than zero-flash acceptance.

## Change

The primary native Scriptlet now acknowledges prepared foreground ownership with native.retained plus native.handoff while keeping itself and its native launcher alive. The foreground guard requires both exact live PID/start-time identities for this explicit protocol, then pauses the native UI through the existing journaled transaction. It no longer waits for native app closure or repaints the full startup image on that path. Legacy handoffs without native.retained retain the old dead-identity wait and cover behavior. A duplicate native delivery does not replace ownership or become another retained caller.

An exit request revokes the reading lease before recovery is finished. The retained wrapper therefore waits for native.release or completed reader state, rather than exiting on that lease transition. Owner loss requests recovery but continues holding the native caller. The live owner detects a lost retained launcher/shell and ends the reading session through its existing recovery trap.

Reader recovery permits native.release only after the foreground layer has completed recovery. It waits up to ten integer-uptime seconds for the recorded shell to exit before requesting native home. This lets the upstream launcher's child wait finish with native UI already restored, avoiding an app-manager call while its native caller is still waiting for the child. A failed release remains retryable. Existing watchdogs, PID/boot/lease checks and ordered foreground/framework recovery remain in force.

The already-running native caller processes now remain resident for the reading session. No new persistent process is spawned for this protocol, but this retains memory that OPT-070 released; actual native PSS and sleep/wake behavior require device observation. The retained wrapper has a one-second recovery wait, and the owner adds retained-caller identity checks in its existing loop; their steady-reading CPU/battery cost is unmeasured. Memory admission and the 384 MiB minimum plus 64 MiB reserve are unchanged. No Android APK, jar, app data, version or global VM setting changes.

## Verification and limits

Six portable tests execute the actual release/wait functions using private uptime, process identity and native-path adapters. They verify ordinary sessions remain unaffected, incomplete foreground recovery cannot publish release, successful release waits for the shell, a simulated ten-second deadline leaves the shell untouched, reading cancellation does not release early, and owner loss requests recovery without dropping the wait. These do not verify Linux procfs identity or physical restoration.

The Linux-specific native fixture is updated for live retained handoff, duplicate delivery, cancellation, legacy teardown, loss detection and a complete foreground/release transaction. At the initial candidate checkpoint, complete Linux execution awaited additional reader-common transfer authorization beyond the earlier five-file scope. The later authorization and complete result are recorded below. At that candidate checkpoint nothing had been installed and the device retained OPT-070. The later verified installation is recorded below.

## Reproduction and rollback

Run `python3 -m unittest discover -s android/tests -p test_native_release.py -v` locally and test_native_startup.py on Linux, followed by owner/recovery regression suites. Before installation, package and verify the complete matching host kit; never mix this wrapper with an older reader recovery that cannot release it. Keep the prior full host kit as rollback and require a normally stopped device. Physical acceptance must cover uninterrupted startup, reading, sleep/wake, cancellation and final native return with no residual wrapper/session locks. Revert this complete protocol change, not individual participants, to restore OPT-070.

## Authorized partial Linux execution

The five previously authorized files were updated in the existing Linux fixture tree. Thirteen native-startup cases pass in 37.508 s, including the real handoff deadline, live retained identities, duplicate delivery, reading-exit retention, cancellation, loss before release and legacy cover failure. The complete retained foreground/release transaction is deliberately excluded because it requires the new reader-common source, whose transfer authorization is pending. That partial-run fixture still had the dependency's old version and was not a complete candidate integration. It was later completed with the separately authorized dependency, as recorded below. Raw output remains in `android/private/startup-progress-20261030/authorized-native-subset-linux.log`.

The final local discovery with bundled Pillow executes 103 cases: 81 pass and 22 explicitly skip (fourteen Linux native-startup, seven Linux owner and one BusyBox-dependent case). This covers the six portable release/wait checks, five progress/raster checks and eight real-bootstrap fixtures; it does not substitute for the omitted Linux transaction. Raw output is `final-portable-tests.log` in the same private directory. No new candidate is installed on the Kindle.

## Complete-transaction fixture correction

The owner subsequently authorized reader-common and reader-boot transfers. The first complete fourteen-case Linux run retained one failure in the retained foreground/release case (`complete-native-linux.log`, 47.701 s). The fixture's Python parent called native.wait only after reader_release_native returned; an exited but unreaped child can retain its procfs PID/start identity, making that fixture ordering unlike SH_Integration's concurrent waitpid. The real launcher waits for and reaps its child while release is in progress.

The fixture now performs that bounded parent wait concurrently, then requires both successful production release and a reaped exit status of zero. Production identity, timeout and recovery checks are unchanged. The corrected complete transaction passes independently in 2.087 s; output is retained as `android/private/startup-progress-20261030/complete-native-release-reaped-linux.log`. The original failure remains preserved. Full matching integration is run separately after this focused correction; do not count the earlier failed cohort as accepted.

## Matching Linux integration after authorization

After the owner explicitly authorized the two additional source files, the build-host fixture was completed with current reader-common and reader-boot. With test correction `a07ec9d`, all 84 applicable integrated Linux Python cases pass in 68.906 s, including all fourteen native cases and the complete retained foreground/release transaction. All twelve unprivileged shell suites pass in the same run. The seven transferred production/test source hashes match the current worktree. Raw output and source attestations remain in `android/private/startup-progress-20261030/full-linux-reaped.log`.

The integration excludes the stale local-only UI-memory module already documented in earlier checkpoints. The current UI-memory eight tests, native-progress five tests and native-release six portable tests have separate local evidence; none of those three new/local modules was transferred to produce the Linux count. Do not add overlapping test counts or attribute a stale host copy to current source. Host kernel PID/start-time, file locks and timeouts are real where the fixtures exercise them; Android, framebuffer/input/native process discovery and recovery adapters are still substituted. This is not physical-device acceptance.

The current Kindle SSH check timed out (`predeployment-device-state.log`); no new host kit was installed. A normal stopped device and online SSH are still required. The prior installed OPT-070 remains the last verified device payload until a later deployment entry explicitly records otherwise.

## Verified host installation, 2026-10-30

After the owner confirmed normal return to Kindle home and live Wi-Fi/SSH, stopped-container, empty session-layer locks, native process and existing-manifest checks passed. The complete matching 57-payload host kit at `fd36431`, including this retained-caller protocol from `284a110`, was installed under the existing reader-request lock with the manifest last. All 57 installed payload hashes pass, and the six installed production script hashes match the offline-tested sources. Android remains stopped; native UI processes are running, all session-layer locks are absent and preventScreenSaver remains 0. No Android APK, jar, system/data image or user data was updated.

Full archive/rollback details are in the [OPT-072 deployment entry](072-native-startup-progress.md#verified-host-installation-2026-10-30). The owner was invited to open Kairos normally, observe startup/progress, then exit through Return to Kindle and confirm native interaction. No foreground session was started remotely. Those physical observations and the first real retained-caller recovery remain pending; installation and process checks do not establish them.

## Owner startup acceptance and session audit

The owner reports that progress advances, startup no longer exposes Kindle home, and exit is normal. Read-only session Quapoz confirms native.startup.retained at 78064.27 s and native.foreground.accepted at 78064.32 s. The foreground journal reaches display-on without the former native-release/home-cover path. This corroborates use of the installed retained protocol; absence of a visible home repaint is the owner's direct observation, not inferred from timing markers.

The same audit still finds Quapoz reading with Android running and no native.release/done marker. The four most recent session directories contain no completed retained-protocol session. Native UI processes being paused is expected during that active Android session; a stopped-native-UI preflight check is not applicable there. A concise owner clarification is pending to correlate the reported normal exit with the current reading state. No stop, recovery, power change or new launch was initiated for this audit. Record startup acceptance now; do not invent an independently verified completed recovery or residual-lock failure from this snapshot.

One numeric PSS snapshot of the two exact retained native identities measures 254 KiB for the launcher and 196 KiB for its shell, retained in [071-retained-caller-pss.tsv](data/071-retained-caller-pss.tsv). Their 450 KiB sum is not total native caller-subtree memory, peak memory, an isolated retained-versus-released delta, CPU cost or battery impact. No other mappings/paths were exported. The raw phase/recovery and numeric memory observations are private under `android/private/startup-progress-deploy-20261030/` as accepted-manual-session.log, accepted-recent-sessions.log and retained-caller-memory.log. Sleep/wake, startup cancellation and long reading remain outside this acceptance sample.

## Exit telemetry correlation completed

A later stopped-device inspection finds Quapoz native.retained, native.release and done markers with stopped state. Its foreground journal records display-off, android-stopped, pixels-restored, ui-resumed, ui-refreshed, power-restored and framework-released. This corroborates the owner-reported normal exit; the earlier reading snapshot was taken before its recovery completed. The raw read-only observation is private as `android/private/startup-optimization-20261030/previous-manual-recovery.log`. Startup/progress and normal exit are accepted for this manual trial; sleep/wake, cancellation and long-session acceptance are still separate.
