# OPT-048: Application versions and recent launches on Kairos home

- Type: launcher information and local history.
- Status: installed; actual metadata layout, launcher-process persistence and expanded-row catalog/recycling/trim regression pass. Physical review remains separate.
- Date: 2026-10-29, America/Los_Angeles.

## Change

Each recycled home row now has an application title and a smaller, high-contrast metadata line containing version and last launch recency. The section heading shows application count. Rows keep generous touch targets, bounded labels and software/RGB565 rendering. The row is one accessible button with its title/detail description rather than two independent touch controls.

Package versions load off the UI thread with the catalog and are cached once per package per query, including multiple launch aliases. Version changes participate in snapshot equality; ordinary resume does not re-query PackageManager. Visible detail strings update when the home resumes/binds, with no timer or periodic e-ink refresh. Unchanged text skips setText. The existing visible-row recycling and hidden-home trim policy remain.

Private SharedPreferences record the component and wall-clock timestamp only after startActivity accepts a launch. This is a successful handoff request, not proof the destination finished rendering. Failed/inaccessible launches do not create a record. No usage-access permission, network collection or other app's history is read. Old use and launches outside Kairos cannot be reconstructed: unknown history says No launch recorded. Relative minutes/hours/days avoid assuming a timezone; clock rollback reports time unavailable instead of inventing recency. The stored timestamp survives normal process/session restarts.

## Checks and limits

AppDetailsTest covers unknown history, clock rollback, minute/hour/day boundaries, unavailable versions, whitespace and bounded supplementary Unicode. It passed on the build JVM. Kairos compiled in 17 seconds and is version 0.3/code 3. Actual row layout, accepted-launch history, process/session persistence and cache reuse require virtual-device checks. No startup speedup or memory reduction is claimed; two TextViews add a small bounded cost to each visible recycled row.

Private captures/launch timestamps remain outside Git. The accepted signed apps, boot/ART/AOT and app data are preserved by incremental runtime updates. The independent WeRead native shortcut was removed as requested; WeRead remains available in this list.

## Pending device regression

The catalog fixture driver now discovers the installed baseline count rather than assuming a single retained app. Its install/update/disable/enable/recycle/trim/uninstall checks therefore also apply with both WeRead and Orion present. Shell syntax and whitespace checks pass; the updated integration run is pending device connectivity. A separate private headless driver is prepared to inspect metadata, launch Orion from an observed row, stop/recreate Kairos, and verify the same stored timestamp and catalog reuse. It must not claim persistence or visual acceptance until the device run completes.

The runtime candidate contains 38 checksummed files, including Kairos 0.3 with 20 defined classes. Package manifests verify locally. Deployment is pending: SSH timed out after the Kindle slept, so the device still has its previous launcher. Physical panel/input acceptance remains separate from these planned virtual-screen checks.

## Installed row and process-persistence acceptance

The later installed 0.5 release includes this feature. Manager-test.rXGDIr exported the actual branded home raster: both retained apps show correct versions and honest No launch recorded metadata, with two applications and usable Manage apps navigation. The manager separately includes its non-launchable test package. Earlier 0.3 build-only and deployment-pending paragraphs above remain historical checkpoints.

Trial manager-test.WywtIz selected the owned disposable app from the real home, accepted its launch and showed Last opened on return. After the launcher process was recreated, the runner verified a different PID, the identical persisted timestamp and rendered recency. HOME_HISTORY_PROCESS_PERSISTENCE_PASS and driver result 0 are saved. Cleanup removed only the test app's history/snapshot and packages. No user-app history was invented. This proves process recreation, not a full-framework restart or external-launch tracking.

The unchanged 384 MiB cgroup peaked at 402,653,184 bytes, failcnt 3874 and OOM kills 0. Request-to-reading was 32.55 s and stop-to-stopped 1.86 s. Physical layout/gesture review remains separate; raw timestamps and images stay private. The older many-alias recycling regression remains pending for the expanded row layout.

## Final expanded-row regression

Catalog-test.VpuZxs on the installed 0.6 build passed baseline 2 → installed 16 → disabled 15 → enabled 16 → uninstalled 2. A same-APK update event re-queried without an unnecessary snapshot notification. After scrolling, the reviewed virtual coordinates selected Fixture12; ActivityManager confirmed that alias and the returned raster showed Last opened just now on Fixture12 alone. The deliberately long Fixture14 title remained bounded with its version/history detail visible. Eight rows had been created through scrolling/return; an explicit background level-60 trim invalidated the catalog and reloaded safely. The final raster contains only retained WeRead and Orion.

Driver result is 0, fixture removal is verified, cgroup peak 402,653,184 bytes, failcnt 1759 and OOM kills 0. Request-to-reading was 32.72 s; stop-to-stopped 1.75 s. Earlier expanded-row and deployment pending states above are historical. This is virtual input/rendering acceptance at the normal budget, not a physical e-ink gesture, speedup or full-framework history-restart claim.
