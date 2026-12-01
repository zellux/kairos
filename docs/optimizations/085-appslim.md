# OPT-085: Reversible appslim for vendor push and telemetry components

- Type: runtime memory & background noise reduction (Android package component state).
- Status: implemented; verified in offline contract tests, PW5 emulator, and physical Paperwhite 5.
- Date: 2026-12-01, America/Los_Angeles.
- Related commits: this record's commit.

## Change

Third-party Chinese and international Android APKs commonly bundle vendor push SDKs (Xiaomi MiPush, Huawei HMS Push, Honor Push, OPPO/HeyTap/ColorOS Push, Vivo Push, Meizu Push, Tencent TPNS/XinGe, JPush/JiGuang, Getui, Umeng/Agoo/ACCS, Baidu Push), Google FCM/GMS measurement receivers/services, and AndroidX `ProfileInstallReceiver`. None of those vendor push daemons or GMS backends exist inside Kairos's headless Android 7.1.2 container, yet their broadcast receivers and background services can spawn extra `:push` processes or wake on connectivity/boot broadcasts.

`host/kindle/android-appslim.sh` disables matching third-party Receiver and Service components via `pm disable --user 0` without modifying APK files or signatures:

- **Conservative scope:** Only inspects third-party packages (`cmd package list packages -3 --user 0`, explicitly refusing `android`, `com.android.*`, and `org.kairos.launcher`), parses only `Receiver Resolver Table:` and `Service Resolver Table:` from `dumpsys package`, skips components already listed under `disabledComponents:`, and matches an explicit allowlist of dead-on-Kindle push/telemetry SDK prefixes. Activities, ContentProviders, WorkManager, and app-owned services are never touched.
- **Reversible ledger:** Records every disabled component in `/data/system/kairos-appslim.disabled`. Running `android-appslim.sh restore [PACKAGE]` re-enables them with `pm enable --user 0` and records an opt-out in `/data/system/kairos-appslim.optout` so automatic boot runs do not re-disable restored packages unless explicitly re-applied.
- **Zero-cost warm boot hook:** `android-reader-boot.sh` runs `android-appslim.sh --auto --expect-init "$FRAMEWORK/init.identity" apply` non-fatally *after* `touch "$READER/app.ready"` so handover latency is unaffected, skipping packages whose `lastUpdateTime` is unchanged in `/data/system/kairos-appslim.seen`.

## Policy

`ANDROID_APPSLIM=auto|on|off` (default `auto`). Manual usage while Kairos is running:

- `./android-appslim.sh [--dry-run] apply [PACKAGE]`
- `./android-appslim.sh status [PACKAGE]`
- `./android-appslim.sh [--dry-run] restore [PACKAGE]`

## Results

| Date / session / version | Configuration | Samples n | Metric and unit | Correctness / recovery |
|---|---|---:|---|---|
| 2026-12-01 | Offline unit tests `tests/test_appslim.py` | 4 cases | Allowlist matching, Activity/Provider/system exclusion, `$Inner` class handling, `--auto` stamp skip, scoped `restore` + opt-out | Pass |
| 2026-12-01 | PW5 emulator (`5.19.2`, AOSP 7.1.2) | 1 | Post-`app.ready` `--auto` hook (`APPSLIM_APPLY_PASS scanned=0 skipped=0 disabled=0`) and `pm disable/enable --user 0` syntax check | Pass |
| 2026-12-01 / `vglgx2` / `0aff8ae` | Physical Paperwhite 5 (`5.19.2`, `com.tencent.weread.eink` installed) | 1 | Boot `--auto` disabled `ProfileInstallReceiver` (`scanned=1 disabled=1`); warm `--auto` skipped (`skipped=1`); `restore` (`restored=1`) + opt-out honored by `--auto`; explicit `apply` re-disabled cleanly | Pass |

## Reproduction and rollback

Run `./android-appslim.sh status` while Kairos is running to see disabled components, `./android-appslim.sh restore` to undo all changes, or set `ANDROID_APPSLIM=off` to skip the post-ready boot hook.
