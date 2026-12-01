# Kairos application management

Kairos is a small Android launcher and application manager for Kindle. Reading remains the primary activity; management runs within the existing Android session and the top-edge menu retains its explicit return to Kindle.

## First complete workflow

| Capability | Behavior |
|---|---|
| Discover and open | Existing cached launcher, versions and locally recorded launch recency |
| Install and update | Copy a standalone APK over USB to `kairos/apks`, inspect package/version/compatibility, then use Android's install confirmation |
| Manage applications | Include installed user packages even without a launcher activity; exclude core/system packages |
| Inspect storage | Android total/available space plus per-app code, data and cache; distinguish unavailable measurements from zero |
| Remove an app | Android's uninstall confirmation, with data-loss wording and protected system/Kairos packages |
| Recover from failure | Visible parse/compatibility/space/installer errors, refresh and retry; no automatic deletion of personal data |

Useful later extensions include recent/name sorting, importing documents, backup/export where an app supports it, and a per-app compatibility guide. An app store, background download service, root-based cache/data deletion and arbitrary filesystem manager are outside this first workflow. Their absence must not be presented as an implemented capability.

## APK inbox boundary

The host creates `/mnt/base-us/kairos/apks` (USB path `kairos/apks`) and binds only that directory at `/kairos-apks` in the container, read-only with nosuid/nodev/noexec. The mount is private and non-recursive; no native documents tree or writable host storage is exposed. Symlinked inbox ancestors are rejected. The application accepts only readable, nonempty direct `.apk` files up to 512 MiB, rejects symlinks/path traversal, and bounds the list at 256 files. Subdirectories and APK bundles are not installation inputs.

A non-exported provider gives the stock installer an exact read-only URI grant. It cannot write/delete files, list arbitrary host paths or serve arbitrary native files. No broad storage permission is requested. Android performs the final signature, package and space checks. Inbox APKs are retained until the owner removes them over USB; uninstalling an application does not delete its installer file.

Validation at the inbox checkpoint: Android 7 Kairos build passed in 20 seconds; the Linux JVM filesystem test passed valid files, traversal, empty files, directories and inside/outside symlinks. Host shell syntax and whitespace checks pass. Real private mount flags, installer URI consumption and physical UI remain unverified until device testing.

## Details, storage and uninstall checkpoint

The home has a separate Manage apps entry. The manager shows Android and Kindle available/total storage, discovers user-installed packages including packages without launch activities, and provides an application detail page. PackageManager's Android 7 PackageStats callback supplies app files, private/external data and cache; totals reject negative or overflowing measurements. Missing/failed/timed-out callbacks are unavailable rather than zero. Measurements are on demand, with stale callbacks rejected after navigation and no periodic refresh.

Kairos uses the fixed product's platform API to request PackageStats and requests only the normal GET_PACKAGE_SIZE permission. It retains its original signing identity and system/app location; it is not a privileged installer/deleter. The details page opens a launchable app, delegates advanced actions to Android app settings, and invokes the standard uninstall confirmation for a freshly revalidated user package. Kairos and system/updated-system packages are excluded. A completed removal is checked against PackageManager before reporting success and clears only Kairos's recorded launch history for that package.

Validation: Android 7 compilation passed in 17 seconds; JVM byte-accounting tests passed measured zero, unavailable values, MiB units and overflow rejection. Real PackageStats values, uninstall confirmation/cancel/success, package events and rendered layout remain pending device testing. No user app has been removed by this development step.

## Install and update checkpoint

Kairos 0.4 adds a USB inbox list and asynchronous APK inspection. The preview shows package/version, new versus update/reinstall, APK size, Android available bytes and signer certificate SHA-256. Checks reject unreadable/unsigned/unparseable packages, newer Android requirements, unsupported native ABIs, replacement of Kairos/system packages, mismatched update signers, downgrade versions and inadequate minimum staging headroom. The space preflight is a lower bound, not an exact installed-size estimate; Android makes the final decision. Parsing and native-library directory inspection do not execute APK code.

Continue opens Android's standard installer through the provider's exact read grant. Kairos requests no silent-install permission. Unknown sources are allowed by default (SettingsProvider overlay for new data images; a one-time boot step marked by `/data/system/kairos-unknown-sources.default` for existing ones), so the owner only confirms Android's installer dialog. An owner who later disables it in Security settings keeps that choice. The chosen inbox file is revalidated for name/path/size/modification time at handoff. Android validates the actual bytes/signatures during staging. Returning reports success only with Android RESULT_OK and the expected installed version. Cancel/failure remains visible with a retry path; updates do not clear app data and inbox sources are kept. Operation fields survive saved Activity recreation. A failed result does not imply an arbitrary package can be deleted to make room.

Validation: native ABI fixtures pass Java-only, ARMv7, legacy ARM and universal APKs, and reject x86/ARM64-only APKs. Android 7 compilation passed in 16 seconds. The packaged-DEX gate now requires the launcher, manager and provider definitions. Actual Android installer content-URI consumption, unknown-sources interaction, install/update/cancel and recovery remain pending; no success from these device cases is claimed yet.

## First device guard failure and mount repair

Virtual trial `manager-test.Fz3Epg` reached Kairos, then failed before installing the test runner or any fixture. The expected inbox mount was absent from the shell's mount table. Android 7 vold's `VolumeManager::unmountAll` tears down every startup mount below `/mnt/` and `/storage/`, including the original `/mnt/kairos-apks` target. The container now places the same narrowly scoped read-only bind at `/kairos-apks`, outside those managed prefixes. It does not change vold or expose another native directory. The first trial was stopped normally with native power restored to 0; its raw mount/phase evidence is retained privately. A rebuilt 17-second Android candidate and host update are prepared for a fresh mount guard and actual UI regression. This failed trial is not an install/uninstall acceptance result.

## Accepted virtual workflow

The repaired installed 0.4 candidate passed actual stock installer/uninstaller UI cancellation, install v1, in-place update v2 with preserved fixture data, downgrade rejection, uninstall and full cleanup in trial manager-test.489TzX. The normal GET_PACKAGE_SIZE callback rendered its measured categories. The optional additional raster-preview run was rejected before Android by the unchanged memory/headroom guard. See [OPT-049](../optimizations/049-kairos-app-manager.md) for separate failed/passed trials, package identity, measurements and remaining physical acceptance.

## Final selected-scope acceptance

The implemented first-workflow scope passed its acceptance under the historical 0.6 development label. Public versioning is now held at unreleased 0.1; use commits/checksums for intermediate builds. The acceptance evidence remains:

| Capability | Accepted evidence |
|---|---|
| Discover/open and metadata | rXGDIr rendered user-app home; VpuZxs observed virtual Fixture12 tap, alias focus and updated recency |
| Persist recent use | WywtIz preserved the exact private timestamp across different launcher PIDs |
| Install/update and preserve data | G4ZZK3 used the manager and stock installer, installed v1, updated v2 and rendered the unchanged private fixture marker |
| Cancel/remove | G4ZZK3 verified canceled install absent, canceled uninstall retained and confirmed uninstall absent |
| Storage and no-launcher packages | rXGDIr rendered numeric native/Android totals and Orion code/data/cache/total; its non-launchable test package appeared only in management |
| Invalid/missing metadata | Existing path/ABI/accounting contracts; real downgrade rejection and 0.6 Version unavailable assertion |
| Package events/recycling/trim | VpuZxs changed counts 2/16/15/16/2, reused rows and reloaded after real background trim |
| Runtime/recovery | mWYGQG validated repaired alarms; final runs report zero OOM; independent native checks confirm stopped runtime, original power and released locks/cgroups |

Trial identifiers in this table use the prefixes manager-test. or catalog-test. recorded in OPT-048/049/052. Pixel captures, private timestamps, original logs and signed diagnostic APKs remain outside Git. The chronological pending/failed checkpoints above are preserved rather than overwritten. Physical management/USB and long-suspend acceptance were not performed or silently substituted by these virtual tests. Future extension ideas remain possible follow-up scope, not claims of implemented features.
