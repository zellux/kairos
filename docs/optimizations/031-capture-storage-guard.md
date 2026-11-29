# OPT-031: Preserve recovery space and publish captures atomically

- Type: diagnostic reliability and resource protection.
- Status: deployed; eight targeted tests, all 17 Android Python tests, and complete on-device paired capture/recovery passed.
- Date: 2026-10-28, America/Los_Angeles.
- Related implementation: android/kindle/android-headless-capture.sh and android/tests/test_capture_storage.py.

## Failure observed

The repeated OPT-030 candidate Pn6tJf / framework 45oXgo completed its cold trace and comment capture. After closing the overlay, the next reader-return capture failed with `No space left on device`. Several private trial controllers had retained complete 6471953-byte P6 files per phase in native /var/local. Free space reached zero; the partial return file was 5107712 bytes.

At inspection, the container, framework lock, and preventScreenSaver=1 remained active. After verifying local copies, remove only those exported temporary screenshots and completed-run duplicate baseline captures. Run existing identity-checked android-framework-recover.sh explicitly. It reported FRAMEWORK_RECOVERY_PASS; container and framework/foreground/display/home-ui/app locks were absent and preventScreenSaver=0. No physical display/input ownership was taken. Do not call this an automatic-recovery pass or an AOT failure.

Remaining exported screenshots were backed up and checked for exact size before removal. The partial file and redundant owned captures were removed separately. Available space rose to 67168 KiB. The reviewed reference needed for subsequent input guards was retained. Numeric traces were preserved. Pn6tJf is an incomplete, storage-interfered trial and is excluded from clean OPT-030 comparisons.

## Change

Before requesting a software capture, read free space on the destination filesystem. A Colorsoft P6 needs 6321 KiB rounded up; require another 16384 KiB for recovery/native work, for a minimum 22705 KiB. Missing, malformed, or insufficient space fails before a capture request or destination truncation. Directory destinations are rejected.

Write into a newly created mode-0600 temporary file beside the destination. Require exactly 6471953 bytes, delete the guest copy after successful retrieval, and recheck physical frames=0. Publish with same-filesystem rename only after these checks. Failed/truncated copies or changed physical-frame guards remove the owned temporary file and preserve an existing destination.

The private paired controller now compares the captured comment body with the previously verified reference, removes each phase capture promptly, and cleans its own duplicate captures on exit. Keep capture work between phases for protocol continuity. This cleanup changes retained diagnostic-file pressure; label subsequent protocol versions rather than silently attributing every difference to AOT.

## Validation

Eight local cases execute the actual capture script with isolated Android/df shims:

- 22704 KiB refuses before request and preserves the old destination.
- Exactly 22705 KiB publishes the complete fixture as mode 0600.
- df failure and malformed availability refuse before request.
- Mid-copy failure and a short successful copy leave no partial publication.
- A changed physical-frame counter prevents publication.
- A directory destination is rejected.

`python3 -m unittest discover -s android/tests -p 'test_*.py'`: 17 passed. Shell syntax and git diff whitespace checks passed. No test fills the actual device filesystem. The next Colorsoft run, 1pQqYk, successfully captured its initial reader and cold-comment frame through the deployed guard; the latter matched the verified comment body exactly. This exercises real BusyBox df/mktemp, full-size retrieval, size checking, and rename. Both cold/warm comment bodies subsequently matched their verified reference exactly. The complete pair and automatic recovery passed, with zero retained trial PPM files and 66620 KiB available afterward, compared with 67168 KiB before the run. This validates bounded screenshot cleanup; it is not application speed evidence.

## Limits and rollback

This protects diagnostic storage, not application response time. The free-space check is not an atomic reservation against unrelated concurrent writers; temporary-file cleanup also matters if a write fails after the check. The fixed size applies to the current 1272 by 1696 Colorsoft P6 path.

Deploy the updated top-level script with Android stopped and no session locks. If reverting, restore the old script and retain an equivalent manual free-space check and immediate private-capture cleanup. Never remove book/library files or original reference evidence to make a trial fit.

## Evidence

Private evidence: android/private/headless-input/pair-Pn6tJf/, interaction-candidate-repeat-boot.log, completed-capture-backup.tgz, and completed-captures/. Only anonymous counters and this failure/recovery description belong in Git. Future captures retain the same content-transfer authorization requirements; this patch does not authorize exporting app content.
