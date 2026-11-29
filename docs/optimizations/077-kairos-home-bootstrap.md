# OPT-077: Make Kairos eligible for HOME and reuse a verified preferred home

- Type: remove the redundant Android launcher path; gated experiment.
- Status: Same-APK device cohort passes; mean 26.695 → 21.375 s; synchronous migration/default adoption pending.
- Date: 2026-10-30, America/Los_Angeles.

Kairos now advertises MAIN/HOME/DEFAULT in a separate intent filter, retaining its normal LAUNCHER entry and singleTask activity. There is no priority override, privileged signing, new permission or Launcher2 removal. Android 7 caps positive filter priority for ordinary system apps; merely adding HOME cannot reliably select Kairos over another eligible launcher. Launcher2 remains an installed recovery option.

ANDROID_READER_HOME=reuse queries the actual resolved user-0 HOME through native cmd package resolve-activity. Only the exact Kairos component allows reuse; any other result keeps the existing explicit-launch path. The default remains explicit until preferred-home migration and the device experiment are verified. Selecting a preference is deliberately separate from the reuse flag at this stage; the flag does not silently change user preferences.

Reusing HOME skips the extra launch-probe VM and staged probe-copy/setup commands. It still requires an actual ActivityManager Displayed event, the resumed Kairos component and the existing OOM check before app.ready and physical handover. sys.boot_completed alone is never app readiness. The new app.home.reused phase distinguishes reuse from a fresh app.launch. WeRead always follows its own launch/content validation path.

The actual HOME-capable APK builds in 23 s; aapt xmltree verifies both filters and development 0.1/code 6. SHA-256: ce2c6f28437851d22998b575dc8c4981870ce0a20095b3678e434904337e48d2. Twenty-one bootstrap cases pass on macOS (15.972 s) and Linux (2.446 s), including exact preferred-component matching, explicit fallback, WeRead isolation and invalid mode rejection before mutation. Logs and APK inspection remain in ignored android/private/kairos-home-20261030/.

Device acceptance must select and resolve the preferred home using PackageManager, preserve an explicit Launcher2 fallback, then compare identical new APK/runtime artifacts with the two preferences. A same-APK comparison avoids attributing unrelated previously uninstalled launcher source changes or DEX layout to HOME. Do not remove SystemUI or infer a memory benefit before actual process/buffer measurements. No device latency claim is established yet.

## Preference persistence finding and migration candidate

The HOME-capable APK installed successfully in a virtual-only session, preserving the previous APK. Native PackageManager queries found both home candidates and verified the Launcher2 control preference. The first cohort's explicit warmup passed, and its in-memory switch to Kairos resolved correctly. The following boot nevertheless recorded home_reused=0; the expected-mode check rejected it and stopped normally. Neither run is a HOME performance sample.

Target PackageManagerService.setHomeActivity schedules package-restriction writes with the ten-second WRITE_SETTINGS_DELAY. The first controller stopped Android immediately after selecting/verifying the next preference, allowing the in-memory choice to disappear before that write. A repeat with the existing accepted probe respects that delay; its results remain a separate cohort.

The production candidate now lets the already-required system launch-probe VM migrate a compatible Kairos HOME preference when the host's reuse mode is requested. It verifies eligibility through PackageManager's actual HOME candidates, sets the exact activity, calls flushPackageRestrictionsAsUser(0), and verifies the preferred component. It does not write XML, add a VM or require privileged signing for the Kairos APK. An older APK without the filter logs unavailable and keeps explicit launching. Host reuse still depends on the resolved boot-time HOME and actual drawn/resumed proof; changing the preference during the first explicit launch cannot retroactively count as a reused boot. The resolved component is retained in home-resolved.txt for diagnosis.

This migration target builds in 17 s. Twenty-two bootstrap cases pass locally in 16.175 s and on Linux; they exercise the actual flag plumbing, old path and resolved-component evidence. Binder persistence itself still needs the candidate runtime device check before adoption; the host fixtures do not prove it.

## Persisted preference device cohort

The repeated controller allowed twelve seconds after PackageManager selection (the target's deferred write delay is ten seconds). All seven fixed-384-MiB virtual runs passed with identical HOME-capable APK ce2c6f28, controls cc1af0a1, accepted ART/services and the original probe. Integrated bootstrap and fast property polling were explicit on both sides. Both warmups were excluded, then two alternating measured pairs compared Launcher2 HOME plus explicit Kairos launch against persisted Kairos HOME plus reuse.

| Pair | Launcher2 / explicit | Kairos HOME / reuse | Difference |
|---|---:|---:|---:|
| First | 26.20 s | 20.85 s | 5.35 s faster |
| Second | 27.19 s | 21.90 s | 5.29 s faster |
| Mean (two per mode) | 26.695 s | 21.375 s | 5.32 s / 19.9% faster |

Post-boot means were 9.64 → 5.50 s. The remaining earlier-boot difference is retained without separately attributing every millisecond. At the readiness check, explicit samples reached 402,653,184 bytes and 2411/3779 limit hits; reuse samples peaked at 381,779,968 / 376,950,784 bytes (about 364.1 / 359.5 MiB) with zero limit hits. These snapshots precede subsequent preference selection and cleanup; they are not final whole-session counters or a process PSS decomposition. All captured OOM-kill counters were zero.

Warmups were 26.29 / 22.19 s. The reuse-configured WeRead correctness start was 41.66 s, correctly recorded home_reused=0 for the reader profile and passed network/app readiness/recovery; it is not a paired WeRead speed comparison. Every session stopped and restored original power value 0, with no physical frame/input ownership. The final control preference is Launcher2. Private evidence is persisted-cohort/kairos-home-persisted.Jug4Bf/; numeric tables are data/077-home-phases.tsv and data/077-home-summary.tsv.

This cohort establishes HOME reuse behavior and its startup benefit on the same new APK. It does not validate the newly built synchronous migration helper, which was not installed during these runs. That helper still needs a quick-exit/reboot check before source/default adoption, without substituting the controller's twelve-second delay for production persistence. Launcher2 and SystemUI remain installed.

## Synchronous migration device check and source adoption

The isolated trial runtime/checkpoint includes the newly built migration probe, while every reading/graphics flag remains 0. A first virtual Kairos start recorded the old Launcher2 resolved home, home_reused=0 and KAIROS_HOME_PREFERENCE_PERSISTED. Its app.launch → request.stop interval was 5.81 s, shorter than PackageManager's ten-second deferred write delay. The following new-container start resolved Kairos and recorded home_reused=1. Both completed expected readiness/network/stop/power restoration. This verifies the explicit persistence API on the target instead of relying on the controller delay.

The first run took 44.82 s, including the initial cold start after replacing services.jar; the next took 20.97 s. Both are correctness checks, excluded from the earlier same-artifact performance cohort. Numeric phases are data/077-migration-phases.tsv. Private evidence: migration-result/kairos-home-migration.HB77tb/.

The source default is now reuse. A verified preferred Kairos HOME skips the extra launch; other results keep explicit launching and let a compatible probe perform the one-time persistent migration. ANDROID_READER_HOME=explicit retains the original path and suppresses preference migration. Launcher2 remains installed as fallback, and SystemUI is unchanged. Twenty-six bootstrap cases pass on macOS and Linux, including default reuse, explicit rollback and exact real-window validation. The progress stage remains Opening applications for the reused path, preserving the installed native milestone protocol. Physical handover acceptance for the faster startup remains a later observed-device check, separate from virtual correctness.

The reuse default is now installed in host kit 60ca5686 from fb64160. A no-override virtual start verified home_reused=1 and normal recovery; its first-after-runtime-update warmup is recorded separately in the [runtime checkpoint](runtime-checkpoint-20261030.md), not added to the earlier paired mean.
