# OPT-039: Draw application-opening feedback before handoff

- Type: usability integration; no loading-speed claim.
- Status: deployed; supported-budget virtual-screen feedback/navigation verified; physical acceptance pending.
- Date: 2026-10-29, America/Los_Angeles.
- Related commits: `55856cc` feedback implementation, `74c3c57` separate memory guard; follows shared-session observations in `ba42119`.

## Change

[OPT-038](038-kairos-shared-session.md) showed that the old Kairos frame could remain visible while a resumed reader was still preparing its window. The unchanged list made that interval look like a missed tap. Kairos now writes an Opening message containing the app label and disables app buttons before requesting the selected activity. The request is posted after a view-tree draw, so the acknowledgement can be submitted first without an arbitrary timer. Pending catalog results cannot overwrite that state. Resume and launch failure restore input; the existing pull-down controls remain independent.

The status is limited to two ellipsized lines so a long APK label cannot consume the list layout. The diagnostic marker `KAIROS_APP_HANDOFF after_loading_draw` contains no application label or user content.

## Conditions and metrics

The accepted runtime, private data and WeRead AOT remain unchanged. This change affects only Kairos's display of an application request. Build validation uses the Android 25 public SDK. Device checks must verify that a private early virtual image shows the opening state, actual reader content eventually appears, return to the list restores usable buttons and a second launch still works. No physical acquisition is needed for these checks.

## Results

| Configuration | Samples n | Result |
|---|---:|---|
| Final Android 7 APK build | 1 | Passed in 16 s; packaged DEX gate finds 11 class definitions |
| Virtual-screen interaction, 384 MiB | 1 | Opening message visible before repeated reader recovery; identical returned list; two handoff markers; normal exit; OOM 0 |

### Low-budget attempt retained

Trial `DV5jss` used the new APK, but host MemAvailable was 458,476 KiB, 276 KiB below the existing automatic 384 MiB threshold. The unmodified generic policy selected 320 MiB. The guest subsequently recorded one OOM kill and 247,801 limit hits, with peak 335,663,104 bytes; Kairos and WeRead processes died. The first reader AMS window total was 30.169 s. A menu was later visible over the restarted stock Android home. The scripted return observer failed and the existing 240 s session timer eventually recovered normally in 1.79 s, with original power restored. No physical frame or touch ownership occurred.

The early screenshot captured the pressed row before the asynchronous click completed, so it does not establish that the opening acknowledgement was drawn. This attempt is excluded from feedback acceptance and any speed comparison. Its request/list-ready/restoring/stopped times were 347076.50 / 347116.68 / 347357.77 / 347359.56. The failure motivates the separate [reader memory guard](040-reader-memory-guard.md); do not attribute a different-budget OOM result to the UI change itself. The new APK is 11,601 bytes with SHA-256 `67427dade233a6dc5d746f3bcf6f9532744169eb04375632028eb48e68b982ac`.

### Supported-budget repeat

Trial `QLgbeh` ran the same feedback APK after the separate minimum/OOM guard, at 384 MiB with 465,128 KiB host MemAvailable. The window reached readiness in 32.19 s. The first reader AMS content-window total was 17.659 s. The first early image had already reached WeRead's own splash; it is not proof of how long Kairos's preceding acknowledgement stayed visible.

The returned Kairos list matched its initial raster exactly. A second selection produced exactly the second post-draw handoff marker; its private image visibly showed the Opening message at 3.67 s after the request. The reader page was visible in the later image at 17.69 s, which includes an intentional 12 s observation wait and capture overhead. These are display-state observations, not exact switch latency. The same init identity remained throughout. Menu exit completed cleanup in 1.93 s, with no OOM kills, peak 402,653,184 bytes and 2,692 limit hits. Host checksums, both owned Library entries and final native UI process/power state passed.

Anonymous [trial resources](data/039/trials.tsv) and [navigation milestones](data/039/navigation-phases.tsv) retain the successful and failed attempts separately.

## Conclusion and limits

Compilation, packaged entry-point verification and supported-budget virtual UI/navigation checks pass. Physical acceptance remains pending. The acknowledgement explains an existing delay; it does not reduce Android boot, memory pressure or app rendering work. Repeated taps were suppressed by the disabled-button/launch guard; the trial verified two accepted selections and two handoffs, not an independent randomized rapid-tap stress test.

## Reproduction and rollback

Build and verify Kairos, then apply the checksum-verified incremental runtime kit only while Android is stopped. In a bounded headless Kairos session, select a screenshot-verified app row and inspect the opening and eventual reader frames; verify menu return and repeat selection. The earlier working no-feedback APK identity and baseline trials are recorded in [the launcher development log](../kairos-launcher.md). Restore that APK through a stopped-runtime update without replacing data.img to roll back this UI change.

## Evidence

Build log and future private composites are retained under ignored `android/private/kairos-20261029/`. No app labels, book contents or images are checked in.
