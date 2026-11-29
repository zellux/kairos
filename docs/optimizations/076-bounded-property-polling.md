# OPT-076: Poll readiness inside one bounded guest entry

- Type: startup wait quantization; gated experiment.
- Status: Device cohort passes; two-pair mean 26.645 → 24.91 s, with only 0.495 s post-boot difference; default adoption separate.
- Date: 2026-10-30, America/Los_Angeles.

ANDROID_READER_POLL=fast checks each existing readiness property every 200 ms inside a single container shell. Each wait retains its previous finite duration (five checks per former second), fails immediately if getprop fails, and publishes no readiness on exhaustion. The managed command retains the existing 120-second hard outer budget, lease validation, execution-time init identity and owner-controlled worker process group. The longest inner wait is 60 seconds. No perpetual daemon or host wake operation is added. Cancellation/recovery continues through the existing owner.

The legacy path remains the default and can be selected explicitly. Java-service discovery and drawn-window checks are deliberately unchanged in this experiment. Removing their separate costs at the same time would obscure the property-loop result. No runtime binary or application changes are required.

The 17 real-bootstrap fixture cases pass locally in 13.541 s and on Linux in 1.991 s. New cases execute the actual guest loop and verify success, finite non-ready timeout, command failure and rejection of an unknown mode before guest mutation. Existing package/profile/service ordering and old-runtime compatibility checks remain. The immediate-ready integrated Kairos fixture still uses 17 checked namespace entries; the proposed saving is fewer entries during waiting and less one-second readiness rounding, not fewer required checks.

Private fixture output: android/private/fast-property-poll-20261030/. A first transfer used a nonexistent android/ subdirectory and transferred no source; the corrected invocation uses the existing kindle/ and tests/ fixture layout. There is no device performance claim yet. Compare modes with identical controls/runtime artifacts, fixed 384 MiB, preserved failures and completed recovery before adopting a default.

## Isolated device cohort

The installed 57-payload host kit is SHA-256 bffb20766c453622dbef6c665343161c1ca0d124fab615e4da4cb3fd16769990, built from d2f6494. The private install wrapper retained a stale source=bda1a41 display label; that label is not the package source identity. Its verified archive and actual payloads are authoritative. The kit defaults to the measured capability-gated integrated bootstrap, while fast polling and HOME reuse remain opt-in. Installation preserved a complete old host kit and verified the stopped native UI.

Seven more fixed-384-MiB virtual runs passed, with integrated bootstrap and the same old explicit-launch Kairos APK on both sides. Validation/warmups were 25.60 s legacy and 25.50 s fast, excluded from the following four measured samples:

| Pair | Legacy request → app.ready | Fast request → app.ready | Difference |
|---|---:|---:|---:|
| First | 27.36 s | 25.54 s | 1.82 s faster |
| Second | 25.93 s | 24.28 s | 1.65 s faster |
| Mean (two per mode) | 26.645 s | 24.91 s | 1.735 s / 6.5% faster |

The corresponding post-boot means are 9.925 → 9.43 s, a smaller 0.495 s difference. Earlier boot phases also varied; do not attribute the entire full-start difference to property-loop rounding. No physical panel latency, cold-boot distribution or CPU-overhead reduction was measured. The WeRead fast-poll correctness start took 49.62 s and passed actual app readiness/network/recovery; it is excluded from Kairos timings. Every run reached approximately the 384 MiB cap, with zero OOM kills at capture. All sessions stopped, original power value 0 was restored, and no physical display/touch was acquired.

Complete numeric tables: data/076-polling-phases.tsv and data/076-polling-summary.tsv. Private evidence is cohort/kairos-poll-compare.H3mbJw/ under the experiment directory. This supports a small bounded-wait improvement; keep legacy rollback and assess HOME independently. The ART trial was compiled on the build host during this cohort but was not installed on Kindle.

## Default adoption

Fast property polling is now the source default after the complete device cohort. ANDROID_READER_POLL=legacy retains the previous one-second/entry path. Twenty-three real-bootstrap cases pass on macOS (16.716 s) and Linux (2.403 s); the guest getprop fixture now exercises and records both paths consistently, and an explicit rollback case verifies the old orchestration. HOME reuse remains opt-in. This adopts the bounded waiting behavior, not an assertion that all observed early-boot variation was caused by it. Deployment is recorded with the next verified host artifact.
