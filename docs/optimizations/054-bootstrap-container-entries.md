# OPT-054: Batch ordered bootstrap commands at the container boundary

- Type: startup process work.
- Status: offline bootstrap contracts passed; device deployment and latency measurement pending.
- Date: 2026-10-29, America/Los_Angeles.
- Related commits: follows `ac115e1`; implementation and this record are committed together.

## Change

Initial startup entered the container separately for 14 property writes and 10 service-start requests. Each entry repeats host lease/init identity checks, process discovery, the shell wrapper and namespace entry. The readiness loop also entered separately for each of five Java services.

The same ordered setup now runs in one guest shell under the existing 20-second timeout and lease/init identity gate. Its `set -e` prevents service startup after an earlier failed property write; zygote remains last and starts only after display/profile/dexopt properties. Each readiness iteration checks all five services in a second bounded entry and succeeds only when all are present. Property polling intervals, individual milestones, cancellation/owner monitoring, memory checks and service lists are unchanged. No asynchronous setup, earlier physical handoff or increased memory budget is introduced.

## Conditions and metrics

The actual production bootstrap runs against the existing guest-service fixtures, with an added counter at the `android-shell.sh` boundary. The fixture executes the candidate guest scripts against controlled `setprop` and `service` tools rather than pretending a batch succeeded. The control is the exact bootstrap at `ac115e1`. Both runs use the Kairos profile, all services immediately ready, an already-installed Kairos package and the same accepted content/readiness responses.

| Run | Samples | Container wrapper entries for the complete fixture boot |
|---|---:|---:|
| Previous bootstrap at ac115e1 | 1 | 48 |
| Candidate | 1 | 21 |

This removes 27 host/container boundary entries (56.25%) in this fixed path. It does not remove the underlying guest property writes or service queries. Real readiness polling counts vary; the reduction per fully successful five-service readiness pass is four entries. This metric is process work, not a startup-time result.

## Correctness and limits

All eight bootstrap/profile tests pass: normal Kairos, exact setup ordering and entry count, property-write failure before zygote, missing Java service, missing Kairos, original WeRead installation/launch, rejected WeRead splash-only readiness and unknown profile before mutation. The two init-configuration tests, shell syntax and whitespace checks pass. The first local test run had two fixture assertions to update for the new command boundary (the profile is now a shell argument and the measured entry count is 21); these were assertion corrections, not device runs.

Kindle was offline and the owner had no physical access. Device deployment, actual elapsed-time improvement, long boot behavior and physical launch/cancel acceptance remain unmeasured. The batched setup shares one 20-second bound instead of restarting that timeout for each property command; a stuck setup therefore fails within that bound. The outer reader remains responsible for recovery as before. VersionName stays 0.1.

## Reproduction and rollback

Run `python3 android/tests/test_reader_profiles.py`, `python3 android/tests/test_init_config.py` and `sh -n android/kindle/android-reader-boot.sh`. For the entry comparison, use `ReaderProfileTests.setUp()` and `boot('kairos')`, replacing only the fixture copy of the bootstrap with `git show ac115e1:android/kindle/android-reader-boot.sh` for the control, and count lines in its `entries` file. Both paths must return zero and publish `app.ready`.

Revert this commit and repackage the host payload to restore the previous separate entries. No Android APK, ART, boot image or user data changes are involved. Do not deploy to an active reading session; first verify stopped state.
