# Pull-down reader exit

The owner requested the original WeRead layout with no permanent top button. The replacement candidate removes the 96-pixel inset and removes its overlay window entirely during normal reading. From the top edge, pull down to open a temporary menu with Return to Kindle and Continue reading. The menu belongs to an independent root service; it does not patch the signed APK or depend on the application's UI thread. Startup still offers a temporary loading/cancellation view.

Status: pure recognizer tests, ARM services/controls builds, Android-native stream tests, headless menu delivery and real filter Binder-death cleanup pass. Real pull-down, continue, return and native-home interaction also pass. Short physical sleep/wake and actual Library launch/return also pass; long suspend and battery remain unmeasured. The older permanent toolbar is retired, not the desired release UI.

## Private service protocol

InputManagerService accepts private transaction 20001 on the existing android.hardware.input.IInputManager Binder descriptor. The request contains an IInputFilter binder, or null to remove the reader's own filter; the reply contains the usual exception header and an acceptance integer. It is available only to UID 0, inside the private container marker, with sys.kindle.reader_managed=1. This services-only extension leaves boot-class AIDL/framework.jar/boot.oat unchanged, preserving the accepted application AOT pairing.

The service refuses to replace an unrelated accessibility/input filter. It links the registered reader binder to death and removes the filter if its owner dies. External filter replacement unlinks reader ownership; a stale reader teardown cannot remove the replacement. The controls process treats loss of its filter as a failure so the host watchdog returns to Kindle. No host input device or physical power key is added to Android for this feature.

## Recognition and event consistency

A candidate begins with one finger within 64 physical pixels of the top edge. It must travel down at least 160 pixels within 700 ms, remain within 80 pixels horizontally and have at least twice as much vertical as horizontal movement. Body gestures pass immediately. The candidate buffer is capped at 128 copied events; a normal edge tap, sideways/upward gesture, second pointer, timeout or cancellation replays the complete original stream. Coordinates, event/down times, device/source and policy flags are preserved.

A recognized pull-down consumes its complete stream before the temporary menu receives a new tap. Screen-off policy discards a held candidate and consumes through its end, preventing an orphan UP. If the application already received a DOWN, the filter sends a matching cancellation. Filter removal also resets dispatcher state. Coordinates exist only in bounded live input state and are never logged or persisted.

Pure Java cases cover recognition, ordinary turns/taps, disabled recognition, cancellation, multitouch and timeout. ReaderControls --self-test directly exercises Android MotionEvent copying, policy handling, bounded buffering, ordering and the real timeout handler. It registers no filter, injects no events and creates no window. Headless tests can open the same temporary view through the private root diagnostic property sys.kindle.reader_menu=1; that validates rendering/buttons, not hardware gesture recognition. Hardware recognition was accepted in the owner-watched trial below.

## Device evidence (2026-10-28)

- The recognizer's pure Java cases passed in the build container. The services-only build and final ARM controls build both exited zero.
- Headless trial oQZyUf passed the direct Android filter tests, Continue reading, Return to Kindle and complete owner cleanup. The active WeRead window frame was [0,0][1272,1696]; its private capture showed no permanent control or reserved strip. A separate private capture showed the temporary menu. Physical frames were zero and no physical touch node was exposed. Captures remain outside Git.
- The first direct self-test VM ran through the ordinary diagnostic namespace helper, outside the Android cgroup. Its guest resource figures therefore are not a total memory measurement. The follow-up below explicitly fixes that diagnostic boundary; no performance gain is claimed from either functional trial.
- Follow-up Cwr8LE ran the same direct stream tests inside the owned Android cgroup. After stopping only the private reader-controls service, existing dumpsys input reported ReaderInputFilterInstalled changing from true to false. This proves the real Binder-death path released filter ownership. The controller then cancelled the headless session and verified complete cleanup, zero physical frames and no physical input node.

The diagnostic-state field is read under the filter lock after ownership changes. It adds no per-event logging. To run the direct self-test, join only its child shell to the current framework's recorded cgroup before execing android-shell.sh with the controls classpath and ReaderControls --self-test. Keep the controller and watchdog outside that group. Stopping reader-controls through Android init tests the actual death callback; a mocked Java callback does not establish that result.

The earlier permanent-toolbar physical trial confirmed page turns, but its timed return initially failed on a stale recovery-directory lock. The kernel-lock and detached-rollback fixes restored the existing session, and the owner confirmed native home display/touch/menu normal. This is retained as a failed automatic-return trial; it does not accept the new hardware gesture or power key. The subsequent full-size gesture trial passed; the later short wake and actual Library trials also passed (OPT-036/037).

| Headless trial | Android budget | Host available before start | Guest peak | Guest limit hits | Guest OOM kills | Physical frames |
|---|---:|---:|---:|---:|---:|---:|
| oQZyUf (menu/return) | 384 MiB | 490624 KiB | 402657280 bytes | 7706 | 0 | 0 |
| Cwr8LE (budgeted stream/death) | 384 MiB | 476604 KiB | 402653184 bytes | 1270 | 0 | 0 |

These runs stop at different lifecycle stages and include different diagnostic loads. Limit hits count successful reclaim as well as allocation pressure; they are not OOM counts. The first row excludes its external self-test VM. Do not compare these rows as a performance optimization result.

## Real pull-down acceptance

Trial oFdKWn passed on 2026-10-28. The owner opened the real top-edge menu twice, selected Continue reading, then Return to Kindle, and confirmed native home display, taps and menus normal. No synthetic touch was injected during this physical trial. The host recorded user-request exit and the full ordered cleanup journal: display off, Android stopped, saved pixels retired/restored, native UI resumed/redrawn, power restored and framework released. All reader/framework/foreground locks and the container were gone; preventScreenSaver returned to zero. A concurrent recovery contender was excluded without leaving stale ownership.

At 384 MiB (host available 468776 KiB), controls were ready at 26.08 s, the first observed driver frame at 32.87 s, app content at 54.22 s and restoration took 6.31 s. Guest peak was 402653184 bytes, limit hits 5156, OOM kills zero. Raw milestones are in [OPT-035 data](optimizations/data/035/managed-startup.tsv). The first-frame counter observes driver submission, not panel completion; the cleanup interval starts at host recovery, not the exact finger tap. Power-key and actual Library-entry acceptance are recorded separately in OPT-036/037.
