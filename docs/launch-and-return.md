# Launching WeRead and returning to Kindle

WeRead runs independently on a jailbroken Kindle Colorsoft. KOReader is not required for installation, launch, networking, login or reading. No KOReader entry or plugin is installed.

## Everyday use

1. Open **Kairos** in Kindle Library, then choose **WeRead** from its app list. The Scriptlet submits a short, idempotent start request and lets the native launcher finish its redraw. Repeated launch delivery keeps the same session. Android boots in the background; its loading view has a **Cancel** control once it takes the panel.
2. On first use, scan the WeRead login QR code with your own phone and confirm login. Subsequent launches retain the login and cached books in the private data image.
3. Open a book and read normally. No persistent control or inset changes the app layout. Pull down from the top edge to open a temporary menu, then choose **Exit Kairos** to end the session and return to Kindle; **Continue** dismisses it; **Return to apps** reopens the Kairos list. The menu runs independently of the book application's UI thread. Normal reading has no three-minute trial timer.
4. The physical power key remains owned by Kindle powerd. During reading, sleep gives the panel back to native screensaver clients; wake restores the retained reader frame before re-enabling touch. Sleeping during startup cancels it.
5. Returning home stops Android and releases its touch grab, network helper, mounts and cgroup. It restores the native UI and original power setting. Books and login survive.

The installed entry and the basic Library launch, reading, real pull-down return and short physical sleep/wake workflow have passed owner-operated acceptance; see [the gesture design and checks](reader-gestures.md). Long suspend/hibernation and battery remain unmeasured. See the acceptance status in [reader-session.md](reader-session.md).

The standalone WeRead Scriptlet was removed at the owner's request on 2026-10-29. Only `/mnt/us/documents/WeRead.sh` and its native catalog entry were removed. The original Android APK, login and cached books are retained. The lower-level WeRead-profile commands below remain available for development; normal Library use now starts through Kairos.

## Install or update

The runtime and host scripts are separate packages. This preserves the existing data image and original signed APK. Never replace data.img with a new build's initial image.

Build the Android targets, including the ramdisk, before packaging:

```sh
make -j6 ramdisk kindle_reader_controls kindle_framework_probe libinputflinger gralloc.kindle
```

`android/package-runtime-on-build-host.sh` refuses a stale generated init file and includes the controls jar. Install the resulting runtime kit with the stopped-device runtime installer described in [android/README.md](../android/README.md). Keep the existing accepted system-image backup before another update.

Create a host package on the Mac:

```sh
android/package-reader-host.sh android/private/release
```

On the stopped Kindle, first verify reader-host-update.sha256, then extract reader-host-update.tgz into /mnt/base-us/android and verify READER_SHA256SUMS. Do not replace host scripts during an active session. The archive contains the home entry as reader-home.sh; extraction alone does not make it clickable.

Run these root commands only after runtime/host checks and managed foreground acceptance pass:

```sh
cd /mnt/base-us/android
./android-install-reader.sh check
./android-install-reader.sh install
```

The installer checks the independent SH_Integration launcher, standalone FBInk, helpers, original APK path and checksummed host files. It verifies both Java jars in a private read-only mount of the stopped system image. It refuses active sessions and an unowned documents/WeRead.sh. The owned entry is replaced atomically. Native document indexing normally adds it to Library; verify this on the device.

The entry uses the standard /mnt/base-us/android install path. It follows the [KindleModding Scriptlet format](https://kindlemodding.org/kindle-dev/scriptlets.html), including name, author and a standalone icon. It has no KOReader file dependencies. SSH is a development/recovery tool, not part of normal launch.

## Stop, recover or uninstall

```sh
cd /mnt/base-us/android
./android-reader.sh status
./android-reader.sh stop
./android-reader.sh recover
./android-install-reader.sh uninstall
```

Stop requests a normal return. Recover retries the journaled cleanup independently of Android's UI. Failed restoration keeps its state and ownership lock; do not remove locks to force a new session. Uninstall waits for cleanup and removes only this project's marked home entry. Runtime images, login, cached books and unrelated documents remain.

## Acceptance requirements

The earlier bounded foreground trials verified real WeRead output, exclusive touch and restoration of a responsive Kindle home. Those trials do not establish the new controls or power-key behavior.

The production integration must additionally pass: headless loading/exit button delivery; full managed bootstrap and cancellation; owner-watched launch/read/return; repeated home launch; physical sleep/wake; cancellation during startup; and watchdog recovery after losing the owner process. Each test records its own result. Development physical tests require the owner to be watching; ordinary home-entry clicks express foreground intent.
