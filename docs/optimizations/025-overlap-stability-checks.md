# OPT-025: Overlap core-service and desktop stability observations

- Type: startup-validation experiment.
- Status: initial trial and repeat complete; default remains off, explicit switch retained.
- Date: 2026-10-27, America/Los_Angeles.
- Related commit: implementation/first comparison `02063ce`; control uses deployed OPT-024 settings.

## Change

The serial path waits 10 s after the Java probe to recheck core services, then 15 s after storage unlock to verify Launcher/SystemUI. The candidate records both UI PIDs at Java readiness, overlapping observations while retaining the complete 10 s core check. After storage validation, unchanged early PIDs permit waiting only the remainder of the 15 s desktop window. Missing/changed early PIDs require a fresh full 15 s. Final checks still require the same PIDs, Launcher resumed, physical frames=0, and no OOM.

Use monotonic `/proc/uptime`; integer-second deadline is start integer+16, leaving one second so truncation cannot shorten the 15 s observation. `ANDROID_TEST_OVERLAP_UI_CHECK=0|1` selects serial/overlap.

## Conditions and metrics

Kindle Colorsoft, Android 7.1.2, original APK, speed AOT, DIO, early reclaim, APK cache keep, STOP_BOOT_PROBE=1, OPT-024 settings. This overlaps validation waits without changing app/display policy or lowering stability criteria.

Two 416 MiB requests were rejected for insufficient host headroom before Android started; recovery completed. Both measured versions used fixed 384 MiB, a 64 MiB reserve, and CAPTURE=0. Do not attribute differences against older 416 MiB runs to this change.

## Results

| Session / configuration | Status | Observation |
|---|---|---|
| FRzZLe / 416 MiB | Admission rejected; no timing sample | Host did not meet budget+64 MiB; no container started |
| k1jHI9 / 416 MiB | Admission rejected; no timing sample | Same guard, not bypassed |
| upFedh / 384 MiB / overlap=1 | Stability/recovery passed | Early PIDs unchanged; remaining wait 2 s |
| VrkbGd / 384 MiB / overlap=0 | Stability/recovery passed | Serial wait 15 s |
| NwkU8s / 384 MiB / overlap=1 | Stability/recovery passed | Repeat remaining wait 3 s |

[Individual summary](data/025-startup-summary.tsv).

| Metric | Serial VrkbGd | Overlap upFedh |
|---|---:|---:|
| Additional sleep, s | 15 | 2 |
| storage.checked to desktop.checked, s | 15.82 | 2.94 |
| framework.begin to app.begin, s | 50.77 | 40.22 |
| Content Displayed total, s | 43.432 | 55.363 |
| Total validation, s | 129.95 | 130.89 |
| Cgroup peak bytes | 402653184 | 402653184 |
| Limit hits | 2672 | 8873 |
| OOM | 0 | 0 |

upFedh observed the desktop for 15.99 s from desktop.observation.started; core recheck still exceeded 10 s. Both passed 15 s application stability, zero native output, Android/network shutdown, and lock cleanup. CAPTURE=0 means no body image was captured/reviewed.

The desktop stage fell 12.88 s, but application first frame was 11.931 s slower; total validation did not improve. Host availability was approximately 491096/505116 KiB; cache/background states were not controlled. This does not prove overlap necessarily increased memory pressure, and saved sleep is not evidence of faster user startup.

Shell syntax, framework-recovery regression, and nine Python tests passed. Temporary tests exercised actual branches for early PIDs present, observation already complete, PIDs missing, and PIDs changed. Exhaustive fractional boundaries verified the integer deadline does not shorten 15 s. No device system process was deliberately restarted.

## Conclusion and limits

Keep default 0. Repeat NwkU8s: desktop stage 3.81 s, pre-app 39.70 s, content Displayed total 59.372 s, total validation 132.32 s, limit hits 1904, OOM 0, physical frames 0; stability/recovery passed. Neither overlap run beat this serial control overall. Saved check waiting is not faster application execution and cannot be compared with tests that omit checks. Single-run totals are sensitive to cache and 384 MiB memory pressure.

## Reproduction and rollback

Use the same android-framework-test.sh with ANDROID_TEST_OVERLAP_UI_CHECK=1/0, holding budget, network, APK, capture, HOLD, and other options fixed. Collect phases, desktop-observation.txt, Displayed total, memory, and recovery. Update scripts only with Android stopped/no session locks; 0 restores serial checks. All work is background, without native screen/touch ownership.

## Evidence

`android/private/overlap-ui/` contains phase tables and noncontent counters, without exported book screenshots/account logs. The candidate first ran as android-framework-test-overlap.sh, then became an explicit option in the deployed main script, default 0. Backup: android-framework-test.before-overlap.sh.
