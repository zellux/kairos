# OPT-028: Virtual-screen input diagnostics

- Type: measurement and diagnostic tooling.
- Status: deployed; ARM guards and stable body round trip passed; comment follow-up in OPT-029.
- Date: 2026-10-28, America/Los_Angeles.
- Related implementation: tap_test.cpp and android-headless-input-test.sh in this record's commits.

## Change

Add explicit `--headless-tap` through Android IInputManager, avoiding a Java VM per diagnostic input. Original `--tap` retains its foreground-display guards. Virtual input requires root, container marker, headless=1, display disabled, physical frames exactly 0, and a definitely absent private event1. Ambiguous device-node checks fail closed.

The background page-cycle probe validates framework identity, excludes foreground/display/native-UI ownership locks, owns its temporary app.lock, and requires Reader resumed. It turns forward and back in the virtual display, compares body changes/restoration on-device, deletes temporary P6 files, and rechecks zero physical frames/no exposed host touch node. It neither takes over nor writes host touch/panel devices.

This is diagnostic infrastructure, not a fix for comment waiting or exit black screens. Acceptance means queued, requiring actual software-image verification.

After the first automatic attempt, add at most six snapshots per body state, requiring two consecutive identical body hashes separated by at least 2 s. The old path waited only 2 s after a turn. Record sample times and equality booleans without exporting images/hashes. Emit failure phase; result-file write failure must not prevent app.lock cleanup. Add executable permission. This changes measurement conditions, not app speed.

## Conditions and metrics

Current Kindle Colorsoft/Android N Binder MotionEvent format, 1272 by 1696 virtual display. Independent development binary kindle-headless-input does not replace production foreground/wake helpers. Run only inside an existing bounded --boot HOLD under its watchdog. Stop on framework-identity/view mismatch.

## Results

| Check | Result |
|---|---|
| Final v2 AOSP build | Passed, 12 s, -Wall -Wextra -Werror |
| Target | ARM EABI5 /system/bin/linker ELF |
| Shell syntax | Passed |
| ARM MotionEvent serialization | CqJ8nI / CEnKwX: NATIVE_TAP_PARCEL_ROUNDTRIP_PASS |
| Original --tap rejected in headless | Correct rejection, no injection |
| Virtual body round trip | TIA8rW / fmxlEI passed; earlier UZXkYD restoration failure retained |
| Virtual injection submission | TIA8rW forward 21.427 ms, back 23.078 ms; queueing only |
| Zero physical frames/no host input | Passed after the complete TIA8rW cycle |

After accepted AOT restoration, 416 MiB admission was rejected; 384 MiB CqJ8nI started successfully on the bookshelf, WeReadFragmentActivity, 23.107 s. Reader guards correctly rejected the cycle; there was no actual new virtual injection at that stage. Extra UI metadata exposed only widget classes/coordinates and a static bookshelf label, without titles/body. HOLD expired before further input. The next bounded controller ran immediately on app readiness, opening the first item only after identifying the bookshelf and stopping later diagnosis on Reader/reference mismatch.

An earlier foreground session had a generic page Displayed of 20.578 s alongside comment-stall feedback, without OOM/limit hits/ANR. It did not distinguish network, cold code, or global I/O, and is not a sample measured by this tool.

## First automatic trial

master BvDiXm / framework UZXkYD / trial Uu4bJE used auto 384 MiB and accepted 82641320-byte AOT. Bookshelf Displayed total was 13.621 s, separate from prior reader-start samples. Serialization/old-command rejection passed; actual new submissions were bookshelf opening 42.867 ms, forward 30.408 ms, back 109.736 ms. These are Binder enqueue times, not page completion.

Reader resumed and the forward-body-change check passed. After return injection and the third successful capture, the script failed before full initial-body restoration passed. The old script lacked phase output; execution order places failure at return-body comparison. Exact pixel differences and whether initial layout was unsettled remain unproven. Reference matching/comment input were never reached.

Limit hits at app stability were 2766, finally 30784; peak 402653184 bytes, OOM 0. There was reclaim pressure despite no OOM. Framework shutdown passed; container and framework/foreground/display/home-ui/app locks were absent; preventScreenSaver=0. No physical display/input handoff. Private evidence: android/private/headless-input/auto-run-BvDiXm/. Keep this failed result distinct from the later stable-snapshot retest.

## Stable-snapshot retest

master 1DEQyl / framework TIA8rW / trial fmxlEI retained auto 384 MiB/mainline AOT, directly resuming Reader, Displayed total 14.793 s. Initial/forward/back each stabilized at snapshot two, with 4.44/3.97/4.09 s between snapshots including capture cost. Forward changed, back exactly restored, physical frames=0, and event1 absent. Input submissions were 21.427/23.078 ms; stabilization waits are not application turn latency.

Body did not match the old underline reference: no click at 917,356 and no comment sample. Final peak 402657280 bytes, limit hits 6770, OOM 0; container/five locks gone and preventScreenSaver=0. Preserve the raw peak, 4096 bytes over 384 MiB, without interpreting it as RSS/app-private memory. Components/start pages/cache states differ across trials, preventing a speed/memory claim. Private evidence: android/private/headless-input/auto-run-1DEQyl/. [Trial summary](data/028-headless-trials.tsv), [snapshot times](data/028-headless-stability.tsv).

## Bounded reference search

Third master QpZjyj / framework iYvmGv / trial ueK3QP retained 384 MiB/mainline AOT. Reader first frame 24.033 s; framework begin to app.test.done 107.90 s. Body cycle passed again, enqueue 18.455/17.832 ms. With Reader and framework identity maintained, search at most three pages either way: 12 virtual inputs, no reference match. Finally require the starting body restored and physical frames=0; skip comments. Current book/page semantics were not assumed identical to the old reference.

Final peak 402722816 bytes, limit hits 18333, OOM 0; framework/container/locks/power cleanup passed. This run also searched pages, so final limit counters are not a same-workload A/B against a cycle-only trial. Private evidence: android/private/headless-input/auto-run-QpZjyj/. At this point screenshot transfer awaited explicit owner authorization. The owner later allowed private screenshot debugging; subsequent comment diagnosis is in [OPT-029](029-comment-file-faults.md).

## Conclusion and limits

Virtual input and stable body round trips passed. This alone neither fixes nor locates comment stalls and is not a speedup. Virtual frame production excludes panel output; do not combine it with foreground submit_ms/physical completion. Changed/restored pixels do not automatically establish chapter/page semantics.

## Reproduction and rollback

OPT-027 mainline AOT restoration is complete; do not repeat installation. Keep the independent kindle-headless-input binary and deploy the probe. Inside a complete --boot HOLD:

```sh
./android-headless-input-test.sh /var/local/android-framework.SESSION
```

The private trial directory retains guard/injection/boolean results. No input if Reader is not resumed. Success/failure clears only its owned app.lock; framework exit follows existing recovery. Roll back by disabling the diagnostic command/removing its independent helper; original foreground command and APK retain their behavior.

## Evidence

An earlier immediate reconnect after an owner-ready reply timed out at SCP before deployment; a separate SSH check also timed out. No new framework, input, or performance sample existed for that attempt. It did not invalidate the previously verified 82641320-byte AOT restoration.

Build container aosp-kindle-headless-input-v2; ignored local binary android/private/headless-input/kindle-headless-input. Private run-auto-local.sh, auto-headless-session.sh, auto-headless-controller.sh, and comment-trace.sh automate readiness, bookshelf/Reader checks, body cycle, guarded reference replay, counters, and framework release. Readiness/cycle/release passed in TIA8rW; its comment branch was skipped for mismatch. That cohort exported a fixed numeric/event allowlist, leaving images/XML on-device. Later authorized screenshot transfers are recorded separately. App content, profiles, and binaries remain outside Git.
