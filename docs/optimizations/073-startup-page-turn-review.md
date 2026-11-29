# OPT-073: Verify startup and first-turn optimization hypotheses

- Type: source review and current baseline.
- Status: completed review; bounded background baseline retained; implementation/experiments have separate records.
- Date: 2026-10-30, America/Los_Angeles.

## Updated baseline

The owner's proposed directions are useful hypotheses, not measured gains. The older OPT-046 sample is no longer the only timeline. Installed OPT-071/072 has an owner-observed Library launch (Quapoz), and its subsequent normal recovery now has native.retained/native.release/done, stopped state and ordered foreground recovery markers. This resolves the earlier exit-correlation question. Native progress advancement and absence of home repaint were already owner-confirmed; no further physical session was started for this review.

A new virtual-only 384 MiB baseline, private controller `/var/local/kairos-startup-baseline.rvDFAR`, uses the installed legacy bootstrap and current host handoff code, with a ten-second reading limit and automatic recovery. Requested-to-app.ready is 29.64 s; boot.completed-to-app.ready is 13.37 s. Its phase table is [073-current-startup-baseline.tsv](data/073-current-startup-baseline.tsv). Container-ready to Java-services is 10.65 s, boot completion adds 4.23 s, storage 4.07 s, controls 2.90 s, app-launch preparation 3.56 s, and launch-to-ready 2.84 s. Power is 0 before/after, and stopped state is verified. One uncontrolled background run is not a matched cold-start distribution, a Library-to-panel duration or evidence for an 8–10 s saving.

## Decisions from the exact Android 7 build source

| Direction | Assessment and execution policy |
|---|---|
| Kairos as HOME | Reasonable, but requires a preferred-home migration/fallback plan. The framework finishes boot as the frontmost activity becomes idle and boot animation completion permits it; sys.boot_completed does not itself prove Kairos has drawn. Kairos is a non-privileged system APK, whose positive intent-filter priority is capped to zero. Merely adding HOME cannot safely resolve two home apps without a chooser. Keep Launcher2 until the replacement HOME and rollback are verified. |
| Fewer Java VMs | Prioritize consolidation of storage/settings/network setup with a required process. Preserve private storage readback, input filter readiness, wake ownership and failure recovery. Parallelize only independent work and retain explicit errors; do not weaken admission to make a candidate boot. |
| Native package query | Supported alternative is cmd package list packages --user 0 with exact output matching. This build has no cmd package path command. A filtered package prefix must not count as the target package. Measure the actual query before adopting it. |
| Settings XML | Prefer Settings provider/Binder access in an already-running process. Directly parsing settings_global.xml risks stale provider state, schema differences and bypassed verification; no XML fast path is adopted. |
| Polling | Shorter polling in one bounded namespace entry is worth testing. Preserve execution-time identity and cancellation, and measure extra native polling CPU rather than assuming seven fixed half-second savings. Displayed/WaitResult and a drawn UI remain distinct from panel completion. |
| SystemUI removal | Defer. Keyguard, boot, permission and framework dependencies plus previous failures make this a separate experiment after simpler wins. Kairos's pull-down menu is insufficient proof that the package can be removed. |
| Boot-OAT/font MADV_RANDOM | Reasonable default-off, WeRead-scoped experiment. The boot OAT is inherited from zygote, while fonts are mapped by other code; extending only the existing app-odex filename predicate does not implement both. Do not alter all zygote children or enable it globally without comparisons. |
| Opaque RGB565 | Reasonable gated experiment if allocation metadata and producer/consumer format agree and alpha surfaces are preserved. SurfaceFlinger must not relabel an existing RGBA buffer as RGB565. Select a correctly scoped allocation/window-format boundary and verify actual raster/text quality before adoption. |
| Memory/first-turn evidence | Memory pressure is well supported, but comment fault categories are not first-turn samples or percentages of bytes/time. Shared-memory faults do not by themselves prove file rereads. Obtain first-turn traces and inspect buffer ownership/release before attributing the bottleneck or adopting further AOT/system-package changes. |

The verified target sources are ActivityStackSupervisor.checkFinishBootingLocked/activityIdleInternalLocked, ActivityManagerService.finishBooting/ensureBootCompleted, PackageManagerService.adjustPriority and PackageManagerShellCommand.onCommand/runListPackages/runSetHomeActivity in the existing build tree. cmd package set-home-activity exists. Existing pm is an app_process wrapper. These version-specific code paths, not current Android documentation, determine compatibility.

All code/docs remain English, public development version 0.1/code 6 is held, physical input/display require owner presence, and the existing memory/native restoration safeguards remain. Experiments, failures and artifact identities are recorded independently rather than combining estimated gains.

Private baseline/source-query output is under `android/private/startup-optimization-20261030/`. No book/account content or raw fault addresses are included here. Readiness, I/O, RSS/PSS, cgroup limit hits, UI submissions and physical completion retain their separate definitions.
