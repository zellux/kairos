# OPT-049: Kairos application management

- Type: application lifecycle and storage UI.
- Status: 0.6 installed; full installer workflow, measured storage, rendered pages, process-persistent launch history and expanded-row catalog/recovery pass. Physical USB/e-ink acceptance remains separate.
- Date: 2026-10-29, America/Los_Angeles.

## Scope and behavior

The launcher now opens a separate manager for a USB APK inbox, package inspection, install/update confirmation, installed user-package details, per-app storage and uninstall confirmation. The manager distinguishes Android data-image capacity from native Kindle capacity. It includes packages without launcher activities and protects Kairos/system packages. Android app settings provides advanced platform controls. [The design record](../app-management/plan.md) preserves brainstormed priorities, implementation checkpoints and limitations; [the user guide](../app-management/user-guide.md) describes the actual workflow.

The inbox is `/mnt/base-us/kairos/apks` on native USB storage and `/kairos-apks` in Android. Its private, non-recursive bind is read-only/nosuid/nodev/noexec. The provider grants only a selected APK URI to the stock installer; Kairos has no silent install/delete permission and does not toggle unknown sources. (Superseded on 2026-11-30: unknown sources are now allowed by default; see docs/app-management/plan.md.) The normal GET_PACKAGE_SIZE permission supports Android 7 PackageStats callbacks. Directory listing, package inspection and package discovery run off the UI thread. Storage is measured on demand, with stale results rejected after navigation. No polling or root cache/data deletion is added.

## Verification evidence

Source checkpoints compiled against the actual Android 7 product in 20 / 17 / 16 seconds. The mount repair compiled in 17 seconds. JVM contracts pass direct-file/symlink/traversal boundaries, byte-accounting unknown/overflow handling and Java-only/ARMv7/ARM/universal versus x86/ARM64-only compatibility. Packaged DEX contains 54 defined classes, including the launcher, manager and provider.

The first device run `manager-test.Fz3Epg` stopped at its mount guard before installing a test package. vold removes startup mounts under `/mnt/` and `/storage/`; moving the narrow inbox outside those prefixes repairs the failure without modifying vold. Preserve this as a failed trial, not installation evidence.

Trial `manager-test.489TzX` passed the real manager and Android installer/uninstaller UI using a disposable test-key package:

| Case | Evidence |
|---|---|
| Read-only inbox | Actual mount flags ro,nosuid,nodev,noexec; root write attempt rejected |
| Install cancel | Android Cancel returned to Kairos; fixture remained absent |
| New install | Android confirmation installed fixture version 1; manager reported success and actual PackageStats callback |
| Open | Fixture rendered its persistent private-state marker |
| Uninstall cancel | Android Cancel returned; fixture version 1 remained installed |
| Update | Android confirmation installed version 2; the same private-state marker rendered afterwards |
| Downgrade | Selecting version 1 displayed Kairos's downgrade rejection |
| Uninstall | Android confirmation removed the fixture; PackageManager reported absent |
| Cleanup | Test runner, fixture APK inbox copies and staging APK removed; unknown-sources setting restored from test value 1 to original 0 |
| Recovery | Android stopped, owned locks released, native preventScreenSaver restored to 0; physical frames/input never acquired |

Request-to-list was 35.08 s in this one functional trial, not a performance comparison. Whole-cgroup peak was 402,653,184 bytes (unchanged 384 MiB cap), failcnt 169 and OOM kills zero. Stop request to stopped was 2.47 s. [The data file](data/049-kairos-app-manager.tsv) records these separate facts without claiming a cold-start improvement.

An additional preview run `manager-test.nZLXH5` was rejected before Android started because host headroom was insufficient. A subsequent read showed 451,132 KiB MemAvailable versus the unchanged 458,752 KiB minimum. This is not a second UI acceptance run. The optional preview mode remains ready to capture actual manager/home/details/list rasters once sufficient native headroom exists. No memory cap/reserve was reduced, no native service was killed and no global VM/swap setting was changed.

## Package identity and limits

Installed runtime archive SHA-256 is `b0bfc73de1ec88602d9acd5a3f79b67b6cb85311fcdb11b72ee26440510b64d7`, with 38 verified files, Kairos 0.4/code 4 and the accepted ART/boot/AOT unchanged. Host changes include the narrow inbox mount and test driver; the later cover update is independently recorded in OPT-050. Signed WeRead, Orion and their private data remain installed. Raw logs, APKs and screenshots are ignored private artifacts.

Physical USB copying/ejection, e-ink layout and human installer confirmation still need owner acceptance. The URI transfer and stock confirmation are proven virtually, not by a computer-side pm install of the fixture. Android's unknown-sources security prompt is intentionally retained; the test changed it only inside the guest and restored it. Split-package bundles, app stores, image resizing, backup/export and automatic cleanup are not implemented. Compatibility preflight cannot prove that an arbitrary app functions within Android 7, the memory budget or e-ink constraints.

## Additional preview tooling (2026-10-29)

After native headroom recovered, preview trial `manager-test.Xu1IMS` reached the real manager but failed because UiAutomation.takeScreenshot returned null in this software-only product. That API failure is not a manager crash or accepted raster. The trial recovered normally. The diagnostic now uses a bounded request/ack handshake to the existing guarded software-composite capture helper. Each named page is held until the host exports its virtual PPM, with no physical framebuffer or touch acquisition. Storage labels must also contain measured available/total values rather than Unavailable. The updated disposable runner compiles against SDK 25, but its new capture handshake is not yet device-accepted.

The next corrected preview trial `manager-test.NNtRfD` was rejected by the unchanged memory gate before Android started. A later idle read was 454,332 KiB versus the 458,752 KiB minimum. That failure supplies no evidence about the new handshake. The original full workflow's successful evidence remains separate.

A separate --history mode is now prepared: install only the owned disposable fixture, select it from the actual launcher, record its private accepted-launch timestamp, recreate the launcher process and verify the exact persisted value plus rendered recency. Cleanup removes only that fixture's history/snapshot and test packages. It is not a second installer-UI test and does not claim a full-framework restart. The runner compiles; real process-persistence acceptance is pending sufficient host headroom. No production application code, memory threshold or user app was changed by these diagnostic additions.

The corrected diagnostics are deployed in a complete 55-file host kit (SHA-256 8e42d59eaff95bf110bbba96456b758da7e02b0a3a7d8e7c8f04619d23ee2980); all installed checksums and stopped-runtime preflight pass. The matching disposable instrumentation APK is staged with SHA-256 8233b31574b31fc49a6a78f6d14c01c822dd455851e81b748632c3d310107cec, not installed persistently. Native power is restored to 0. A final idle headroom read was 450,808 KiB, so no further Android attempt was made below the unchanged requirement. Composite preview and launcher-process history remain pending, not accepted by build/package checks.

## Rendered manager and storage acceptance

Under the repaired alarm runtime, manager-test.rXGDIr passed its bounded composite-preview handshake. Four actual 1272 by 1696 virtual rasters were exported and visually inspected: manager home, installed packages, Orion details and the branded launcher. Labels, buttons and metadata fit without clipping. The manager lists the non-launchable instrumentation package while the launcher correctly remains at two launchable apps, directly checking that distinction.

Measured labels show Android 178.2 MiB available of 1003.6 MiB, native Kindle 1.09 GiB available of 11.25 GiB, and Orion app files 23.4 MiB/data 396.0 KiB/cache 0 B/total 23.8 MiB. These are one point-in-time UI measurements, not guaranteed free space for arbitrary APKs. The cgroup peaked at the unchanged 402,653,184-byte cap, failcnt 3439 and OOM kills 0. Request-to-reading was 34.11 s and stop-to-stopped 2.08 s. Cleanup, normal power and test-package removal passed.

The inspection found a real missing-metadata presentation issue: an APK with no versionName showed an empty Version line. The 0.6 candidate consistently displays Version unavailable in the managed list/details/APK preview/update origin. It compiled in 20 seconds; the real full-workflow runner now asserts that label using its deliberately versionless, non-launchable APK. No install/delete/history semantics changed. The final current-runtime workflow check is pending deployment of this small label correction.

## Final 0.6 workflow regression

The missing-version correction is installed. In manager-test.G4ZZK3, PackageManager reported Kairos versionCode 6/versionName 0.6, and the complete stock installer/uninstaller workflow passed again under the repaired AlarmManager services: install cancel, install v1, open private-state marker, uninstall cancel, update v2 with the same state, downgrade rejection and uninstall. The deliberately versionless instrumentation package rendered Version unavailable in the real managed list. This is current 0.6 behavior, not a claim based only on the earlier 0.4 test.

Result 0, zero OOM, all fixture/runner cleanup and ordered session recovery passed. Cgroup peak stayed at 402,653,184 bytes, failcnt 2897. Request-to-reading was 35.18 s and stop-to-stopped 2.46 s; these functional trials do not establish a speedup. The exact run is kept private with the matching APK, package metadata and raw logs.

The final clean release directory is android/private/kairos-manager-06-release-20261029/, containing only runtime/host archives and checksum files. Runtime SHA-256 is f95b9ba6317d06f7dae9a7552524f3fe10231bbd3a7ded3ba2b13ea385eaf4c2; host SHA-256 is c89ddfbff5ca5bfdfd69f679c3a4bfb1a571e2b1d3d99a019936b9bfa8f8f3d6. All 38/55 payload entries verify. Relative to the accepted alarm-repair kit, only Kairos.apk changes; services.jar, ART, controls, boot/AOT and host payloads are identical. Signed WeRead/Orion and user data remain installed. The expanded-row alias/recycling regression is the remaining launcher-specific acceptance case.

## Current acceptance

All selected application-manager/launcher capabilities now have current source and virtual-device evidence. The final expanded-row test catalog-test.VpuZxs passed install/update/disable/enable, reviewed Fixture12 selection after recycling, visible recency, real hidden-home trim/reload and uninstall back to the two retained apps. Result is 0; cgroup peak 402,653,184 bytes, failcnt 1759 and OOM kills 0. Final independent native checks confirm stopped Android, preventScreenSaver 0, running Xorg/window manager, no owned session locks or test cgroups, matching installed host manifest and successful stopped-runtime preflight. The APK inbox contains no test files.

The rendering/history runs are evidence for unchanged launcher/manager behavior carried into 0.6; the final 0.6 full-workflow run also checks the new missing-version label. The source-only native WeRead port was retired separately in abb5f6e. User-installed WeRead/Orion and their data are retained. No physical review is inferred from virtual captures; manual USB transport, physical management ergonomics and long suspend/battery behavior remain the owner's later review.
