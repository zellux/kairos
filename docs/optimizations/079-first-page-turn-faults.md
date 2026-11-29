# OPT-079: Sample the first page turn rather than comment opening

- Type: diagnostic baseline and experiment targeting.
- Status: one virtual first-forward/back cycle verified and restored; scoped ART candidate corrected; no latency improvement claim.
- Date: 2026-10-30, America/Los_Angeles.

The initial attempt was rejected before input because two post-launch body captures differed. Preserve it as an unstable-start validation, not a measured turn. A new attempt used the established bounded six-snapshot stability protocol and passed on the existing accepted ART/services/AOT, fixed 384 MiB, integrated bootstrap and fast polling. No HOME or graphics trial was installed. Private software snapshots show the expected next page, followed by an exact cropped-body return match; no reading content or hashes enter Git.

The patched diagnostic simpleperf records sampled fault addresses on the main thread at period 1, with no inheritance, in an eight-second recorder workload per interaction. The recorder-ready marker precedes native asynchronous input; process counters bracket input through recorder completion. The address sample totals match the main-thread major-fault deltas exactly in both windows. Profiling, readiness checks and snapshot work add overhead; these windows are not input-to-visible latency measurements.

| Observation | First forward | First back |
|---|---:|---:|
| Counter bracket duration | 8.62 s | 7.83 s |
| Main-thread major faults / address samples | 2,894 / 2,894 | 701 / 701 |
| App task read_bytes delta | 32,829,440 bytes (31.31 MiB) | 4,448,256 bytes (4.24 MiB) |
| Main CPU user + system ticks | 47 + 33 | 22 + 11 |
| Cgroup limit-hit delta | 414 | 396 |

Main-thread forward fault-address shares: app odex 47.06%, boot OAT 19.32%, system fonts 17.07%, system libraries 9.09%, other managed mappings 3.18%, other mappings 2.63%, APK 1.66%. No samples were attributed to gralloc/shared-memory mappings in this first-turn window. Back faults were 75.04% app odex, 21.68% boot OAT and small remaining categories. Fault counts are not bytes read or stall-time shares; app read_bytes aggregates application I/O across threads, not just the sampled main thread. The absence of gralloc faults does not measure the resident buffer footprint or rule out indirect memory-pressure costs.

The container's final peak was 402,653,184 bytes, limit hits 21,717, and OOM kills were zero at the post-interaction check. Original preventScreenSaver value 0 and perf_event_paranoid were restored/unchanged. The software forward/back proof, stopped session and physical frame count 0 passed. Private raw addresses, captures and reports remain in android/private/first-turn-faults-20261030/; temporary device PPM exports were removed after copying. Public counters and categories are data/079-first-turn-counters.tsv and data/079-first-turn-fault-categories.tsv.

## Consequence for OPT-078

The first boot/font candidate matched only boot.oat. This first-turn sample places 407 of the 559 boot-OAT faults in boot-framework.oat, compared with 85 in boot.oat; the remainder span other Android 7 split boot modules. A boot.oat-only trial would miss most of this observed target.

The default-off helper now also accepts direct ARM boot-*.oat basenames, with the same strict basename/range/process checks. The product's actual split modules were inspected. ARM64, traversal, nested, deleted, .art and trailing-suffix paths remain excluded. The real VMA test now uses boot-framework.oat, covers split-name matching and passes again; ART rebuild succeeds in 21 s. Corrected libart SHA-256: d2ac37e10f53be2aa5f2079a1de1137ca56abdf85c1d7ed72c077e0fdf3bfa0b. The initial candidate remains preserved separately; neither candidate has been installed at this checkpoint. The device off/on trial must still verify which startup-font VMAs were actually covered.
