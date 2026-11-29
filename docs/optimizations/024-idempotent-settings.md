# OPT-024: Avoid rewriting disabled animation settings

- Type: startup-path optimization.
- Status: adopted; device comparison, deployment, and full-start validation passed.
- Date: 2026-10-27, America/Los_Angeles.
- Related commits: implementation `4a19d99`; original configuration `3c9bd28`; phase baseline `4759bbd`.

## Change

Read the three global animation scales first and write only nonzero/missing values. Reread after any write; if all are already zero, validate the initial snapshot. Record write count. Settings persist in private data.img, allowing ordinary repeat starts to skip three Java settings put processes.

## Conditions and metrics

Kindle Colorsoft, Android 7.1.2, original APK, 416 MiB, DIO, speed AOT, early launcher reclaim, APK cache keep. Command counts are structural counts, not elapsed-time measurements; compare timing in the same runtime.

## Results

| Case | Old settings calls | New calls | Validation |
|---|---:|---:|---|
| All three already 0 | 4: 3 put + 1 list | 1 list | Local/device steady-state passed; no repeated device writes |
| One nonzero | 4 | 3: 2 list + 1 put | Local/device repair passed |
| All missing/nonzero | 4 | 5: 2 list + 3 put | Isolated local mock passed |
| Write fails | Fails | Fails | Local validation emits no PASS |
| Write succeeds without changing value | Final check fails | Final check fails | Local validation emits no PASS |

The earlier qgHkJQ settings phase was 3.73 s (OPT-023). The initial commit had only local checks while the device was offline; measurements followed after the owner woke it on 2026-10-27. Shell syntax and nine existing Python regressions passed. Temporary mocks are not committed.

### Alternating comparison in one session: o0FVA7

Complete background startup with the old script, then run baseline / candidate / candidate / baseline / baseline / candidate after app stability. All settings were zero; every candidate run logged count=0. `/proc/uptime` resolution was about 10 ms. [Individual observations](data/024-warm-settings.tsv):

| Version | n | Durations ms | Median ms |
|---|---:|---|---:|
| baseline | 3 | 5300, 3770, 3750 | 3770 |
| candidate | 3 | 990, 1010, 990 | 990 |

The helper median fell 2780 ms, about 74%. Small n and nonrandom order limit interpretation; this is only the settings stage. Setting animator_duration_scale temporarily to 0.5 then required exactly one repair, with all three values finally zero. Recovery passed; headless=1 and physical output frames=0 throughout.

### Full startup: one run each

| Metric | Old o0FVA7 | New YXzQ91 |
|---|---:|---:|
| app.begin to app.settings.ready, s | 4.98 | 1.02 |
| app.test.done minus framework.begin, s | 135.77 | 135.04 |
| Content Displayed total, s | 39.663 | 46.604 |
| Cgroup peak bytes | 412119040 | 424198144 |
| Limit hits / OOM | 0 / 0 | 0 / 0 |

Keep the historical 3.73 s observation separately. The new real launch path confirmed count=0 and saved 3.96 s in settings. Total validation differed by only 0.73 s; content-window time increased from 39.663 to 46.604 s. Other variation can mask the stage benefit, so there is no established overall speedup. Use Displayed total, including preceding activities in the launch, rather than Reader-only 30.088 / 37.599 s.

Both runs passed 15 s PID/Activity stability checks. The new run retained headless=1, physical frames=0, stopped Android/network, cleared locks, restored preventScreenSaver=0, and left Xorg/awesome in S state. [Startup summary](data/024-startup-summary.tsv).

## Conclusion and limits

Three Java starts are removed in the steady state, with a measured same-session settings benefit. The all-missing first-run case adds one read to preserve post-write verification and has no device timing. One full start per version does not establish an overall speedup. Adopted with the old device helper retained.

## Reproduction and rollback

Alternate old/new helpers in a bounded background session, checking all three zeros and retaining monotonic times/write counts. Temporarily alter one value to test selective repair; use the old helper for failure recovery. Then run full validation. Keep 416 MiB, DIO, early, keep, and STOP_BOOT_PROBE=1.

With Android stopped and no session locks, restore `/mnt/base-us/android/android-eink-settings.before-idempotent.sh` as android-eink-settings.sh, verifying the original SHA256 retained privately. No other startup parameters change. This trial replaced only the top-level script, not system.img, AOT, or user data, and did not take over physical screen/touch.

## Evidence

- Historical baseline: `android/private/apk-cache/profile-qgHkJQ/startup-phases.tsv`.
- `android/private/idempotent-settings/`: baseline-o0FVA7-phases.tsv, warm-ab-o0FVA7.tsv, warm-ab-validation-o0FVA7.txt, candidate-YXzQ91-phases.tsv, candidate-YXzQ91-validation.txt, final-recovery.txt.
- settings-ab.sh remains ignored/private; temporary device scripts were removed. Candidate source SHA256 matched deployment; old backup is the path above.
- Automatic approval rejected exporting a book-content screenshot. This run exported only phase times and noncontent checks, with no screenshot export or human image review. Runtime activity checks are not image-review approval.
