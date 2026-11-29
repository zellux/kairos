# Kairos launcher development

Current public version: unreleased 0.1 development train. The accepted app-manager checkpoint was installed and tested under the earlier 0.6 label; that number was a development label, not a release. Actual virtual install/cancel/update/private-data-retention/downgrade/uninstall, measured storage, rendered manager/launcher pages, launch-history process persistence and 16-entry recycled-row/trim regressions pass. The reboot-exposed alarm fallback is repaired and API-tested. The B2 slate/gold identity is installed with the accepted native-cover layout. Final native runtime/power/lock/cgroup recovery checks pass; physical management/USB and long suspend remain separate. See OPT-048/049/051/052. Older checkpoints below are retained as historical evidence.

The current [offline manager candidate](optimizations/manager-checkpoint-20261029.md) adds OPT-065–068 to the [owner/power candidate](optimizations/owner-checkpoint-20261029.md). Ten Java suites and 67 portable macOS tests pass, with 12 explicit platform/dependency skips. The corrected integrated Linux run passes all 79 tests, including the new deterministic cancellation regression; its original 77-of-78 failure is retained. All 38 runtime/55 host payloads verify, and the unchanged host retains the earlier twelve shell-suite results. This candidate has not been deployed or measured on the device. The rejected OPT-060 parser is excluded; public versioning remains 0.1. Earlier artifacts and results remain preserved in their own checkpoints.

The newer [startup-handoff candidate](optimizations/070-native-startup-handoff-gap.md) keeps the native waiting page through guest preflight and touch acquisition, then covers the final display handoff. Eleven focused Linux tests, 81 integrated Linux tests and twelve shell recovery suites pass. Its complete host kit has 55 verified payloads and was installed after a confirmed normal exit; the prepared manager runtime remains undeployed and the previously accepted installed runtime is unchanged. Both the original 6.16-second and repeated 8.59-second released-native intervals were observed on the old host scripts. Physical continuity of the installed fix remains pending.

The follow-up [retained native caller](optimizations/071-retained-native-startup.md) and [native milestone progress](optimizations/072-native-startup-progress.md) candidates address the remaining home repaint and static bar reported with the installed handoff fix. Matching offline validation passes 84 Linux cases and twelve recovery shell suites, with current portable progress/release tests recorded separately. The complete 57-payload host kit is now installed after confirmed normal exit, with every installed hash verified, Android stopped, native UI processes running and power unchanged. APK/runtime/data remain unchanged. The owner confirms advancing progress and no startup home repaint; the current session audit corroborates the retained protocol and native Prepare update. A later stopped-session audit now corroborates the reported normal exit with native release/done and ordered recovery markers.

## Development version policy

Keep versionName at 0.1 until an explicit release/versioning decision. Identify intermediate builds by Git commit and package checksum, not automatic version increments. Android versionCode stays at 6 because that internal value is already installed; resetting it to 1 would introduce a downgrade. Routine work does not increment either field without an actual installation/release requirement. Historical validation labels, signed artifacts and their checksums below remain unchanged so their evidence remains reproducible.

At the initial 0.1 metadata-correction checkpoint (`2546bd2`), the build and packaged inspection confirmed versionName 0.1 and versionCode 6; classes.dex was identical to the accepted 0.6 candidate. Only the Kairos APK and runtime checksum manifest changed, all 38 runtime and 55 host payload checksums passed, and host payloads were unchanged. That correction was not deployed. Subsequent code candidates retain 0.1 and have their own source/artifact identities in the checkpoints above; the device still retains its previously accepted build until an update.

Previous launcher status:  the branded, event-cached and RGB565 UI candidate and its Kindle Library entry are installed. Actual virtual home/menu rendering, package-event discovery, recycled-row selection, low-memory reload and final menu navigation/recovery pass. Earlier opening acknowledgement, cancellation, owner-death recovery, memory rejection and original WeRead-profile regressions also pass. Owner-observed physical Kairos entry/gesture/sleep acceptance is pending. The chronological checkpoints below retain earlier build-only and failed states.

## Intended daily use

Open Kairos in Kindle Library, select an installed application, then use the top-edge pull-down menu for Return to apps, Continue or Exit Kairos. Return to apps retains the Android session; Exit Kairos ends it, releases ownership and restores the native Kindle interface. The launcher initially lists user-installed launchable applications. Manage apps now provides USB APK installation/update, per-app details/storage and Android-confirmed uninstall; see the [user guide](app-management/user-guide.md) and [verified virtual workflow](optimizations/049-kairos-app-manager.md). Normal reading sessions require at least 384 MiB plus the unchanged host reserve; an insufficient-memory request fails before Android starts.

## Native entry consolidation

On 2026-10-29 the owner requested removal of the old standalone WeRead Library entry. Its ownership marker was verified, the Scriptlet was backed up outside documents and removed, and the native catalog contains zero rows for /mnt/us/documents/WeRead.sh. Kairos remains in Library. This did not uninstall WeRead or delete its data; both installed Android apps remain available through Kairos. Historical standalone-entry acceptance below is retained as earlier evidence.

## Second installed app

Orion Viewer 0.97.4 (official F-Droid ARMv7 build, code 2503) is installed alongside WeRead and remains installed after Android stops. The verified background trial covers actual Kairos discovery/reopen, Orion's rendered file browser, opening a synthetic PDF, PAGE 1 → PAGE 2 → PAGE 1 and return to the Kairos list within one guest instance. The corrected demonstration document is in Orion's private Download directory as kairos-reader-check.pdf. No runtime/host package update is required for this app installation. Physical Orion acceptance is pending; see the [per-app compatibility record](app-compatibility/orion-viewer.md). The later 0.4 app-manager checkpoint provides APK selection/installation UI.

## Startup screen release

The latest clean package set is `android/private/kairos-startup-release-20261029/`. The runtime is 7,668,177 bytes, SHA-256 `f22c8d190b2c35f26b939b6643c1125f8a59a826a6639946d93913e4d6658cc5`; the host is 66,501 bytes, SHA-256 `fb081a712681366c3c1579d71d4d7ce8f0605e1664c4fcd1e40aca2b968f5b8e`. Runtime UI source is `6b7bad5`, matching host/test source through `96c0db9`, with 38/51 manifest entries verified. The APK, accepted ART/boot/AOT and portrait Library cover are unchanged.

Kairos now displays a larger logo and serif wordmark, a thin monochrome progress track, three milestone nodes and a capsule Cancel. Actual bootstrap phases advance the display without percentage estimates, animation or a timed completion delay. It appears at the existing controls/display handoff; earlier Android boot waiting is unchanged. Actual virtual View stages, Continue, cancellation and recovery passed. The owner still needs to review physical startup appearance. [OPT-046](optimizations/046-kairos-startup-progress.md) separates natural boot timings, diagnostic previews, package identities and limitations.

## Native cover proportions

The prior cover-layout package set is `android/private/kairos-cover-layout-release-20261029/`, pairing the unchanged UI runtime with the 65,785-byte host package, SHA-256 `e8cfe0d9450b67a851eeb1c91be897a57c86fb3e048c4016311b301084f97fdd` (source through `7cf087d`). All 50 host entries verify. The native cover now follows WeRead's portrait frame, margins and bottom name; the folded-page mark scales uniformly. Both images remain 300 by 400 and share the same strong-ink outer bounds. The Android logo resource is unchanged. The installed Scriptlet and native catalog resolve to `/mnt/us/android/kairos-icon-14085c138a41b3f0.png`. Owner-visible comparison is pending; [OPT-045](optimizations/045-kairos-native-cover-layout.md) records geometry, packaging and deployment. Earlier host checkpoints below are retained for reference.

## Native Library cover hotfix

The prior cache-fix package set is `android/private/kairos-cover-release-20261029/`. Runtime-update.tgz is unchanged from the UI candidate below. The host-only update is 60,788 bytes, SHA-256 `d069d21c9ff4d961026ecf11d9d365c3e98f3b326634778437a7f761acf5ce2a`, source through `416aece`, with 50 verified manifest entries. The previous UI host kit is retained below as its own checkpoint.

The owner reported the old native Library cover despite the updated PNG. The exporter/packager now give each PNG a content-versioned native path, and the installer modifies an existing owned Scriptlet in place so native indexing can replace its old metadata. Both the installed entry and the catalog now reference `/mnt/us/android/kairos-icon-ea9df7e10e68d4e2.png`. The original PNG bytes and Android runtime did not change. Device file/catalog checks pass; on 2026-10-29 the owner confirmed the new folded-page K is visible in native Library. [OPT-044](optimizations/044-kairos-native-cover-key.md) records the failed automatic refresh and the fix.

## Current UI candidate packages

The clean local directory `android/private/kairos-ui-release-20261029/` contains only these four package/checksum files. Runtime and host source correspond to `06b5719` (UI implementation `bfc3ddd`, catalog `c30a133`, window formats `79b1f40`); later commits record results without changing those artifacts.

| Package | Bytes | SHA-256 |
|---|---:|---|
| runtime-update.tgz | 7666530 | 7f502929dfca0ed2d5fe77f272e7ca15aa7840fc6390895defdc2446d8706eca |
| reader-host-update.tgz | 60428 | 417ecd4616d05d5026e08dc631431d8150e8602e7c216791afbab2f742f00fb5 |

The installed APK is version 0.2/code 2, 18,906 bytes, SHA-256 `e68ff032669fd5103893b377f050db1ad44611e2747abd738c15460541e8f7bc`, with 18 defined classes verified in the packaged DEX. Controls jar SHA-256 is `a460f90ec754d4f318d555d56a0cb8e71bd4e37273ffa3287713d9e2fcfab2d3`; rebuilt virtual input helper SHA-256 is `3cecc746005d4840741fca719569f87ad3f5b49af6392f8402eded43084c95d0`. All 38 runtime and 49 host manifest entries verify. The runtime preserves the accepted ART hash, paired boot/AOT, original signed WeRead and data image. Fixture APKs, private images and user data are absent from both archives.

Kairos now has a shared folded-page K on the Android home, controls menu, framework starting resource, APK and native Library asset. Native PNG SHA-256 is `ea9df7e10e68d4e2e8e37f8b33b55ebafd0f7bcc9c3302343fbbc55011a388df`. The owned Kairos entry was refreshed after normal recovery; both owned Scriptlets and host checksums match. Actual Library appearance and physical Kairos acceptance remain deferred.

The catalog retains valid snapshots across normal resumes and invalidates them on package/configuration events. A ListView recycles visible rows; a paused-home memory trim releases its snapshot and row pool. Three Settings/home returns changed from three queries/new rows to zero. A 15-entry disposable test verified real install/update/disable/enable/uninstall, long-label wrapping, nine total rows created through scrolling, correct Fixture12 selection, and safe reload after an actual background trim. The fixture was removed. Heavy WeRead memory pressure can still reclaim the launcher: final navigation correctly recreated it and re-queried instead of returning a nonexistent cache. See [OPT-041](optimizations/041-kairos-catalog-reuse.md).

Home/menu producer buffer capacity is halved by RGB565. With two home buffers and one menu buffer, measured requested backing capacity drops by 12,943,872 bytes (12.344 MiB). Matched private images preserve geometry and text with small edge quantization differences. Whole-runtime peak still reaches the unchanged 384 MiB limit; no total-peak, cold-start or physical-refresh speedup is claimed. See [OPT-042](optimizations/042-kairos-home-branding.md) and [OPT-043](optimizations/043-kairos-opaque-buffers.md).

Final installed-package trial `ui-profile-final-navigation.WBPaqW` selected WeRead, exercised Continue, returned to the byte-identical home raster through Return to apps and exited through Return to Kindle, keeping one Android instance. Actual reader content is visible in the continued capture; the earlier reading capture still showed loading and is retained as partial evidence, not a second accepted content frame or timing sample. Menus were opened through the existing root diagnostic property and actions used virtual input. This does not accept a physical top-edge gesture. The cgroup peaked at 402,653,184 bytes, failcnt 16,829, OOM kills zero; Android reclaimed the hidden launcher under pressure. Native processes, power setting 0, lock release and the stopped runtime were verified afterwards. Initial cold waits and comments remain performance limits.

## Previous clean candidate packages

The earlier clean local directory `android/private/kairos-release-20261029/` retains these packages and their external SHA-256 files, with no debug images or user data. Rebuild with the runtime/host packagers; install the runtime only while stopped, then verify host files and the owned entry as described below. Those earlier runtime and host artifacts correspond to `55856cc` and `74c3c57`, respectively; they are preserved as the previous checkpoint.

| Package | Bytes | SHA-256 |
|---|---:|---|
| runtime-update.tgz | 7657470 | f743163e7da5e1190c242c3e99dd262f146361036a6743eddfd78351f21545e8 |
| reader-host-update.tgz | 55758 | 45f3e03c12b3de4f0c3fa5c8c54371ee5afdb7e6db13a4c11463cedf9c48edf1 |

## Installed-app list (2026-10-29)

The initial APK is `org.kairos.launcher`, displayed as Kairos. It uses Android 25 public APIs and a software-rendered, full-screen white application list. No network, storage or privileged application permissions are requested. The existing root session controls continue to own physical input, sleep/wake and explicit return to Kindle.

The list resolves enabled, exported MAIN/LAUNCHER activities for installed user applications, excluding Kairos and stock system tools. Activities requiring an unavailable caller permission are omitted. Labels are localized by PackageManager, sorted using the current locale, and de-duplicated by component. Package discovery happens off the UI thread and refreshes on resume. Each app opens in its own task; Kairos is single-task so a later return can reuse its list. Missing or inaccessible activities report an error and offer a refresh. Back does not silently close the launcher or end the Android session.

Validation: the manifest parses, `git diff --check` passes, and the Android 7 build target `Kairos` completed successfully in 27 seconds on the existing build host. This checkpoint only establishes that the APK builds; shared-session bootstrap, pull-down return, Kindle Library publication and real-device behavior are not yet accepted. No startup or switching speed improvement has been measured.

APK installation management is outside this first checkpoint. See the [shared-session design](multi-app-plan.md).

## Shared-session integration (2026-10-29)

`android-reader.sh start kairos` selects Kairos; omitting the second argument retains the WeRead profile. The request records the profile before the detached owner starts. Kairos boots the same memory-budgeted Android framework, launches its list and reclaims the stock Android home after Kairos is on top. It neither stages nor installs the WeRead APK. Existing installed apps and their data remain in the shared private data image.

In Kairos sessions, the top-edge menu offers Return to apps, Continue and Return to Kindle. Return to apps starts the existing Kairos task through ActivityManager from the controls worker without stopping the framework or running a shell command. Navigation failure leaves the menu and explicit exit available. Continue dismisses the overlay. Return to Kindle uses the existing complete, ordered session recovery. WeRead-profile sessions retain their two-button menu and original launch/content-readiness behavior.

The host's existing `app.ready`/`reading` markers mean the Kairos list is ready in this profile, not that WeRead content has loaded. Record the profile when comparing startup measurements. Individual app cold starts and process retention are still separate from framework reuse.

Validation: Android 7 compilation of `kindle_reader_controls`, `kindle_framework_probe` and `ramdisk` passed in 18 seconds. Five fixture-driven executions of the actual bootstrap verify Kairos routing without a staged WeRead APK, rejection of a missing Kairos package, the preserved WeRead installation path, rejection of splash-only readiness and fail-closed unknown profiles. The init contract, shell syntax and Linux reader lease/recovery and power regressions pass. Device shared-session and menu acceptance remain pending.

## Release and Kindle entry (2026-10-29)

The incremental runtime kit now includes `system/app/Kairos/Kairos.apk`. The host kit includes an owned Kairos Scriptlet and a monochrome K icon. `android-install-reader.sh check kairos` checks the stopped runtime for the launcher APK; `install kairos` publishes `/mnt/us/documents/Kairos.sh` through the native indexed view; `uninstall kairos` removes only its owned entry after normal session recovery. Existing default WeRead installation/removal commands remain available and use their original entry marker.

The runtime installer explicitly uses umask 022 so a new system APK stays readable by the guest package scanner even after a restrictive caller. Updates retain the existing system-image backup, data image, signed WeRead APK and paired boot/AOT artifacts.

Validation: packaged host/runtime manifests verify all 47/38 file checksums. The Kairos APK is 4,964 bytes with SHA-256 `c119cd5592c11bdb5f5da8eaed9f4a877e7b6f73ceb24b939811db5b9f0c13a4`, and the runtime archive carries it with mode 0644. Its compiled manifest contains the Kairos label. The runtime archive retains the accepted ART SHA-256 `2ae4f02ffb26373255a6c8074881a56316dbaff2b7956bc2c1b8a49d99a69a19` and contains neither boot images nor app data. Shell syntax, init checks, archive checksums and icon inspection pass. These are release preparation checks, not a claim of device deployment or physical acceptance.

## First headless failure: empty packaged DEX (2026-10-29)

Candidate session `duKj12` booted the framework and requested Kairos, but the Activity failed with ClassNotFoundException. The APK had a valid manifest and checksum yet its DEX was only 140 bytes with no class definitions. Android N's default shrinking path omitted this resource-free app's manifest keep rules. This demonstrates why successful compilation and archive checksums alone were insufficient.

The headless request reached controls at 28.74 s and launch request at 32.71 s, but no Kairos content was accepted. A normal stop completed recovery in 1.78 s; physical frames stayed disabled, host touch was not exposed and the original preventScreenSaver value was restored to 0. This failed attempt is not a launcher startup latency measurement.

The repair disables shrinking for this tiny app. The runtime packager now inspects actual DEX class definitions and refuses an APK without `org.kairos.launcher.LauncherActivity`; a string reference alone is insufficient. The verifier rejects the actual broken APK and accepts the repaired APK with nine class definitions. Recompilation passed in 14 seconds. The repaired APK is 10,562 bytes with SHA-256 `39f6cfed4b6326060efce5b2af705f7cb27dbe5cd988401bb9b8695019d883d9`; device retest is pending at this checkpoint.

## Headless navigation and recovery (2026-10-29)

The repaired candidate is installed and the owned Kairos Library entry is published. Virtual-screen trials verify its visible installed-app list, launch of WeRead content, return to the identical list raster, repeated recovery of the reader page within the same Android instance, menu exit and full cleanup. Kairos window readiness was 33.40 / 34.13 s in the two navigation attempts. A warm repeated reader capture still showed the list at 6.15 s and showed the reader at 13.24 s; Activity/window focus alone is not rendering completion. Rendering delay remains a usability issue, and these observations do not establish an exact switch latency.

Profile-aware public smoke commands now support `--headless cancel kairos` and `--headless owner-death kairos`; both passed with duplicate starts idempotent, all owned locks/cgroups released and original power restored. The real Kindle panel/touch were never acquired. Physical Kairos entry, gestures, sleep/wake and owner acceptance remain pending. All failed/partial observations, anonymous data and resource limits are retained separately in [OPT-038](optimizations/038-kairos-shared-session.md).

## Opening acknowledgement and memory guard (2026-10-29)

The current APK draws an Opening message before app handoff and disables further app selection until resume/failure. Its SHA-256 is `67427dade233a6dc5d746f3bcf6f9532744169eb04375632028eb48e68b982ac` (11,601 bytes, 11 defined classes). Trial `QLgbeh` visually verified the acknowledgement, the identical restored list, two selections/handoffs, the repeated reader page, unchanged Android instance and normal exit with zero OOM. The launcher window was ready at 32.19 s; the repeated opening image was captured at 3.67 s and the eventual reader image at 17.69 s, including diagnostic waits. These are not precise physical latency measurements. [OPT-039](optimizations/039-kairos-launch-feedback.md) retains the separate earlier 320 MiB failure.

Normal Kairos/WeRead sessions now require at least 384 MiB plus the existing 64 MiB host reserve. Insufficient headroom is rejected before creating Android; the generic framework diagnostics retain their 320 MiB option. Active-session OOM or unavailable OOM status triggers normal recovery. Explicit 320 MiB rejection, a supported-budget Kairos loop and the original WeRead profile all passed on device. [OPT-040](optimizations/040-reader-memory-guard.md) records boundaries, raw data and remaining limits.

The current runtime, host checksums and both owned Library entries verify. Android is stopped after the background trials, all session locks are gone, preventScreenSaver is 0 and native Xorg/window-manager processes are running. Physical Kairos Library launch, top-edge gestures and sleep/wake still require owner-observed acceptance. APK installation UI is not implemented in this first launcher version.
