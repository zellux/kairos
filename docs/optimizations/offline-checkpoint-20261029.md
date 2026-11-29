# Offline optimization checkpoint, 2026-10-29

The [subsequent owner/power checkpoint](owner-checkpoint-20261029.md) supersedes this initial host candidate with OPT-062–064. The runtime archive is unchanged. The original measurements and artifact identities below remain historical evidence.

The owner has no physical access to the Kindle. This checkpoint prepares an unreleased 0.1 candidate without acquiring the physical screen/touch, requesting an unlock, changing power state or installing on the device. The previously accepted device build remains installed. Each independent change and measurement has its own record; the following table is an index, not a combined speedup claim.

## Candidate changes

| Record | Result and scope |
|---|---|
| [OPT-053](053-managed-app-label-snapshot.md) | Manager resolves labels once per query; 16-app fixture calls 108 → 16. Lightweight snapshots retain immutable rendered descriptions; scrolling does not rebuild row text. |
| [OPT-054](054-bootstrap-container-entries.md) | Fixed ready-path bootstrap container entries 48 → 21; setup order, failures and five-service readiness remain checked. |
| [OPT-055](055-apk-path-allocation.md) | Generated 20,003-entry ZIP scan allocates 12,866,728 → 6,225,912 host Java bytes; compatibility and entry-count bound retained. |
| [OPT-056](056-manager-query-bound.md) | One running read plus newest waiting read per Activity. A 33-request blocked burst executes two reads; idle workers expire and later queries restart correctly. |
| [OPT-057](057-log-parser-deduplication.md) | Local-only log analysis retains relevant timing lines. Noise-heavy fixture median Python peak 15,907,928 → 24,834 bytes with identical timing output. No device deployment needed. |
| [OPT-058](058-label-codepoint-bound.md) | Oversized labels skip a full code-point count with identical Unicode truncation. Extreme-string host CPU improvement is not an ordinary-label/startup result. |
| [OPT-059](059-bootstrap-identity-validation.md) | Fixed ready-path validation attempts 46 → 25. The execution wrapper checks live container and saved framework identity; generic diagnostics retain their live-container gate. |
| [OPT-060](060-builtin-oom-parser-rejected.md) | Rejected candidate: builtin parsing incorrectly accepted an injected read error. Original OOM parser and tests are byte-identical to the prior implementation. |
| [OPT-061](061-streaming-capture-png.md) | Local-only capture conversion streams rows into a complete PNG. Generated HAL-size fixture median Python peak 19,634,867 → 346,089 bytes with identical decoded pixels; failed publication preserves previous output. |

No new AOT, ART, service configuration, memory limit, reserve, refresh waveform, signed reading app or app data changes are included. Device startup/interaction, memory/PSS and battery effects of this candidate remain unmeasured. OPT-054 and OPT-059 use different successive controls; their percentages must not be added.

## Verification

- Current Linux fixture run: 41 Python tests and 12 unprivileged shell suites pass. The shell suites cover display/framework/foreground recovery, mutex death, host UI identity/signals, stale lifecycle/network ownership, reader leases, native launch handoff, memory admission and sleep/wake ordering.
- Subsequent local-tool change: all four PNG conversion tests pass separately on macOS and Linux. This does not change the prepared device payloads or substitute for device acceptance.
- Final Java run: nine suites pass together against the final sources: APK filesystem, app metadata, storage accounting, catalog/Unicode, managed ordering, latest-query lifecycle, ABI/archive limit, pull-down recognition and startup milestones.
- Additional stress: 30 initial latest-query lifecycle runs pass; ten idle-expiry/recreation runs pass after that follow-up.
- Android 7 Kairos builds pass after each APK change; the final label build takes 16 seconds. Packaged DEX contains 57 defined classes and the required Activity/provider definitions.
- AAPT confirms versionName 0.1, versionCode 6, min/target SDK 25. No development version bump is introduced.
- All 38 runtime and 55 host payload hashes pass. Against the accepted historical 0.6 kit, only Kairos.apk plus its runtime manifest and the two host scripts plus their manifest differ.
- Accepted ART, controls jar and repaired services.jar hashes remain identical. The package directory contains exactly the two update archives and two checksum files, with no disposable test APKs.

The initial remote fixture run failed on missing init/parser dependencies, before any device action. The completed runs use the existing build-host fixture tree, matching current recovery/test sources, updated targeted files and the init file already present in the build tree. Unrelated old namespace/catalog diagnostic copies in that tree are not exercised by these offline suites. The unchanged current init/service-name contract also passes locally. A bulk repository upload was rejected by automatic approval; no bulk upload occurred, and targeted existing-fixture validation completed instead.

Raw results remain in ignored `android/private/offline-optimization-20261029/`, including `offline-linux.log` (failed fixture setup), `offline-linux-complete.log`, `offline-linux-final.log` and `final-java-contracts.log`. Generated benchmark inputs contain no book/account data. Anonymous benchmark samples are linked from each numbered record.

The later PNG-tool run is retained in `png-linux-tests.log`; its source and benchmark are recorded in OPT-061. It adds no APK, service, runtime or host payload change.

## Prepared candidate identity

Runtime source: `9912d6f`. Host source: `751ba03`. Later rejected-experiment/documentation commits do not change either payload. Package-only directory: ignored `android/private/kairos-offline-candidate-20261029/package/`. Private `BUILD.json` records the exact hashes and undeployed status outside that directory.

| Artifact | Bytes | SHA-256 |
|---|---:|---|
| runtime-update.tgz | 7,686,510 | `03f881ffe23c2d14290a710a83054e0b2862ac3b7a9965bdfe68b579f615add9` |
| reader-host-update.tgz | 133,543 | `96382f599df18c44c0e13581c830c6b84f9895f75addf34321d5f9985efeee2e` |
| Kairos.apk | 37,536 | `26778cf3da2572cf65d0720e867318dd1b7f25dc7c3f7b6e4268d85acf3a381b` |

Runtime differences are `system/app/Kairos/Kairos.apk` and `RUNTIME_SHA256SUMS`. Host differences are `android-reader-boot.sh`, `android-shell.sh` and `READER_SHA256SUMS`. Package filenames alone do not identify a development build; use the hashes and source commits above.

## Next device measurements

When the device is available, first verify stopped state and unchanged memory admission, then deploy the matching runtime/host pair using the existing installers. Run bounded virtual-only startup/cancel/recovery and manager navigation/inspection checks; preserve every attempt and the original power value. Compare request-to-controls/application phases and query logs under the same budget/cache conditions, rather than substituting these host work counts for device latency. Physical panel, touch, USB copying and long sleep/battery acceptance remain separate and cannot be completed without owner access. No foreground test is scheduled by this checkpoint.
