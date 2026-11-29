# OPT-046: Milestone-based Kairos startup screen

- Type: startup UI.
- Status: installed; milestone/profile tests, actual virtual rendering, Continue/Cancel and recovery passed; physical appearance pending.
- Date: 2026-10-29, America/Los_Angeles.

## Change and semantics

The existing Kairos startup overlay now has a larger folded-page mark, serif wordmark, a thin rounded monochrome progress track and Start/Prepare/Open milestone nodes. The current node and user-facing stage label advance with the existing bootstrap's Starting Android, Preparing applications and Opening applications signals. Only accepted application readiness completes the internal model; a launch request alone cannot complete it. No percentage, estimated time, continuously moving animation or artificial completion hold is shown.

This screen uses the existing Android controls/safe display handoff. It cannot appear before the Android window/controls service is ready. The initial native Library/Android boot wait is unchanged; the bar describes these startup UI milestones, not all elapsed boot time. Late attachment may skip an already-completed milestone rather than replaying it. Moving physical screen/input ownership earlier is outside this UI change.

The Cancel button keeps its existing hit target and exit request path, with a rounded capsule outline. Kairos alone uses the new startup composition; the existing WeRead startup and both reading menus retain their current behavior. The RGB565 opaque surface and no-full-screen-bitmap approach remain. Progress has no timer or extra thread and does not repaint on unchanged stage polling.

## Checks

The pure-Java milestone contract covers duplicate updates, unknown/stale stages, monotonic advancement, late attachment and completion only on readiness. The existing five bootstrap/profile regressions also pass. Device checks must render the actual Android View, verify cancellation and zero physical frames/input exposure, and distinguish diagnostic stage previews from natural startup timing. This is a usability change; no startup speedup or memory reduction is claimed.

## Evidence and rollback

Raw previews and logs remain under ignored android/private/. Rebuild kindle_reader_controls and install a matching incremental runtime kit while stopped. Restore the prior runtime kit to roll back; user data, signed apps, boot/AOT and host power/ownership rules are unchanged. Physical launch/visual acceptance remains deferred unless the owner starts it independently.

## Build checkpoint

The Java milestone test passed, the five real-bootstrap fixture regressions passed, and kindle_reader_controls compiled in 18 seconds. One combined test/build wrapper initially stopped because legacy AOSP envsetup does not support shell nounset; the independent milestone test had passed, and the build was rerun with its normal supported shell settings. That wrapper failure is not a runtime/UI result.

## Device result, 2026-10-29

Bounded headless trial startup-ui-test.f5Nan5 completed natural Kairos boot, then restarted controls only within the isolated virtual framework for explicitly staged View previews. Starting, preparing and opening frames were rendered by the production Android View, not a desktop mockup. All three share an identical logo/wordmark region. At the same interior track row (y=907, x=285..987, dark threshold 128), filled pixels increased 116 → 351 → 586. Visual inspection confirms unclipped labels, stage emphasis, round track and capsule Cancel. The fresh cancellation preview matches the first startup image exactly.

Continue dismissed the reading menu and restored a byte-identical home raster. A separate controls-only WeRead-profile preview preserved its original title/stage/rectangular Cancel layout. After restoring Kairos, tapping the actual Cancel hit target set user-request and completed normal session recovery. Input submission was 1.960 ms for Cancel and 20.518 ms for Continue; these are enqueue times, not screen completion or total cancellation latency. The cancellation View was previewed after the natural boot, so this is not a timing measurement of cancelling an unfinished cold boot.

All previews kept physical frames zero, display disabled and /dev/input/event1 absent. The driver charges helpers to the owned cgroup, checks the reader lease/init identity, uses its own reader state root and retains an independent 180-second reading expiry. Android stopped, owned locks were released, native Xorg/window manager were running and preventScreenSaver returned to 0. At 384 MiB with a 64 MiB host reserve, peak was 402,653,184 bytes, failcnt 826 and OOM kills zero. Controller restarts are part of this diagnostic workload; these are not isolated before/after memory numbers.

Natural request-to-controls-ready was 29.65 s, request-to-app-ready 36.70 s and restoration 1.75 s. These single headless observations do not establish a speedup or physical panel timing. The initial boot wait before controls availability is still present. The anonymous natural phase table is retained in [046-startup-ui-phases.tsv](data/046-startup-ui-phases.tsv); manual previews are not counted as natural milestone durations. Raw evidence is in ignored android/private/kairos-startup-20261029/.

## Installed packages

The runtime source is 6b7bad5 and matching host/test source through 96c0db9. All 38 runtime and 51 host manifest entries verify. The controls jar is 15,167 bytes, SHA-256 bdceb001f73062857c7cd15c3f3eefd92694f7e7c00534e0d27ea0ca044b1691. Kairos APK remains e68ff032669fd5103893b377f050db1ad44611e2747abd738c15460541e8f7bc, accepted ART remains 2ae4f02ffb26373255a6c8074881a56316dbaff2b7956bc2c1b8a49d99a69a19, and signed apps, user data and paired boot/AOT are preserved.

| Package | Bytes | SHA-256 |
|---|---:|---|
| runtime-update.tgz | 7668177 | f22c8d190b2c35f26b939b6643c1125f8a59a826a6639946d93913e4d6658cc5 |
| reader-host-update.tgz | 66501 | fb081a712681366c3c1579d71d4d7ce8f0605e1664c4fcd1e40aca2b968f5b8e |

The clean package-only directory is android/private/kairos-startup-release-20261029/. Reproduce virtual checks with android-startup-ui-test.sh --headless. The accepted portrait Library cover remains installed; this startup screen uses the canonical unframed mark. Physical launch/visual confirmation remains for the owner, with the existing safe handoff boundary unchanged.
