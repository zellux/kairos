# Kairos launcher and multi-app proposal

Status: the first Kairos launcher/shared-session candidate is implemented and installed, with headless navigation and recovery verified. A second real app, Orion Viewer, is installed and its virtual PDF/page-cycle/return checks pass. Physical acceptance and APK installation management remain pending; see the [implementation record](kairos-launcher.md). The accepted WeRead entry continues to use its current application profile.

## Name and initial scope

The owner selected **Kairos** on 2026-10-29. Use Kairos for the launcher title and its future Kindle Library entry. The name is an independent product name, not a literal Kindle/Android abbreviation. Existing runtime paths, package names and the accepted WeRead entry do not need a cosmetic migration.

The first version is a simple installed-app list with tap-to-launch and the existing top-edge pull-down menu. The menu adds Return to apps alongside Continue and Return to Kindle. APK installation management follows this shared-session foundation.

## Current boundary

Android's package installation mechanism works, and Kairos discovers installed user apps through PackageManager events. Shared startup selects Kairos; the original WeRead staging/readiness/AOT path remains attached to the standalone WeRead profile. Developer-controlled installation of Orion has passed real file/PDF navigation checks. A successful install still does not establish compatibility for another arbitrary APK, and the user-facing APK inbox/manager is not yet implemented.

The verified image reports SDK 25 and armeabi-v7a/armeabi. ABI and minimum SDK checks are necessary, but software rendering, unavailable platform services and the local memory budget also constrain apps. Installation success must remain separate from rendering/input/sleep acceptance.

## Recommended user workflow

1. Open Kairos in Kindle Library. Start Android once and display the installed-app list.
2. Tap an app to launch it. From an app, pull down from the top edge and choose Return to apps to select another app without restarting Android.
3. Choose Return to Kindle to end the shared session, stop Android and restore the native interface through the existing recovery path.
4. In the later installation UI, select a standalone APK copied to a dedicated USB inbox. Show application identity, version and compatibility before installation.
5. Run a serialized installation job with only the selected APK staged read-only into the guest. After PackageManager confirms success and a launchable activity is found, refresh the Kairos list. Updates retain app data; data removal is an explicit separate operation.

All packages share one Android system/data image and one foreground application at a time. Returning to the Kairos list keeps the Android framework alive until explicit session exit or recovery. Keeping a launcher screen alone would not reduce startup time if the host still stopped Android between applications. Individual Kindle Library shortcuts are optional future conveniences rather than the primary workflow.

The accepted Library trial took 63.08 s from host request to WeRead content, including Android startup and app loading; see [OPT-037](optimizations/037-native-launch-boundary.md). Reusing the framework is intended to avoid repeating Android startup inside a session. Each app can still require its own cold launch, and memory pressure may reclaim background apps. The same trial reached the 384 MiB guest limit, so the design must preserve host headroom and must not promise simultaneous app retention or instant switching. Launcher and switch latency, peak memory, sleep/wake and recovery require separate measurements.

## Implementation sequence

First factor the existing bootstrap into shared framework readiness plus the Kairos app list. Separate returning to the list from the existing session exit/recovery action. Resolve installed launchable activities through PackageManager, and retain per-app metadata for package, launch component, version/APK identity, compatibility result and optional tuning. Keep WeRead's AOT/advice/launch settings attached to WeRead. Other APKs do not inherit its precompiled artifacts or package-specific policies.

Then implement one generic host installer/CLI as the tested backend: inspect metadata, check both host and guest storage, stage the APK, boot only the required headless services, install/update through PackageManager, verify the final installed package, and publish metadata only after success. Serialize with reader activity rather than installing during a memory-constrained reading session. Record installation and rollback/recovery results separately.

The [Orion Viewer trial](app-compatibility/orion-viewer.md) validates this boundary with a second real reading APK before building the Kindle APK-selection/installation UI. The final USB-inbox workflow is the user-facing goal; a desktop CLI is an initial engineering/testing interface. Initially support standalone APKs. Split APK sets require a separate package-session path and should not be treated as one arbitrary file.

## Source constraints

The [Android uses-sdk contract](https://developer.android.com/guide/topics/manifest/uses-sdk-element) rejects packages whose minimum SDK exceeds the platform. The [ABI guide](https://developer.android.com/ndk/guides/abis) distinguishes 32-bit armeabi-v7a from arm64-v8a. The [package-manager command reference](https://developer.android.com/tools/adb#pm) documents install -r retaining app data. These references describe package behavior, not a claim that ADB is currently exposed by this Kindle runtime.
