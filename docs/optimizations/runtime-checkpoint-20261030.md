# Runtime experiment checkpoint: 2026-10-30

This checkpoint records the common artifact/deployment boundary for OPT-077/078/080. Individual optimization records keep their changes, measurements and adoption decisions separate. All device work here is virtual-only at fixed 384 MiB with the unchanged 64 MiB host reserve; physical screen/touch acceptance is not implied.

## Installed artifacts

| Component | SHA-256 |
|---|---|
| Full host kit, source a3e1238, 57 payloads | `c626d54733d27fdcd2d75bd62b2ab178c0df6a91caa6c60cc006698a324ec732` |
| Isolated runtime kit, 5,544,601 bytes, three payloads | `2eb94db80f771ce8785871642cb08ecdbd6092cc267efbb92c49003e33494a0d` |
| Trial ART, 5,894,256 bytes | `d2ac37e10f53be2aa5f2079a1de1137ca56abdf85c1d7ed72c077e0fdf3bfa0b` |
| Trial services.jar, 3,114,674 bytes | `ef981540f11397db209a9cbe3ce865d2f8c7bea4768c4a000e910f3d156e9ba6` |
| HOME migration probe, 7,927 bytes | `a19e9e8ac3eced92d11a120ca324b12d437d305fd6b284ff3b5510d07c44c619` |

The installed controls cc1af0a1 and capability init 1be643b6 are unchanged by this three-file runtime kit. The accepted signed WeRead APK and 82,641,320-byte AOT are unchanged. The HOME-capable Kairos APK ce2c6f28 was installed separately through PackageManager, preserving the previous APK; its development version is 0.1/code 6. Neither new reading flag nor RGB565 is enabled by default. Host defaults at this checkpoint are auto bootstrap, fast property waits and explicit HOME launching; subsequent HOME adoption is recorded separately.

## Installation and rollback

The stopped-state wrapper held the reader request lock, rejected active sessions, verified native UI/power state, used the existing copied-image/hash/e2fsck installer and verified all installed hashes through a read-only mount. It verified the original accepted image, corrected-controls image and rejected b231 image separately before reclaiming only that rejected intermediate system.img.prev. The rejected two-file kit and all original/inherited backups remain available. No unrelated backup or userdata image was deleted.

The resulting system.img.prev contains the immediately preceding verified controls cc1af0a1 plus accepted ART 2ae4f02f/services 268f32d9. It is the direct runtime rollback for the current init/host compatibility. The older original image remains system.img.accepted-before-integrated-fix-20261030; a full pre-integration rollback must restore its matching original init as well. Preserve these distinctions rather than pairing an old controls jar with the new capability marker.

After installation, USB free space was 292,500 KiB. Existing disk/headroom guards remain; another copied-image install requires reclaiming only explicitly identified generated intermediates or obtaining more space, not bypassing the guard. Screenshots, raw maps, profiler addresses, reading contents and controller logs remain in ignored private directories.

## Offline verification

The updated matching Linux fixture discovers 120 Python cases: 119 pass, one raster check skips because that interpreter lacks Pillow. All five native progress/raster cases pass separately on the Mac's bundled Pillow runtime in 0.038 s, covering the skipped case. All twelve existing unprivileged power/identity/foreground/display/network/reader/recovery shell suites pass. The full Linux run takes 76.203 s. Existing/new native VMA tests and the target-framework Java format selector pass separately; their build evidence is in their individual records.

Private deployment and full-suite evidence: android/private/memory-trials-20261030/. Later explicit off/on sessions must prove actual properties, advice/allocation markers, observed formats and page restoration before they count; presence of a new library alone is not optimization acceptance.

## Corrected trial kit and installed production defaults

The next stopped-state update keeps the same three runtime payloads: ART ae998600 (read-only shared font correction), services b9f3685f (effective-software allocation correction), and the unchanged HOME migration probe a19e9e8a. The corrected 5,544,770-byte runtime kit has SHA-256 6ee5f01a00341d3c720745f046a0699a6bf07f04e6c65b378ad6ca43ee4b2ae3. The full 57-payload host kit from fb64160 has SHA-256 60ca568685277c262bf79ec084453f778aefc4f132b7f5ecb52febe2a94fcc40. Its production defaults are auto bootstrap, fast property polling, preferred-HOME reuse, and all three reading/graphics experiments off.

The space-constrained update first verified the previous generated trial and the accepted cc-controls rollback image, including unchanged JNI runtime c9b8bba070864964c009369b29430c2912394cd098fa5b15d8b0536e00cfa9fb. It restored the accepted image as the copied-image install input and reclaimed only the previous generated trial; its complete three-file kit remains retained on both hosts. The standard hash/e2fsck installer then created the corrected trial, and a read-only mount verified every expected component. system.img.prev remains the accepted cc-controls/2ae4f02f-ART/268f32d9-services rollback. Original/inherited backups and data.img are preserved. No JNI font hook was built or installed.

A new virtual startup exercised the actual installed defaults with no boot/poll/HOME/reading override. It passed integrated bootstrap, home_reused=1, all-zero experiment profile, real app readiness/network/normal stop and original power restoration. Its 40.97-second first start after the services replacement is a cache/correctness warmup, excluded from performance comparisons. Numeric phases are data/077-installed-default-phases.tsv. Private install/default-startup evidence is in android/private/memory-trials-fixed-20261030/. The following matched-binary reading trials remain independent acceptance work.

## Final offline reproducibility checks

With the preferred-HOME default and the new direct-VMA validator in place, the matching Linux fixture passes 127 discovered Python cases in 74.664 s (126 pass, one Pillow raster skip). All twelve unprivileged recovery/power/network/ownership suites pass again. The unchanged raster/progress suite's five cases pass on the Mac's bundled Pillow runtime, covering the Linux skip.

Both ART patches and all six frameworks/base patches apply in order to clean files extracted from the target projects' HEAD revisions. The resulting oat_file.cc, both advice headers, WindowManagerService.java and the format selector match the exact builder sources byte-for-byte. This checks that the tested trial is reproducible from checked-in patches rather than depending on an unrecorded builder edit. Private logs: patch-stack-20261030/result.log and memory-trials-fixed-20261030/final-linux.log.

The observed StrictModeFlash surface is another possible retained-buffer target. Target source confirms eng builds force visual flashes unless the broader StrictMode suppression path is taken; setting only the visual preference false is insufficient, and broad suppression also drops debug policy/logging. No such suppression or SystemUI removal was applied here. A future visual-only change should preserve diagnostics and be measured separately from the completed cohorts.

## Accepted RGB565 host-default update

Following the owner's physical text/cover/return acceptance, host source `e7b9b85` enables eligible WeRead RGB565 windows by default, preserving `ANDROID_READER_RGB565=0` rollback. The stopped-state 57-payload host-only update and subsequent default-configuration background WeRead check both pass. Automatic memory selection chose 416 MiB; the actual reader active buffer was format 4, boot/font advice remained off, and normal stop/native UI/power recovery passed with no OOM kill. Runtime images, APKs and the accepted AOT are unchanged. Exact kit/script/rollback hashes and numeric evidence are in [OPT-080](080-reader-opaque-rgb565.md#installed-default-and-automatic-memory-smoke-check). Earlier all-off profiles above describe the preceding trial checkpoint.
