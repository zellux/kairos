# OPT-069: Stream private UI-memory snapshots into aggregate accounting

- Type: local diagnostic Python allocation.
- Status: adopted locally; generated-profile accounting and failure checks pass.
- Date: 2026-10-29, America/Los_Angeles.
- Related commits: follows `2b1b6af`; implementation and this record are committed together.

## Change

The UI-memory report read each entire smaps file, split it into lines, retained a dictionary for every mapping, then made another list of graphics mappings. It now reads profile snapshots through file iterators and validates/aggregates each completed mapping as the next header arrives. The final record is validated at end of input. It retains one current mapping plus unique graphics backing identities and the FD-size dictionary, rather than all ordinary mapping records or source text. It still processes each of the twelve stage/role snapshots sequentially.

The existing text-input summarize/backing_sizes APIs remain supported. Those callers still supply their complete text; the profile/CLI path uses open file streams. ExitStack closes both snapshot files on success and failure. The output columns, row order, alias accounting, optional SwapPss default, absent-FD unknown value and explicit mapped-only behavior remain unchanged. Aliases use the maximum mapped size per backing identity while PSS/RSS and virtual span sum their individual mappings. No requested size is inferred from mapped pages.

## Matched generated-data comparison

The control is the exact tool at `2b1b6af`, preserved privately before editing. The benchmark creates a completed twelve-snapshot profile with 5,000 ordinary generated mappings and three graphics mappings per snapshot. Two graphics aliases share one backing and have different mapped sizes; a second backing has its own exact requested byte size. Total smaps input is 5,899,188 bytes. All paths/content are synthetic, with no device, screen, book or account data.

Three measured pairs alternate execution order. Both call their actual profile function on the same temporary files. Garbage collection precedes each run; tracemalloc covers profile parsing and retained result rows. Every returned row must match independently calculated totals and stage/role order, outside the allocation measurement.

| Metric | Retained-record control | Streaming candidate |
|---|---:|---:|
| Runs | 3 | 3 |
| Peak traced allocation median | 5,788,903 bytes | 41,370 bytes |
| Peak traced allocation range | 5,788,903–5,795,303 bytes | 41,370–48,655 bytes |
| Aggregate fields and row order | Exact expected match | Exact expected match |

All six samples remain in [069-ui-memory-streaming-host.tsv](data/069-ui-memory-streaming-host.tsv). This is local CPython peak allocation for one generated profile shape, not RSS/PSS of the reporting process or any Kindle/Android memory reduction. Many distinct graphics backing identities still require proportional dictionaries. Parse speed, battery, first-frame time and production-profile distributions are unmeasured.

## Correctness and scope

Eight focused tests pass locally. They cover shared aliases, different alias sizes, summed accounting, no graphics, absent backing sizes, conflicting FD records, empty/incomplete records, invalid first/middle/final streamed records, span mismatch, missing backing identity, all twelve profile snapshots, explicit mapped-only input and failed-profile rejection. The full local discovery passes 70 portable tests with twelve explicit Linux/dependency skips. This record has no new Linux result; the earlier 79-test Linux candidate run predates these local-tool changes.

The device runtime/host packages remain byte-identical to the [manager checkpoint](manager-checkpoint-20261029.md). No source transfer, device connection, installation, memory admission or version change is needed for this local tool. Public version remains 0.1.

## Reproduction and rollback

Run `python3 -m unittest discover -s android/tests -p test_ui_memory.py -v`. Export `git show 2b1b6af:android/ui-memory.py` to a private control file, then run `python3 android/tests/benchmark_ui_memory.py CONTROL_FILE`. It creates and deletes a synthetic profile automatically. Raw baseline, six measurements and local regression output remain in ignored `android/private/ui-memory-streaming-20261029/`.

Revert this commit to restore retained-record parsing. Existing private snapshots and TSV consumers need no migration; profile failure still prevents report publication through the existing CLI path.
