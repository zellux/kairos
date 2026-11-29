# OPT-065: Cancel completed and obsolete storage-measurement deadlines

- Type: application-manager callback lifetime.
- Status: Android build and lifecycle/source review passed; device queue/heap verification pending.
- Date: 2026-10-29, America/Los_Angeles.
- Related commits: follows `91e2e3b`; implementation and this record are committed together.

## Problem and change

Each details render posted an anonymous 15-second callback through its storage TextView. A quick successful PackageStats response updated the text, but left the delayed callback queued. Navigating or refreshing similarly invalidated the generation without removing that callback. Its eventual body could be a no-op, while the queue retained the callback's references to the old TextView and Activity until dispatch.

The Activity now owns one Handler on the existing main Looper and tracks its current storage deadline. It removes the pending callback on layout replacement, pause, destruction, a current measurement result or a synchronous request failure. Dispatch clears its own reference and verifies callback identity before touching the page. The current-generation checks remain: a superseded PackageStats callback cannot cancel the new page's deadline. A late valid result for the same page can still replace an unavailable message, as before.

The timeout remains 15 seconds, now scheduled directly from the request on the main Handler rather than waiting for a View attachment queue. No extra thread, periodic task, permission or app data change is introduced. The Handler itself is one additional small object per manager Activity. Cancellation does not cancel a PackageStats request already in flight; its observer can retain separate references until the platform finishes.

## Verification and result scope

| Check | Result |
|---|---|
| Android 7 Kairos compilation | Passed, 16 s |
| Packaged public/internal version | 0.1 / 6, min/target SDK 25 |
| Visible measurement deadline | Still 15 s |
| New worker threads | None; existing main Looper used |
| Real-device pending-callback/heap samples | 0; pending |

Source review covers all five cancellation sites and the main-thread result path. The actual build's `frameworks/base/core/java/android/os/Handler.java` removeCallbacks implementation delegates to MessageQueue.removeMessages for the same Handler/Runnable. MessageQueue removes the matching messages, and Message.recycleUnchecked clears both target and callback references before pooling. This establishes the API's removal semantics for the compiled source; it is not an empirical measurement of the Activity queue or a claim that all old views become collectible.

No isolated PSS, heap, GC, memory-pressure, latency or battery saving is claimed. In particular, an Activity's current view hierarchy and a still-pending PackageStats observer are independent retention roots. Device completion-before-timeout, timeout-then-late-result, navigation/refresh, pause/resume and destruction behavior still need actual Android UI/queue observation. The low-impact API/lifecycle cleanup does not add a host test that merely mirrors Handler or the implementation's fields.

## Reproduction and rollback

Build Kairos through the existing Kindle Android 7 product and inspect the packaged version with aapt. When the device is available, run the existing virtual-only manager checks and observe outstanding deadlines around successful/failed stats, navigation, pause and late callbacks. Keep root/callback counts distinct from heap/PSS measurements and keep physical frames/input disabled.

Raw compilation output remains in ignored `android/private/manager-lifecycle-20261029/storage-timeout-build.log`. Revert this commit and rebuild the APK to restore the earlier View-posted deadline. No Android framework, host lifecycle, signed reading app or data migration is involved. Public version remains 0.1.

## Preserved implementation artifact

Implementation `037ead1` produced the 37,810-byte APK, SHA-256 `a8b4b3ab9b17e443b2bb4d48fa745b10e3e187c8461c86828bf297422654ef89`, retained privately as `android/private/manager-lifecycle-20261029/Kairos-storage-timeout.apk`. It has 57 packaged definitions and remains undeployed. The [later combined candidate](manager-checkpoint-20261029.md) has its own APK identity; do not attribute that later payload to this isolated record.
