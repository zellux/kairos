# OPT-072: Advance native progress from actual bootstrap milestones

- Type: launch feedback and bounded native redraw work.
- Status: installed; owner confirms advancing progress and no intermediate home; normal exit is corroborated by completed recovery markers.
- Date: 2026-10-30, America/Los_Angeles.
- Related commits: follows retained-caller implementation `284a110` (OPT-071).

## Observed problem

The owner sees the native progress bar remain near its starting position until Kairos opens. The pre-Android page was one fixed PNG with a one-sixth track. Android controls have a live milestone model, but that virtual View is not on the physical panel during the long native wait. The native page never consumed bootstrap stage changes. This was a missing native update path, not a justified elapsed-time estimate.

## Change

The canonical renderer now exports the unchanged full Start page plus two 1272 by 320 RGB bands for Prepare/Open, placed at physical y=760. They replace only the stage label, progress track and milestone nodes; the logo, wordmark and rest of the page remain intact. The native primary wrapper reads the atomically published reader stage, advances monotonically and redraws each observed milestone at most once. Duplicate delivery does not become a second renderer. Failed draws do not advance its local published step, and the existing startup failure/recovery path remains responsible for cancellation.

Prepare is published when the required Java services become ready, rather than waiting until controls initialization. The existing progress/property update moves to that milestone; it does not add a container entry. Open still follows the real application launch request. Fractions match the Android model: Start 1/6, Prepare 1/2, Open 5/6, followed by the application itself. Skipped intermediate stages remain allowed if startup advances between polls. There is no timer animation, invented percentage or minimum display delay.

Each changed band uses the installed FBInk CLI's supported image placement with GL16 and completion wait. No flash flag or screen clear is requested for milestone updates. GL16 availability/placement was checked in the actual installed FBInk help without drawing on the device. This does not establish physical refresh quality. The wrapper completes its last native update before acknowledging retained handoff, then stops drawing throughout Android reading/recovery. It cannot keep repainting over Android.

## Checks and packaged evidence

Five local tests pass with bundled Pillow: correct band dimensions/RGB and visibly increasing black track length; monotonic once-only stage dispatch; no invented update for missing stage; direct Open when intermediate stages were missed; and no published advancement on failed refresh with a successful retry. The exported images were visually inspected and the renderer's --check reproduces all three pixel rasters. The original full Start image remains byte-identical.

All eight real-bootstrap fixture tests pass locally, including the existing 21-container-entry assertion, required service failures, profile selection, no accidental WeRead installation and splash rejection. Only the position of the existing Prepare publication moves; guest service setup/readiness order remains unchanged. These fixture counts are not startup latency measurements or real-device progress observations.

| Host artifact | Bytes | SHA-256 |
|---|---:|---|
| reader-host-update.tgz | 164,798 | `fe601c29c2a3ea0e1d24aa0c9a96f0bf6d58d23433e2cdb5f44a05a1226a8673` |
| Prepare band | 18,315 | `002eaac66540532a4e5b31fab943e18295cba4792e2f569612ef3f101824414b` |
| Open band | 17,195 | `f6e6af4c1c76749cc61faa1c60fcdab40333bf5ecb45775f362454f880e8b8a1` |

The package is retained in ignored `android/private/kairos-startup-progress-candidate-20261030/package/`, with exactly the host archive and its outer checksum. All 57 payload hashes pass, including both added bands and all current Kindle shell scripts. The private parent BUILD.json identifies host source `fd36431` and retained-caller source `284a110`. It was initially undeployed; its later deployment and verified result are recorded below. No Android runtime/APK update, app data, font shipment, version increment or memory-admission change is included. Device native CPU/PSS, panel appearance, progress timing and total launch speed remain unmeasured.

## Pending validation and rollback

The additional reader-boot and reader-common transfers initially awaited authorization beyond the five-file scope. The owner subsequently authorized both files; the matching Linux integration now passes as recorded below. No unapproved transfer or new device deployment was attempted. At that offline checkpoint the last verified installed host was OPT-070 and no active session was changed. The later normal-exit deployment is recorded below.

Run `python3 -m unittest discover -s android/tests -p test_native_progress.py -v` with Pillow available, plus test_reader_profiles.py. Reproduce assets with the existing private build-input font through render-kairos-startup.py --font PATH --check. Raw local output and installed FBInk help remain under ignored `android/private/startup-progress-20261030/`.

After Linux recovery checks pass, install the complete 57-payload host kit only while stopped, retaining the complete prior kit. A rollback must also remove the two newly introduced band files; do not install only the new wrapper without its images or the retained-caller recovery protocol. Physical acceptance must observe both native milestone advances, absence of home repaint, normal reading, sleep/wake and final exit. Revert this complete progress change to restore a static native page, keeping its predecessor protocol consistent.

Final bundled-Python discovery passes all 81 portable cases, with 22 explicit platform/dependency skips, as separately scoped in [OPT-071](071-retained-native-startup.md). At that partial checkpoint, thirteen independent Linux native cases passed while the complete release transaction and boot-source integration still awaited the two-file authorization. The later matching integration is recorded below. Neither result accepts device progress behavior.

## Completed offline integration

With the authorized dependencies and parent-reaping fixture correction `a07ec9d`, all 84 applicable Linux Python cases and twelve shell recovery suites pass, including the eight actual-bootstrap fixtures with the unchanged 21-entry assertion. Full results and limits are recorded in [OPT-071](071-retained-native-startup.md); device progress updates and panel continuity are still unmeasured.

The one-off 55-to-57 payload installer retains the old full kit and explicitly removes the two introduced progress images on rollback. An unprivileged file-transaction fixture passes both normal installation and injected post-install-check failure: all old payload bytes/manifest return exactly, the new band files disappear, and a userdata sentinel remains unchanged. Native identity, power, ownership and locking operations are adapters in that local fixture; it is not a root/kernel/native UI test. Its private script/output are in `android/private/startup-progress-deploy-20261030/`. Device installation still requires normal exit, live SSH and the unchanged safeguards.

## Verified host installation, 2026-10-30

The owner confirmed normal Return to Kindle, Wi-Fi and SSH. The installer independently checked the stopped namespace, absence of reader/framework/foreground/display/home-ui/app/start locks, active native UI and the complete old manifest before mutation. Under the existing reader-request file lock, it backed up all 55 previous host payloads plus their manifest, then installed the complete 57-payload archive above with per-file atomic replacements and the manifest last. The only added paths are the two progress bands. Failure rollback restores the old kit and removes those introduced files; its normal/injected-failure file fixture passed before this device operation.

The detached device installer reports HOST_UPDATE_INSTALLED, source fd36431, payloads 57. All 57 installed manifest entries verify. Final read-only inspection confirms the six production scripts and both new bands match repository bytes, Android is stopped, native Xorg/window-manager processes are running, all session-layer locks are absent and preventScreenSaver stays 0. No runtime/APK/jar, system/data image, Library entry, user data or version metadata was changed. These state checks do not assert physical click/render behavior.

The 112,974-byte complete pre-install backup has SHA-256 `492c1905d5e4c99f629dbdc99764d9bc536f4adb5e7a84a402211bdfe1448ee2`. It is retained at `/var/local/kairos-host-update.nwElAj/host-before.tgz` on the device and in ignored `android/private/startup-progress-deploy-20261030/` on the Mac, where its checksum is verified. The same private directory retains installed-manifest output, final script/image hashes, power snapshots and RESULT.json. The candidate's BUILD.json now records deployed=true and links that deployment result. No rollback was needed.

The owner was invited to launch Kairos manually, observe staged native progress and absence of intermediate Kindle home, then exit and confirm responsive native home. No Android startup or physical takeover was initiated remotely by this installation. The first device phase sample and physical acceptance remain pending; do not report file verification or offline tests as observed UI success.

## Owner progress acceptance, session Quapoz

The owner confirms that the progress bar advances and no Kindle home appears during startup. The first manually initiated installed-protocol sample records native.progress.prepare at 78048.92 s, 14.05 s after native.startup.visible and 0.78 s after java.services.ready. Native handoff is acknowledged while the caller remains alive, followed by foreground.active at 78067.67 s. Raw phase values are preserved in [072-native-progress-device.tsv](data/072-native-progress-device.tsv). These are one uncontrolled session's host/driver markers, not physical completion timings or an A/B launch-speed measurement.

There is no native.progress.open marker in this sample: app.launch occurs after native.foreground.accepted, when the native wrapper has stopped drawing. The sample therefore independently confirms one native Prepare-band update and owner-observed advancement; it does not prove both native bands were displayed. Later stage presentation is owned by Android after the handoff. No artificial hold is added to force every intermediate native phase to appear.

The owner also reports normal exit, but the subsequent read-only audit still finds the same session reading, with no completed retained-protocol session among the latest four directories. That report is retained while the correlation is clarified in [OPT-071](071-retained-native-startup.md#owner-startup-acceptance-and-session-audit). Startup/progress acceptance is recorded separately from completed recovery telemetry and from untested sleep/cancel/long-session behavior. No extra foreground test was run remotely.

## Exit telemetry correlation completed

A later stopped-device inspection finds Quapoz native.retained, native.release and done markers with stopped state. Its foreground journal records display-off, android-stopped, pixels-restored, ui-resumed, ui-refreshed, power-restored and framework-released. This corroborates the owner-reported normal exit; the earlier reading snapshot was taken before its recovery completed. The raw read-only observation is private as `android/private/startup-optimization-20261030/previous-manual-recovery.log`. Startup/progress and normal exit are accepted for this manual trial; sleep/wake, cancellation and long-session acceptance are still separate.
