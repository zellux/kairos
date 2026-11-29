# OPT-057: Retain only timing events in log overlap deduplication

- Type: diagnostic analysis memory.
- Status: adopted locally; eight parser contracts and synthetic allocation comparison passed.
- Date: 2026-10-29, America/Los_Angeles.
- Related commits: follows `f5470c5`; implementation and this record are committed together.

## Change

`refresh-latency.py` deduplicates overlapping logcat snapshots before deriving reviewed page-turn timing. Its set previously retained every raw line, including unrelated Android traffic and lines that did not parse. That made analysis memory proportional to total input rather than the retained timing events.

Only lines that produce timing events now enter the deduplication set. Exact repeated timing events still appear once. Unknown messages are still ignored, capture boundaries still separate samples, and only explicitly reviewed pages enter comparisons. No metric definition, driver timing, device code or user data changes.

## Conditions and measurements

A local CPython 3 fixture generates 100,000 unique unrelated threadtime lines and one native-input event. Each parser reads the same file twice to exercise overlapping snapshots. The exact previous source at `f5470c5` and candidate are imported in one process; garbage collection precedes each run and `tracemalloc` measures that run's peak Python allocation. Three pairs alternate execution order. The output must be the same single timing event for every run.

| Metric | Previous all-line set | Candidate timing-event set |
|---|---:|---:|
| Runs | 3 | 3 |
| Peak median | 15,907,928 bytes | 24,834 bytes |
| Peak range | 15,907,928–15,909,554 bytes | 24,834–26,460 bytes |
| Retained timing events | 1 | 1 |

These are traced Python allocations on an intentionally noise-heavy generated log, not process RSS or Kindle runtime savings. A real log rich in retained timing events will retain more data. All samples remain in [057-log-parser-host.tsv](data/057-log-parser-host.tsv).

## Correctness and limits

Eight parser tests pass, including an additional noisy-overlap case, duplicate frame suppression, early snapshot recovery, failed/rejected input, small clock damage, capture exclusion, async submission timing and reviewed-page gating. No new device or physical panel claim is made. This optimization changes only the local analysis tool and requires no device deployment.

## Reproduction and rollback

Run `python3 android/tests/test_refresh_latency.py`. Export `git show f5470c5:android/refresh-latency.py` to an ignored/private control file, then run `python3 android/tests/benchmark_refresh_parser.py CONTROL_FILE`. The generated logs are temporary and contain no book content. Revert this commit to restore the earlier deduplication set; old logs and saved measurements remain compatible.
