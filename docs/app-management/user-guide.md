# Using Kairos as an app manager

Open Kairos from Kindle Library. Tap an app to read, or choose **Manage apps** for installation, storage and removal. The reader's existing top-edge menu still returns to the app list or exits to Kindle.

## Install another app

1. Choose **Exit Kairos** in the pull-down menu to return to Kindle before connecting USB.
2. On your computer, copy a standalone `.apk` into `kairos/apks` on the Kindle USB drive. Do not copy it into `documents` or inside the Android image files. The folder is created when the new runtime starts.
3. Eject the Kindle, disconnect USB, then open Kairos.
4. Choose **Manage apps → Install an APK** and select the file. Use Refresh if needed.
5. Review the app name, version, package, APK size and signing certificate. Choose Continue, then approve Android's installation dialog. Kairos allows unknown sources by default, so no Security settings change is needed. If you turned it off yourself, Android asks you to allow it again; if the first request closes after changing it, return to Kairos and choose Continue again.
6. After success, open the app from its details page or return to the launcher list.

Choose a build compatible with Android 7.1/API 25 and ARMv7 (or a universal APK). ARM64-only and x86 builds cannot run here. `.apks`/`.xapk` bundles, split-package sets, arbitrary subdirectories and self/system updates are not supported by this workflow. Google Play Services are not provided. Passing a package check does not establish that a particular app works well on e-ink or within the available memory.

## Update an app

Copy its newer APK into the same inbox and select it. Kairos checks that the publisher's signing certificate matches the installed app and that the version code is not older. Continue to Android's update/reinstall confirmation. App data is retained by normal in-place updates. A different certificate is rejected; do not remove an app just to bypass this unless you have separately backed up its data and intend to lose it.

## Check space and remove an app

The manager shows available and total Android space separately from native Kindle storage. Installing apps and downloading books consume the private Android data image; free native storage does not expand that image automatically. The Android installer determines final space requirements, including extracted code and temporary staging.

Manage installed apps lists user packages even if they have no launcher icon. Tap one to see app files, data, cache and total usage. Refresh obtains another measurement. Unavailable measurements are explicitly marked. Android app settings provides Android's additional controls.

Uninstall app and its data opens Android's confirmation. Cancel preserves the app. Confirm removes the app and its private data, including private downloaded books/login where the app stores them. It does not delete the original APK in `kairos/apks`. Remove unneeded APK copies over USB after returning to Kindle. Kairos itself and Android system packages are protected from this manager.

## Validation status

Kairos remains an unreleased 0.1 development build. The accepted implementation was tested under the earlier 0.6 label; historical test labels identify builds, not published releases. The real virtual-device workflow passed install/cancel/update/private-data retention/downgrade/uninstall and cleanup. Manager home, installed apps, per-app measured storage and the branded launcher were captured and visually inspected. Actual home launches preserve their timestamps across launcher-process recreation. A 16-entry regression verifies package events, scrolling/recycled-row selection and hidden-home trim/reload. The reboot-exposed Android alarm fallback crash was repaired and its real listener/PendingIntent contracts passed. All runs retain the normal memory limit and native reserve.

These are actual Android UI/API checks with physical frames and touch disabled. Manual USB copying/ejection, physical e-ink ergonomics and long suspend/battery use remain separate. See [OPT-049](../optimizations/049-kairos-app-manager.md), [OPT-048](../optimizations/048-kairos-app-details.md) and [OPT-052](../optimizations/052-alarm-handler-fallback.md) for exact results, failure history and limits.
