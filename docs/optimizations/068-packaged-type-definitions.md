# OPT-068: Verify referenced Kairos type definitions in the delivery gate

- Type: build/delivery reliability for optimized code paths.
- Status: thirteen parser tests, three real APK positives and a stripped-class counterexample passed; no device change.
- Date: 2026-10-29, America/Los_Angeles.
- Related commits: follows `ae6538e`; implementation and this record are committed together.

## Problem and change

The existing APK gate verifies that the launcher, manager and provider have actual DEX definitions. OPT-067 adds a lazy fallback class that normal ASCII formatting need not use. Removing that helper's definition while retaining its type reference still passes the old entry-only gate, leaving a missing application class outside its coverage.

The gate now collects defined classes and type references from the primary DEX and contiguous secondary DEX entries. It requires every referenced type in `org.kairos.launcher` to have a definition in that loaded set, normalizing array references to their component type. Platform/foreign classes and primitives do not need app definitions. The three known entry definitions remain mandatory; the existing defined_classes helper still returns just its declaration set.

Secondary entries follow the actual Android 7 build's DexFile loading order: classes.dex, classes2.dex, and onward until the first absent entry. A definition placed after a gap does not satisfy a missing type. The primary build source confirming that sequence is retained privately from `art/runtime/dex_file.cc`.

This checks the current product's self-contained app namespace; it is not a signature checker, complete DEX/ART verifier, superclass validator or discovery of arbitrary reflection-only classes. Known manifest entries retain their explicit requirement. No device code, permission, version, host loop or user-data change occurs in this tool-only step.

## Counterexample and real-artifact results

The preserved OPT-067 APK has 58 definitions and all its own referenced types are defined. A private negative fixture removes only the lazy holder class_def, keeps the type reference, adjusts the class-definition count/map and refreshes the DEX SHA-1/Adler32. It deliberately invalidates APK signing data and is never installed or claimed fully ART-verified. This tests the delivery parser's class-coverage boundary, not the Android installer's signature behavior.

| Actual artifact / controlled alteration | Previous gate at ae6538e | Candidate gate |
|---|---|---|
| Storage-timeout APK | Accept, 57 definitions | Accept, 57 definitions |
| Cached-Pattern APK | Accept, 57 definitions | Accept, 57 definitions |
| ASCII/lazy-fallback APK | Accept, 58 definitions | Accept, 58 definitions |
| Same ASCII APK with holder definition stripped | Accept, 57 definitions | Reject, missing AppDetails$VersionPattern |

All four observations remain in [068-launcher-gate-checks.tsv](data/068-launcher-gate-checks.tsv). These are coverage/rejection results, not startup or memory improvements. The three historical positives remain usable by the new gate; it does not hard-code the latest internal helper name as an additional entry requirement.

## Tests and scope

All thirteen focused tests pass on macOS and Linux. Minimal table-level fixtures cover direct/array own references, missing declarations, permitted platform/primitive references, contiguous secondary definitions, a secondary gap, required entry declarations, backward-compatible defined_classes output, long ULEB128 descriptors, bad checksums and out-of-range descriptor/class indices. These generated unit APKs test tables and are not bootable Android applications.

The actual build APKs above provide separate positive evidence beyond the table fixtures. Real execution of the lazy fallback and current Android UI behavior remain pending on the device. This gate does not replace those checks or claim that a structurally complete APK cannot fail for other reasons.

## Reproduction and rollback

Run `python3 android/tests/test_launcher_apk.py`, then the verifier on each preserved real APK. In ignored `android/private/manager-lifecycle-20261029/`, `make-missing-holder-fixture.py` regenerates the negative fixture from Kairos-ascii.apk. Compare it with the preserved verifier exported from `ae6538e`; the original accepts 57 and the new gate rejects the missing type. Keep this altered APK outside deployment kits.

Raw logs/notes are `launcher-gate-linux.log`, `missing-holder-gate-result.json`, `missing-holder-fixture-note.txt` and `android-dex-load-source.log` in that same private directory. The packager already invokes this verifier before creating a runtime kit, so it needs no new installer or runtime dependency. Revert this commit to restore the earlier entry-only gate. Public version remains 0.1.
