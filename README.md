# WeRead on Kindle

Run the original WeRead e-ink Android app on a jailbroken Kindle Colorsoft using a private Android 7.1.2 container. Open **Kairos** in Kindle Library, choose WeRead or another installed app, and use the pull-down menu to switch apps or exit. KOReader is not a dependency.

## Status (2026-10-29)

Real-device trials have verified the container, Binder, memfd, software GLES/SurfaceFlinger, e-ink output, private FUSE storage, isolated networking and certificate-verified HTTPS. The original signed WeRead e-ink 2.1.2 APK is installed; QR login, retained login, bookshelf and reading pages work. Earlier bounded foreground sessions verified exclusive touch and a responsive native Kindle home after restoration. The owner found partial refresh smoother and the text clear.

The standalone owner, full-size reader, real pull-down menu/continue/return and restored native-home interaction pass device checks. The accepted short sleep/wake profile returns directly to the reader without the earlier native-home/black transition; normal page turns and exit were confirmed afterwards. Headless startup, cancellation, independent watchdog recovery, real filter death and physical touch gating also pass.

The Library entry is installed and real launch/reading/return now pass. The owner reports an initial wait followed by an acceptable reading experience. The observed host request-to-content time was 63.08 seconds. Native caller descriptors and directory-mask differences are handled at the container boundary. Long reading, kernel suspend/hibernation and battery behavior remain unmeasured. See [session evidence](docs/reader-session.md), [gesture checks](docs/reader-gestures.md) and the [acceptance ledger](docs/reader-acceptance.tsv).

The multi-app launcher and manager is **Kairos**, an unreleased **0.1 development build**. Git commits and artifact checksums identify builds; routine changes do not increment the public version. It lists installed apps with version/recent-launch details and shares one Android session when switching apps. Manage apps provides a USB APK inbox, inspected Android-confirmed installation/update, per-app code/data/cache measurements, available storage and Android-confirmed uninstall. Actual virtual install/cancel/update/private-data retention/downgrade/uninstall, numeric storage/raster checks, recent-use process persistence, 16-entry recycling/trim and cleanup passed; physical management acceptance remains separate. The selected slate-and-gold threshold identity is installed. Normal sessions require at least 384 MiB plus the unchanged native reserve. Repeated reader rendering still has visible delay. The standalone WeRead Library shortcut was removed; WeRead and its private data remain inside Kairos. See the [manager guide](docs/app-management/user-guide.md), [validation record](docs/optimizations/049-kairos-app-manager.md) and [Kairos development history](docs/kairos-launcher.md).

## Performance

Each optimization has a separate English record with changes, conditions, measurements and adoption/rollback decisions in [the optimization archive](docs/optimizations/README.md). Measurements use different cohorts; consult each record before comparing numbers.

- Accepted hot-profile AOT: at 384 MiB, application content-window time fell from 43.432 s with the original speed AOT to 20.061 / 18.968 / 18.557 s, with identical reader frames and no OOM kills ([OPT-026](docs/optimizations/026-profile-guided-aot.md)).
- Current OAT mapping advice: two complete off/on pairs reduced median cold task reads from 96.71 to 20.68 MiB and content-window time from 13.836 to 11.285 s ([OPT-034](docs/optimizations/034-oat-mapping-readahead.md)). These times exclude Android boot and physical panel completion.
- Kairos avoids three redundant queries/row rebuilds over three ordinary returns while its process survives ([OPT-041](docs/optimizations/041-kairos-catalog-reuse.md)). RGB565 halves home/menu backing capacity, saving 12.344 MiB for the three measured producer buffers; whole-runtime peak remains unchanged ([OPT-043](docs/optimizations/043-kairos-opaque-buffers.md)).
- Long reading, comments and menu interactions still need broader coverage. A received input event is not proof that a comment panel has finished loading.

## Development and use

- [Kairos launcher, shared-session use and candidate status](docs/kairos-launcher.md)
- [Per-app compatibility, including installed Orion Viewer](docs/app-compatibility/README.md)
- [Launch, return, installation and removal](docs/launch-and-return.md)
- [Production session, recovery and acceptance status](docs/reader-session.md)
- [Android build and diagnostic commands](android/README.md) (historical development notes)
- [Reproducible reading benchmarks](docs/performance-bench.md)
- [Optimization archive](docs/optimizations/README.md)
- [Device capabilities and earlier experiments](poc/README.md)
- [Repository scope and retired native route](docs/repository-scope.md)

## Repository layout

- `android/device/`: Android product, graphics/input/container integration and Kairos application sources.
- `android/patches/`: AOSP patches needed to run the Android environment on this Kindle.
- `android/kindle/`: host launch, display/input ownership, power, recovery and diagnostic scripts.
- `android/tests/`: isolated contracts and disposable virtual-device UI fixtures.
- `docs/`: current usage, compatibility, architecture and per-change evidence.
- `poc/`: historical Android Binder/device bring-up evidence.

The separate native WeRead protocol/client port was retired and removed. Android C/C++ adaptation and native Kindle lifecycle integration are still part of the supported Android route. Historical development notes do not define the current build or installation workflow.

Runtime updates preserve data.img, the signed APK, login and cached books. Commit each verified logical change separately. New code, documentation, measurements and commit messages use English; private screenshots and user content remain outside Git.
