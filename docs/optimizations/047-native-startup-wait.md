# OPT-047: Keep the native Kairos startup visible

- Type: native launch feedback and handoff.
- Status: caller/handoff contracts pass; device/native appearance validation pending.
- Date: 2026-10-29, America/Los_Angeles.

## Observed problem

The owner described tapping Kairos in Library as a flash-and-exit. Session nxMyQy actually reached its two-app list: request 392750.31, controls ready 392789.50, app ready 392797.40, foreground active 392797.55 and reading 392797.89. A repeated start at 392771.65 retained the same session. Scoped logs contained no Kairos fatal exception, OOM kills were zero, and the owner confirmed the list was visible. The early return to native home while the detached Android startup continued was misleading feedback rather than an accepted app-crash reproduction.

## Change

The owned Kairos Scriptlet now delegates to a native-aware helper. In the real installed SH_Integration caller chain it keeps a matching monochrome waiting page visible until Android controls are ready. The page uses the canonical mark and the Android product's Noto Serif font as a build input; it is a host-only PNG, not a new Android heap bitmap. No simulated elapsed-time progress is added. Cancel becomes available with the existing Android controls; native sleep/close retains the startup recovery path.

Caller PID/start-time identities are registered before the detached reader starts. Foreground handoff waits for both the native Scriptlet and its launcher to exit, because the upstream launcher stops its app and performs xrefresh after its child exits. This avoids a late native redraw overwriting Android. An abandoned native caller before release cancels startup. Duplicate deliveries can join the same registered startup without replacing its identities or drawing over an existing reading session. SSH/headless or unrecognized caller paths retain ordinary startup without this native image.

The helper never grabs input, pauses Xorg or signals the native launcher. Normal Android touch/panel acquisition remains inside the existing journaled foreground transaction. The native identity environment is cleared before the reader owner is forked so later public stop/status calls do not inherit native-only request arguments. A native-home transition during final handoff is still possible; this is not a claim of zero flashes or reduced boot latency.

## Checks and limits

Four unprivileged Linux executions of the real wrapper pass using native process/render adapters: visible wait/release, duplicate join without redraw/re-registration, protection of an existing ordinary session, and abandonment cancellation. The separate identity contract covers valid/stale/unrelated native identities, release ordering, live launcher/Scriptlet rejection, malformed/partial journals and the unchanged legacy path. Reader lease/cancellation/recovery regressions also pass. Shell syntax passes. The 1272 by 1696 RGB asset was rendered and visually inspected; its export check passes. The font is not shipped separately. Actual Library launch/early-image timing and normal cancel/return require device validation before acceptance. Private source font, diagnostics and previews stay under ignored android/private/native-startup-20261029/.
