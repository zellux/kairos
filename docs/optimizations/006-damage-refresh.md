# OPT-006: Refresh the damaged screen region

- Type: runtime optimization
- Status: adopted
- Backfilled: 2026-10-27; use commits and session IDs for historical ordering.
- Related commits: `e1ed633`; default `c20f4fc`; timing fix `8e26ef1`

## Change

Use gralloc damage regions for partial refresh: normally GLRC16, DU for consecutive frames, and idle/periodic ghost clearing. Damage mode does not wait for panel completion inside post. Retain full-refresh fallback.

## Conditions and metrics

Kindle Colorsoft, Android 7.1.2, original signed WeRead e-ink 2.1.2 APK. 416 MiB cgroup, direct image I/O, speed AOT, animations disabled. Application content-window time means ActivityManager Displayed and excludes Android boot and diagnostic waits. Private composite screenshots checked body content. The owner watched 12 turns, four each for full/damage/swaprect; 24 screenshots passed review, alternating pages 9/664 and 10/664.

## Results

| Evidence | Result and limit |
|---|---|
| Page correctness | 12/12 turns, 24/24 screenshots; identical same-page body pixels |
| Owner feedback, translated | Smoother than before; text clear |
| Surviving ordinary damage timing | n=1, submit_ms=366; app 312, compose 35, diff 19 ms |
| One separately verified full refresh | DOWN to post return about 1620 ms, including 329.9 ms wait ioctl; not a contemporaneous distribution |
| Recovery | Owner confirmed native-home taps and menus worked |

Chatty truncated early full-refresh and some damage frame logs, so comparable full/partial latency distributions are unavailable. submit_ms measures driver submission, not physical panel completion.

## Conclusion and limits

Adopt damage by correctness and owner observation, without reporting a numeric speedup ratio. Text resolution was not reduced. Long-term ghosting needs further use.

## Reproduction and rollback

Sample in a bounded foreground session under the performance protocol. `ANDROID_FOREGROUND_REFRESH=full` restores full refresh. Require owner presence and native-interface recovery verification.

## Evidence

[Performance history](../performance-bench.md), [working notes](../../notes.md), and the commits above. Raw logs and screenshots remain in the ignored `android/private/` directory; account information and book text are not committed. Private evidence: `android/private/refresh-three-policies/`, including bench/manifest.tsv, reviewed.txt, screenshots, and logcat; foreground.YG3Req.
