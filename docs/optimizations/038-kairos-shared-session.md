# OPT-038: Kairos shared Android session

- Type: runtime integration and measurement.
- Status: headless navigation and recovery verified; physical acceptance pending.
- Date: 2026-10-29, America/Los_Angeles.
- Related commits: `5d7021d` app list, `ea6916d` shared session/menu, `dff55e6` release/entry, `f4980ad` packaged-DEX repair. Profile-aware smoke coverage and this record are part of the accompanying results commit.

## Change

Kairos adds a small installed-app list inside the shared Android framework. Return to apps reuses the launcher task and leaves Android running. Return to Kindle retains complete session teardown. The purpose is to avoid booting Android between applications; a launcher screen without a shared lifetime would not remove that cost. The original WeRead profile remains available.

## Conditions and metrics

Kindle Colorsoft, private Android 7.1.2 / SDK 25, software rendering, existing signed WeRead e-ink 2.1.2, accepted ART/AOT and direct image I/O. Each trial used a 384 MiB guest limit with 64 MiB host reserve. All trials were headless: physical frames zero, physical touch node absent. No owner observation of the panel is implied. Cache state is not normalized between these development attempts.

Startup is host request to Kairos's AMS-drawn window, not to WeRead content. A resumed Activity, focused window, asynchronous tap acknowledgement or startActivity result is not proof that content is displayed. Virtual composite screenshots provide separate visual checks. Capture-completion times are observation bounds that include diagnostic overhead, not precise rendering latency or physical panel completion.

## Results

| Session | Result | Observation | Recovery |
|---|---|---|---|
| `duKj12` | Failed APK | Valid manifest/checksum but 140-byte DEX with no classes; Activity ClassNotFoundException | Operator stop; cleanup 1.78 s; OOM 0 |
| `4z97mk` | Partial navigation | Kairos window at 33.40 s; visible user-app row, first reader content and exact list-raster restoration verified; initial repeat captured the list despite a resumed reader Activity | Menu exit; cleanup 1.85 s; OOM 0 |
| `zefDUy` | Settled navigation verified | Kairos window at 34.13 s; return/request reused init identity and retained app processes; repeat reader window focus at 3.78 s, capture at 6.15 s still list, capture at 13.24 s reader | Menu exit; cleanup 1.96 s; OOM 0 |
| `xFi1bE` | Startup cancel passed | Duplicate start idempotent; no late container after an additional five seconds | Request to stopped 2.76 s; cleanup 1.40 s |
| `LU1zD9` | Owner-death recovery passed | Kairos window at 34.79 s; only the recorded session owner was killed; detached watchdog recovered | Cleanup 1.67 s; OOM 0 |

The resource table and exact monotonic milestones are in [trials.tsv](data/038/trials.tsv) and [navigation-phases.tsv](data/038/navigation-phases.tsv). Guest limit hits were 4,571 and 3,970 for the two reading/navigation attempts; both reached the 384 MiB limit. No OOM kill occurred. This is evidence of memory pressure, not a claim that several apps can remain resident indefinitely.

In `4z97mk`, the first WeRead non-splash AMS window total was 15.631 s; the host observer detected it at 16.39 s after the tap request. The 1.65 s repeated-Activity observation is explicitly excluded as a completed launch because its screenshot still showed Kairos. In `zefDUy`, the first AMS content-window total was 16.655 s. Its warm repeat preserved the reading page; annotation rendering changed asynchronously, so full reader-raster equality is not claimed.

The first `zefDUy` return observer stopped too early because it tested Activity state immediately after the menu closed. A later focus read confirmed Kairos and the same session continued. The 61.05 s interval to that manual follow-up includes operator/tool delay and is not a valid return latency. Both this observer failure and the early stale frames are retained rather than converted into successful low latency samples.

## Conclusion and limits

Shared-framework reuse, installed-app discovery, tap-to-launch, return to list, repeated reader recovery and explicit exit are verified on the virtual screen. Startup to the launcher window was 33.40 / 34.13 s in the two navigation attempts, but this is a different endpoint from the earlier 63.08 s Library-to-reader trial and is not a direct speedup comparison. Warm reader rendering still has visible delay; precise switching distributions, another third-party APK, real Library launch, physical menu gestures, sleep/wake and battery behavior remain pending for Kairos.

## Reproduction and rollback

Build `Kairos`, `kindle_reader_controls`, `kindle_framework_probe` and `ramdisk`; run the runtime packager's DEX-definition gate and checksum-verified stopped-runtime installer. Use `ANDROID_READER_HEADLESS=1 ANDROID_READER_TEST_SECONDS=240 ./android-reader.sh start kairos`. Check physical frames and input absence before injecting virtual input. Review a private list image before selecting a row; verify focused windows and actual composites after navigation. Stop through the session menu or normal owner recovery.

Run `android-reader-smoke-test.sh --headless cancel kairos` and `--headless owner-death kairos` for the bounded recovery cases. `android-install-reader.sh install kairos` publishes the owned Library entry only after the background checks. The independent WeRead entry remains available. Before another runtime replacement, retain the accepted pre-Kairos system image at `kairos-candidate-20261029/system.accepted-before-kairos.img` and host scripts at `host-before.tgz`; restore only while stopped and recheck file identities. Never replace the private data image to roll back the launcher.

## Evidence

Private virtual images are retained under ignored `android/private/kairos-20261029/`. Device journals/logs remain in the named private session directories; only anonymous timings and resource values are checked in. The [development record](../kairos-launcher.md) preserves the empty-DEX diagnosis and APK identities.
