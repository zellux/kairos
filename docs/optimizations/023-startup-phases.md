# OPT-023: Record the complete startup by phase

- Type: measurement optimization.
- Status: adopted.
- Backfilled: 2026-10-27; commits and sessions define historical ordering.
- Related commit: `4759bbd`.

## Change

Use shell built-in read/printf with `/proc/uptime` to write startup-phases.tsv, covering boot, checks, settings, APK, wake, request, content, stability, and capture. Avoid starting another Java VM for timing.

## Conditions and metrics

Kindle Colorsoft, Android 7.1.2, original WeRead e-ink 2.1.2 APK, 416 MiB cgroup, direct image I/O, speed AOT, animations disabled. ActivityManager content Displayed excludes Android boot and diagnostics; private composites verify the body. Session profile-qgHkJQ uses cache keep and stops the old probe. Times below are seconds since framework.begin. Content detection includes polling; Displayed is the original AMS window timing.

## Results

| Milestone | Cumulative s | Meaning |
|---|---:|---|
| container.ready | 1.24 | Container |
| zygote.ready | 9.96 | Zygote |
| java.core.ready | 17.02 | Core ready |
| framework.core.checked | 27.80 | Core recheck, 10.78 s |
| boot.completed | 27.81 | Boot |
| storage.checked | 31.28 | Storage |
| desktop.checked | 47.26 | Desktop recheck, 15.98 s |
| network.checked | 51.05 | Network |
| app.begin | 51.10 | Application test starts |
| app.settings.ready | 54.83 | Settings stage, 3.73 s |
| app.apk.begin | 55.91 | Package check starts |
| app.apk.ready | 61.34 | Package check, 5.43 s |
| app.cache.ready | 61.35 | Cache stage |
| app.awake.ready | 63.28 | Native wake and handoff |
| app.window.ready / app.launch.begin | 65.78 | Window wake command, 2.50 s |
| app.launch.requested | 67.56 | Launch request complete |
| app.content.detected | 106.59 | Content-detection upper bound |
| app.stable.checked | 122.14 | Stability check, 15.55 s |
| app.diagnostics.done | 128.80 | Diagnostics, 6.66 s |
| app.snapshot.done | 130.90 | Capture, 2.10 s |
| app.test.done | 130.91 | Application validation ends |

AMS Displayed was 38.538 s, cgroup peak 410484736 bytes, limit hits 0, OOM 0. Phases were monotonic with unique names; the reader screenshot was retained.

## Conclusion and limits

130.91 s includes deliberate diagnostic waits; 38.538 s is an application-window time. Neither measures the future home-icon launch experience. This provides evidence for subsequent optimization, without itself establishing a speedup.

## Reproduction and rollback

Retain startup-phases.tsv and the original Displayed line; compare identical phase names. Future routine startup should be separated from deliberate 10/15/15 s validation waits, retaining diagnostic mode.

## Evidence

[Performance history](../performance-bench.md), [working notes](../../notes.md), commit above, and `android/private/apk-cache/profile-qgHkJQ/`. Private screenshots and logs are not committed.
