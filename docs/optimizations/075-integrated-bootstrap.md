# OPT-075: Reuse the required controls VM for storage, settings and network setup

- Type: serial bootstrap process reduction; gated experiment.
- Status: Corrected device cohort passes; measured mean 28.32 → 25.71 s; capability-gated adoption recorded separately.
- Date: 2026-10-30, America/Los_Angeles.
- Related work: follows native query `ec8db0d`; preserves the installed caller/progress protocol.

## Candidate and compatibility

ReaderControls already starts for cancellation, input filtering and session power ownership. The integrated mode performs the existing user-unlock, writable-emulated-volume and temporary-byte FUSE readback checks inside that process, then verifies the three animation settings through Settings provider/Binder. Values are written only when they differ from the existing required string 0, and every value is read back. No settings XML is parsed. Storage readiness is published only after those checks succeed; the existing controls-ready/input/wake checks remain.

The same process starts a bounded private-Ethernet configuration thread using the legacy static address, gateway, DNS and connectivity checks. Kairos can open while this independent setup finishes. WeRead still waits for the network-ready property, preserving its current bootstrap requirement. Failure is logged and published separately. The legacy boot/network probe services remain unchanged for controls and diagnostics.

A matching init capability marker advertises bootstrap version 1. Host mode ANDROID_READER_BOOTSTRAP accepts legacy, integrated or auto; this candidate defaults to legacy until a device comparison supports adoption. Forced integrated mode rejects an old runtime. Auto uses integrated only with the matching capability, otherwise legacy. The selected mode is recorded in bootstrap-profile.txt. This prevents a new host kit from silently expecting an old controls jar to publish new readiness.

The existing 384 MiB minimum, 64 MiB reserve, execution-time identity checks, command budgets, private namespace and ordered recovery are unchanged. No physical display/touch is acquired by the planned comparison. The independent controls service remains root; no extra application permission, platform signing or Kairos UI change is introduced. The legacy's virtual wake is replaced by the controls service's existing wake ownership, not a new host wake policy.

## Offline results

Thirteen real-bootstrap fixture cases pass locally and on the matching Linux fixture, including legacy fallback, explicit legacy on a new runtime, rejection of forced integrated on an old runtime, exact package matching, service/setup failures and both app profiles. The Kairos fixture reduces namespace entries from 21 to 17; it does not separately start boot-probe or reader-network and does not run the settings shell helper. This is a structural fixture count, not a measured device time or process-memory saving.

The initial 89-case Linux run retained a sleep/wake fixture failure in an already-documented status-zero cancellation assumption; test-only correction `be2cacc` requires the full transition/recovery boundary and allows the known status 0/1 race. The corrected run passes all 89 applicable Linux cases in 69.584 s and all twelve unprivileged recovery shell suites. The stale local-only UI-memory fixture is deliberately excluded, as in prior checkpoints. Preserve full-linux.log and full-linux-fixed.log separately in ignored android/private/integrated-bootstrap-20261030/.

Android 7 controls/ramdisk compilation passes in 24 s. The candidate jar contains 18 defined classes, including ReaderStartupChecks and the existing controls/filter entry points. The runtime kit contains exactly two hashed payloads, with no ART, services, APK, boot image, odex or userdata change:

| Artifact | Bytes | SHA-256 |
|---|---:|---|
| runtime-update.tgz | 21,910 | `0e0dbb91bee74af41c662ec72057aa859cd7d7b4c9517e88241ec92299cf8b3d` |
| kindle_reader_controls.jar | 17,942 | `b231c794fa673c240c014223e9c92d5f0b62da65ec9f68480d89f9dcb7c0817c` |
| root/init.container.rc | 10,291 | `1be643b6424f568109f2dae0ed6046b4313fb624f9a2d75304a3bc820f7da0cc` |

The accepted controls jar (`bdceb001f73062857c7cd15c3f3eefd92694f7e7c00534e0d27ea0ca044b1691`) and init (`7ce79d515f055f7cf5263c5c8b1a0265edbdb21cb405d64efb1faf6552151ad2`) are preserved on the build host before compilation. Private kit/build/fixture output is under android/private/integrated-bootstrap-20261030/. Public development version remains 0.1/code 6; no APK is updated for this experiment.

## Device comparison and decision

Install only while stopped with the existing copied-image/hash/filesystem-check installer. Preserve an existing system.img.prev separately before replacement, retain the old init file and do not change data.img or the accepted AOT. First verify legacy mode on the same candidate binary, then integrated mode. Count a trial only with app.ready, selected-mode evidence, expected bootstrap/network markers and completed recovery; preserve admission rejection, sleep cancellation and all exceptions.

Compare multiple bounded virtual-only 384 MiB runs with alternating modes and the same runtime/host artifacts. Keep validation/warmup attempts separate from measured cohorts. Record complete phase tables, memory peak/limit hits and helper results; do not turn removed VM invocations into an assumed 8–10 second saving. FUSE/settings/network/root-API behavior, actual time and memory still require device validation.

If integrated fails or does not help, keep legacy as default. ANDROID_READER_BOOTSTRAP=legacy selects the old orchestration on the candidate runtime. Full rollback restores the accepted image/init and matching host kit while stopped. Later HOME, polling, readahead and pixel-format experiments must not be attributed to this cohort.

## First integrated warmup rejected; external-provider correction

The initial two-file kit and full 57-payload host kit were installed while Android was stopped. The existing accepted system image/init and the older previous image were preserved separately. A same-binary legacy warmup passed. The following integrated warmup failed before storage readiness: the standalone root controls VM is not registered as an application with ActivityManager, so ContentResolver acquisition of the Settings provider threw SecurityException. The existing storage timeout then caused ordered recovery. No measured cohort or physical takeover followed; power state returned to its original value 0. Preserve this failed validation independently from performance samples.

The corrected helper follows the target Android 7 SettingsCmd protocol: acquire the external Settings provider through ActivityManager with a Binder token, pass root as the calling package and user 0 explicitly, read/write/read back the three global animation settings, and release the external reference in finally. Storage readiness still requires every check to pass. This changes neither provider permissions nor XML files. The normal mode remains legacy pending a successful device cohort.

The corrected controls target builds successfully in 22 s. The isolated replacement kit contains only the controls jar, retaining the installed capability init and accepted ART/services/APK/AOT:

| Artifact | Bytes | SHA-256 |
|---|---:|---|
| Corrected controls jar | 18,354 | `cc1af0a1f545dc1f93621d03dfb973e863d8547880bd454f612694b78cc6a43a` |
| One-file runtime kit | 18,693 | `d5889e849c0afcf1345b95c43307192835120500aa9cf586f9daf811de9a073e` |

Private build, rejected-cohort and corrected-kit evidence remains in android/private/integrated-bootstrap-20261030/. The first integrated failure is an API-correctness finding, not a slow-start timing sample.

## Corrected-device cohort

The corrected one-file kit installed through the stopped-state copied-image workflow, preserving the original accepted image as system.img.accepted-before-integrated-fix-20261030 and the earlier inherited backup separately. Read-only verification confirmed controls cc1af0a1, accepted ART 2ae4f02f and services 268f32d9. Neither APK nor AOT changed. The original failed jar remains in its distinct two-file kit and intermediate image.

Seven bounded virtual-only runs completed with fixed 384 MiB, identical host/runtime artifacts, legacy one-second polling and explicit Kairos launching. Both validation/warmups passed, followed by four alternating measured Kairos starts and an integrated WeRead correctness start. All passed mode/storage/settings/network evidence, real app readiness, stopped recovery and original power value 0. No physical frame/touch was acquired. Private evidence: cohort-fixed/kairos-bootstrap-fixed.aAB3Zp/ under the existing experiment directory.

| Measured pair | Legacy request → app.ready | Integrated request → app.ready | Difference |
|---|---:|---:|---:|
| First | 28.98 s | 24.55 s | 4.43 s faster |
| Second | 27.66 s | 26.87 s | 0.79 s faster |
| Mean (two per mode) | 28.32 s | 25.71 s | 2.61 s / 9.2% faster |

Post-boot means are 12.00 → 9.41 s. Warmups (30.30 / 24.74 s) and the WeRead correctness run (45.85 s) are excluded from that comparison. This is a small sequential same-device cohort with warm filesystem state, not a cold-start distribution or a guarantee of the estimated 8–10 second improvement. Retain both pairs and their variability. Every run reached the 402,653,184-byte cap; measured limit hits were legacy 2933/2257 and integrated 2495/5214, with zero OOM kills at capture. No memory-pressure reduction is established. The memory snapshot precedes final cleanup; it is not a full-session final counter.

Public numeric evidence: data/075-integrated-cohort-phases.tsv and data/075-integrated-cohort-summary.tsv. This supports enabling the capability-gated auto path in a separate change, retaining explicit legacy rollback. HOME/polling/ART/pixel-format changes were not installed during this cohort.

## Capability-gated default adoption

Following the complete corrected cohort, the production bootstrap now defaults to auto: matching capability version 1 selects the integrated helper; an older runtime uses the legacy probes. Explicit ANDROID_READER_BOOTSTRAP=legacy retains the original orchestration. Twenty-two real-bootstrap cases pass on macOS (16.262 s) and Linux (2.539 s), including the new default-selection case, explicit rollback and rejection of forced integrated on an old runtime. HOME reuse and fast polling remain opt-in, so their unmeasured effects are not included in this adoption.
