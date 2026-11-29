# Orion Viewer on Kairos

- Date: 2026-10-29, America/Los_Angeles.
- Status: installed and retained; virtual file browsing, PDF rendering, forward/back pages and Kairos return/reopen verified. Physical acceptance pending.
- Scope: a second real reading APK, without taking physical panel/touch ownership.

## Package identity

Selected from the [official F-Droid package page](https://f-droid.org/en/packages/universe.constellation.orion.viewer/), using its explicit armeabi-v7a build rather than the suggested arm64 build. The app's [upstream source](https://github.com/max-kammerer/orion-viewer) supports PDF/DjVu and file browsing. Minimum SDK is a compatibility gate, not proof of successful rendering.

| Field | Verified value |
|---|---|
| Package | universe.constellation.orion.viewer |
| Version / code | 0.97.4 / 2503 |
| APK URL | https://f-droid.org/repo/universe.constellation.orion.viewer_2503.apk |
| APK bytes | 11,040,012 |
| APK SHA-256 | 7063ea55be5f565e84cdfbdb22193e81da452af80a25ceb72b9d91a922e87532 |
| Minimum / target SDK | 16 / 36 |
| Native ABI | armeabi-v7a |
| Launch activity | universe.constellation.orion.viewer.filemanager.OrionFileManagerActivity |
| Signer certificate SHA-256 | 754b558ac1e70918dac52e11126aa80547161faf47d1a179961cd026b18c0890 |

The original downloaded APK's JAR signatures verify with jarsigner. The signer identifies F-Droid and uses SHA256withRSA. aapt and ZIP inspection independently confirm package/SDK/ABI metadata. The declared permissions are shared-storage read/write, MANAGE_EXTERNAL_STORAGE, WAKE_LOCK and the package's receiver permission; no INTERNET permission is declared. SDK 25 does not implement the newer MANAGE_EXTERNAL_STORAGE permission.

## Test plan and boundaries

Install only this verified package into the existing private Android data image. Retain the signed WeRead installation and accepted boot/ART/AOT. Use a 384 MiB bounded headless reader session with the existing 64 MiB host reserve; charge Java diagnostic/install helpers to its cgroup. Keep physical frames zero and host input absent.

Validate discovery in Kairos, launch through its actual row, synthetic two-page PDF rendering and forward/back navigation, Return to apps, app switching and normal session recovery. Keep Orion installed for the owner after testing. A rendered page is stronger evidence than Activity focus or package installation alone; keep those acceptance levels separate.

The checked-in [synthetic PDF fixture](../../android/tests/fixtures/kairos-reader-test.pdf) contains only explicit page markers and simple geometric shapes. Both pages were generated and inspected through Poppler before staging; no personal document is used. APKs, document previews, raw logs and guest captures stay under ignored android/private/orion-20261029/. Initial staging attempts encountered offline SSH and made no device installation; the owner subsequently confirmed wake/Wi-Fi/SSH readiness.

## Installation checkpoint

PackageManager returned Success and resolved /data/app/universe.constellation.orion.viewer-1/base.apk. The package was absent before this trial. Installation used the explicit ARMv7 ABI and verify-at-runtime filter for this new app, then restored the prior install-filter property. Read/write storage permissions were granted within the private guest, and the synthetic PDF was staged at the backing /data/media/0/Download path. The root shell has no working /sdcard alias even though the per-app emulated-storage setup passes; an initial df preflight stopped before installation for that reason and was corrected to inspect /data instead. No filesystem aliases or native documents were altered.

## First navigation attempt retained

Kairos's actual localized list puts WeRead before Orion. An initial coordinate selected WeRead's launcher instead of Orion; that observation and the initial grey Orion/file-manager frame are excluded from Orion rendering acceptance. After reviewing the list and selecting its second row, OrionFileManagerActivity was resumed and an explicit VIEW intent opened the synthetic PDF in OrionViewerActivity. The first document frame was the app's tap-zone guide; dismissing it exposed the expected PAGE 1 and one-square document.

The original A5 fixture exceeded the viewport at default fit-width zoom. A next-area tap moved to the bottom of page one rather than page two. Later captures still contained the zoom popup and therefore do not establish successful page turns or a confirmed full-page zoom setting. The 600-second first trial expired and recovered normally before its finish marker. The installed app remains; a fresh bounded session tests persistence and a 420 by 500 point revision that fits the viewport without relying on those zoom interactions. Both revised source pages were rendered and inspected before staging.

## Verified fresh-session result

Trial orion-test.yZuTMZ found the installed package after complete Android shutdown without reinstalling it. The two-entry Kairos list retained WeRead and Orion. A fresh file name, kairos-reader-check.pdf, avoided the earlier document's viewport/zoom history. The new fixture SHA-256 is 035367941c7d9804cedf967c5af1021c2d1828b946c20f0f9c4738235887912e.

| Check | Observed result |
|---|---|
| Installation persistence | PackageManager still resolves the original installed base.apk after Android restart |
| Document rendering | Full 420 by 500 point page visible, including frame, PAGE 1, one square and 1 / 2 footer |
| Forward tap | PAGE 2, two squares and 2 / 2 footer visibly confirmed |
| Back tap | PAGE 1 and one square restored; document pixels at y=128..1639 exactly match the starting frame |
| Return to apps | Root menu button resumes Kairos with both real apps listed; guest init identity unchanged |
| Reopen from Kairos | Actual second row opens OrionFileManagerActivity; rendered Download directory shows the staged PDFs |
| Open through Orion's file browser | Tapping kairos-reader-check.pdf opens OrionViewerActivity and the identical page-one document body |
| End of trial | Returned to Kairos, requested normal managed stop; Android stopped and owned locks released |

The obsolete A5 test PDF was removed from the private Download directory; the corrected kairos-reader-check.pdf and Orion remain for the owner. Native Kindle documents and the signed WeRead installation were not modified. The first grey file-manager frame was a partial observation, not the accepted final file-browser image. Menu opening in this trial used the existing root diagnostic property; virtual input exercised its real Return to apps button. This does not accept physical top-edge gestures for Orion.

The final trial used 384 MiB with the unchanged 64 MiB host reserve. Cgroup peak was 402,653,184 bytes, failcnt 1,246 and OOM kills zero. Host available memory at setup was 466,940 KiB; guest /data had 199,228 KiB free at the final storage snapshot. These numbers include boot, diagnostic helpers and UI work and are not an isolated app-memory benchmark. Forward/back submission times were 31.707 / 5.157 ms; they indicate enqueuing, not page-render or physical-refresh completion. No startup or page-turn latency improvement is claimed.

Scoped logs had no FATAL EXCEPTION; the existing early-boot BatteryStats/kernel-wakelock warning remains a baseline limitation rather than an Orion crash. Power was restored to preventScreenSaver=0, native Xorg/window-manager processes remained running, and there was no physical panel output or host-input exposure. The second attempt, orion-test.sJrFnk, automatically recovered while controller work was interrupted by the approval service's usage limit; it contains no accepted page cycle. The first, interrupted second and successful final evidence remain separately archived under ignored android/private/orion-20261029/.

This accepts a small synthetic PDF, file browsing and shared-session return/reopen in the private Android guest. Physical page turns, sleep/wake, large/complex PDFs and other supported formats remain untested. Opening a document via the shell VIEW intent was followed by a successful actual file-browser selection, so acceptance is not limited to a developer-only launch path. The user-facing APK installation manager is still unimplemented.
