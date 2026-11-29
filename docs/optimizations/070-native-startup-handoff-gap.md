# OPT-070: Prepare foreground ownership before releasing native startup

- Type: startup continuity and handoff ordering.
- Status: Linux handoff/integration/recovery checks pass; complete host kit installed and verified; physical startup acceptance pending.
- Date: 2026-10-29, America/Los_Angeles.
- Related commits: follows `abc34d1`; implementation and this record are committed together.

## Observed problem and baseline

The owner reports the progress page returning to Kindle home midway through startup, then returning to Kairos after several seconds. Read-only inspection of the existing session `fqUZWD` found native.startup.release at monotonic 22168.82 s and foreground.active at 22174.98 s: a 6.16 s release-to-first-submitted-frame interval. Controls became ready at 22168.18 s; app.launch was 22172.65 s and app.ready was 22176.11 s. The session reached reading normally; the journal records complete foreground acquisition, not a reproduced application crash.

This is one observed production session, not a matched latency benchmark. Foreground.active means the first reported Android frame reached the submission counter, not physical panel completion or the final application page. The successful read-only tool observations are preserved privately in `android/private/native-handoff-gap-20261029/observed-session.txt`. A later attempt to fetch installed source hashes timed out; its empty output is not a successful source-identity check. No session was started, stopped or otherwise modified for diagnosis.

## Change

The old native wrapper released as soon as controls were ready. The owner waited for that wrapper and its launcher to disappear before even starting the foreground worker. Its guest/preflight queries and touch acquisition therefore ran while the native launcher had already redrawn home.

The owner now starts foreground preflight while the native waiting page is still visible. The existing foreground transaction, with its recovery trap and journal already established, validates the guest and acquires exclusive Android input before publishing native.foreground.ready. Only then does the native wrapper release. The foreground worker waits for the existing native.handoff marker and both exact PID/start-time identities to disappear, retaining protection against a late native launcher redraw. Its monotonic wait is bounded at 30 seconds, with a 50 ms polling tick and one-second fallback if BusyBox lacks usleep. It continues checking the reader lease and native caller before release.

After pausing native UI and saving the original pixels, the foreground worker redraws the native startup image before enabling Android display. This covers the remaining guest wake/display setup. The original pixels are captured first for rollback. The handoff phases native.foreground.prepared, native.foreground.released and native.startup.covered distinguish these boundaries in future logs. This removes the long preflight gap from the released-native interval; it does not establish zero physical flashes or faster total boot. A brief native repaint at actual release may still be visible and needs panel observation.

No new persistent native process is retained during reading. Native ownership signals, recovery ordering, memory admission, power policy, Android runtime, application code, data and version numbers remain unchanged. SSH/headless or ordinary non-native starts keep their existing path. Install the complete matching host kit: an old owner waiting for release and a new wrapper waiting for foreground preparation would deadlock until watchdog recovery. Partial host-script updates are unsupported.

## Verification and pending work

All four modified shell scripts pass individual shell syntax checks. The expanded Linux-specific native fixture covers the retained page while only controls are ready, duplicate delivery, ordinary sessions, abandonment, waiting for both native identities, cancellation, pre-release native loss and malformed metadata. A complete foreground-flow fixture executes the real foreground script with private namespace/native-I/O adapters: input preparation must precede native release, pause must wait for both identities to exit, and saved pixels/cover must precede display enable and recovery. No hardware I/O or root operation is performed by that fixture. Its independent watchdog is replaced at its boundary and is not accepted by this test.

Local macOS discovery passes 70 portable tests and explicitly skips nineteen Linux/dependency cases (eleven native-startup, seven owner and one BusyBox-dependent test). The local run is retained as `android/private/native-handoff-gap-20261029/python-macos-expanded.log`; skips are not protocol verification. The failure-path flow fixture additionally requires recovery without display enable if the cover render fails.

Automatic approval initially rejected uploading these four production scripts plus the focused test to the existing build host because the earlier explicit authorization covered only another single test file. No upload occurred on that attempt. On 2026-10-30 the owner explicitly authorized these exact five files and their offline execution; the targeted transfer completed and their hashes matched the committed source. Local macOS discovery explicitly skips the Linux/procfs fixtures rather than simulating their identity checks. The prior candidate's 79-test Linux result is historical; the new results below independently exercise this protocol.

At the offline checkpoint, device deployment, the new startup interval, screensaver/cancel behavior during the new wait, physical continuity and normal return acceptance remained pending. The active device session was left unchanged then. The later host-only deployment is recorded below; physical acceptance is still separate. Do not install a host update over an active reading session or weaken the existing native recovery/memory safeguards to run a test.

## Reproduction and rollback

Run `python3 -m unittest discover -s android/tests -p test_native_startup.py -v` on Linux, then the complete Python and unprivileged shell suites. Package the full matching host kit and verify every manifest entry. When a stopped device and physical observation are available, compare the new phase boundaries, exercise startup cancellation and sleep, and confirm return to native home. Keep panel observations separate from frame counters.

Revert this complete protocol change and repackage all host scripts to restore the controls-ready release. Do not revert or deploy individual protocol participants in isolation. Preserve the accepted runtime and app data; no Android APK/jar rebuild is required for this host-only fix.

## Authorized offline validation, 2026-10-30

Implementation `6bf4a7c` passes all eleven focused native-startup tests in 5.890 s. Both complete foreground-flow cases pass: normal acquisition/release/cover/display ordering and cover-render failure reaching recovery before Android display is enabled. The same implementation passes 81 integrated Linux Python tests in 36.248 s and all twelve existing unprivileged shell suites, including native identity/handoff, display/input recovery, native pause/resume, sleep/wake, lease cancellation, stale process protection and ordered retry recovery.

The Linux integration deliberately excludes the old UI-memory module in the existing host fixture tree. OPT-069 was a separate local-only change and was not among the five authorized source transfers. Its current eight focused tests pass separately on macOS; no stale host result is attributed to the new tool. Previously documented unused namespace/catalog fixture copies remain outside these offline execution paths. These are host fixtures with private I/O adapters, not a booted Android VM or physical panel acceptance.

Test commit `5e1120c` adds a separate real-time deadline case, which subsequently passes in 29.086 s. Its owner, native launcher and shell sleepers all live for 60 seconds; the production handoff wait fails within its integer-uptime 30-second deadline while all three remain alive. Neither a handoff marker nor an exit request is created, and no native process is signalled. The test asserts a bounded 28–35 s elapsed interval; its suite duration is not a device latency measurement. This is one additional execution after the 81-test integration run, not a claimed 82-test integrated run. Preserve `native-deadline-linux.log` and the updated `transferred-source-with-deadline.sha256` separately.

Raw logs are retained in ignored `android/private/native-handoff-gap-20261030/native-handoff-linux.log`, `full-linux.log` and `ui-memory-macos.log`. Source-transfer hashes are in `transferred-source.sha256`. The earlier blocked upload and original physical symptom remain preserved rather than being counted as successful runs.

## Prepared matching package

Package-only directory: ignored `android/private/kairos-handoff-candidate-20261030/package/`. It contains exactly four archive/checksum files, with private BUILD.json and the extracted verification APK outside that directory. Host source is `6bf4a7c`; runtime source remains `ae6538e`, verified by gate `7f32ada`. This complete pair was undeployed when prepared. The later deployment below installs only the full host archive; its runtime/APK remain undeployed. Public versionName remains 0.1 with versionCode 6 in the prepared runtime, without a routine bump.

| Artifact | Bytes | SHA-256 |
|---|---:|---|
| reader-host-update.tgz | 134,167 | `d0e4071d42d8bcb607c03051d0318efa915522e907344fb94ee275e101e66c86` |
| runtime-update.tgz, reused unchanged | 7,686,791 | `fcbed37e2f1cc8dfabf13dd75055f8ca375632b54b536942342b7e37bbdab7d7` |
| Kairos.apk within runtime, unchanged | 38,092 | `00edc116f97efd938736b5e74739461635c86162b7e37670153c3e3a0ab6de8f` |

Both external checksums and all 55 host/38 runtime payload hashes pass. Runtime bytes exactly match the manager candidate; its APK still has 58 verified definitions. Host member sets are unchanged, and all packaged Kindle scripts match the worktree. Only android-foreground-test.sh, android-kairos-native-start.sh, android-native-startup-common.sh, android-reader-session.sh and READER_SHA256SUMS differ from that earlier host archive. Test fixtures, logs, user data and screenshots are absent. Deployment must install the complete host kit while stopped; the offline authorization does not authorize installation or interrupting the existing device session.

## Host-only deployment, 2026-10-30

The owner reported the intermediate home-screen transition again. Read-only device inspection confirmed the four handoff scripts were still the old installed versions, rather than the prepared `6bf4a7c` fix. Session `gIP5pf` was reading successfully: native release 30518.62 s, foreground.active 30527.21 s, an 8.59 s interval. This is another unfixed-session observation, not evidence that the new protocol failed. Both raw observations remain in [070-native-handoff-observed.tsv](data/070-native-handoff-observed.tsv); different runs are not a controlled A/B and must not be pooled into a speedup claim.

After the owner confirmed a normal Return to Kindle, the installer rechecked the stopped container, absence of reader/framework/foreground/display/home-ui/app/start locks, active native UI and the old manifest. It held the existing reader-request file lock during replacement. The complete 55-payload host archive above was backed up and installed, with per-file atomic replacement, the manifest last, and a failure trap retaining/restoring the old kit. Old and new payload filename sets matched before mutation. No partial protocol update or active-session overwrite was performed.

All 55 installed payload hashes pass. The four installed protocol scripts match `6bf4a7c`; all installed shell scripts pass syntax checks. Final inspection finds Android stopped, no session-layer locks, native Xorg/window-manager processes running and preventScreenSaver unchanged at 0. These process/state checks do not establish physical display/touch acceptance. No runtime archive, Android APK, jar, image, app data or Library entry was updated; the earlier accepted installed Android runtime remains intact. The prepared 0.1 runtime in the package directory is still a separate undeployed artifact.

The 112,119-byte pre-install host backup has SHA-256 `1a5ff31557d6dbb3d636dcc1861ad48b47af157f78dad904eb14a8ffd2e31eb8`. It is retained privately on the device under `/var/local/kairos-host-update.YqjWwc/host-before.tgz` and on the Mac in ignored `android/private/native-handoff-deploy-20261030/`. The local backup checksum is verified. That directory also retains installation/manifest output, before/after power values, final installed hashes and RESULT.json. No rollback was needed.

The owner was invited to open Kairos normally and observe the startup transition. No Android session or physical takeover was started remotely by this deployment. A new-protocol device timing, actual continuity, startup cancel/sleep and normal return remain pending until an observed run; do not report the offline checks or successful file installation as a completed physical fix.

## Subsequent owner observation

The owner reports a remaining brief native-home repaint and a stationary native progress bar. Session s6dTv6 contains the new protocol phases, confirming this observation used the installed fix. Its native release-to-cover interval is 1.89 s; physical zero-flash acceptance did not pass. [OPT-071](071-retained-native-startup.md) addresses the remaining upstream child-exit repaint with a different caller-lifetime protocol. Keep the preceding checks and baseline runs as historical evidence, not a claim that the reported symptom was eliminated.
