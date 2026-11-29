# OPT-013: Reclaim Android Launcher after the reader first frame

- Type: runtime optimization
- Status: superseded by early reclaim; fallback retained
- Backfilled: 2026-10-27; use commits and session IDs for historical ordering.
- Related commits: `37ad517`

## Change

After reader display, ask AMS to kill background Launcher with `am kill --user 0 com.android.launcher`. Do not disable the package or force-stop the system bar.

## Conditions and metrics

Kindle Colorsoft, Android 7.1.2, original signed WeRead e-ink 2.1.2 APK. 416 MiB, direct I/O, speed AOT, animations disabled. Displayed excludes Android boot and diagnostics; private composites checked the body. An earlier manual trial trimmed both SystemUI and Launcher and was not an isolated measurement of this script.

## Results

| Observation | Result |
|---|---|
| Manual mixed-trimming memory | 407531520 to 377823232 bytes, about 28.3 MiB difference |
| One late-script first frame | 118.620 s; limit hits 778, OOM 0 |
| Package state | installed=true, stopped=false, enabled=0; Launcher process reclaimed |

SystemUI is persistent and remained after the manual experiment. The mixed-trimming difference cannot all be attributed to Launcher or the late script.

## Conclusion and limits

Background Launcher can be reclaimed without disabling its package. Doing so after the first frame is too late to help that frame working set. Retain late as an early-reclaim fallback/control.

## Reproduction and rollback

Use `ANDROID_TEST_LAUNCHER_RECLAIM=late`; confirm Launcher works on the next boot. Do not simulate this with manual force-stop/disable of system packages.

## Evidence

[Performance history](../performance-bench.md), [working notes](../../notes.md), and the commits above. Raw logs and screenshots remain in the ignored `android/private/` directory; account information and book text are not committed.
