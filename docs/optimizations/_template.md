# OPT-NNN: Specific change

- Type: runtime optimization / measurement / experiment / baseline.
- Status: pending / adopted / rejected / rolled back / superseded.
- Date: YYYY-MM-DD, with timezone; identify historical backfills.
- Related commits: implementation, fixes, deployment, and results; mark uncommitted work explicitly.

## Change

Describe the problem, change, and cost it is intended to reduce. Keep expectations separate from measured benefits.

## Conditions and metrics

Record device, system/application version, AOT, memory budget, I/O, refresh policy, entry path, content/layout, cache state, foreground status, and owner presence. Define metrics, units, sample counts, exclusions, and the control version.

## Results

| Date / session / version | Configuration | Samples n | Metric and unit | Correctness / recovery |
|---|---|---:|---|---|
| Pending | Baseline | 0 | Not measured | Not tested |
| Pending | Candidate | 0 | Not measured | Not tested |

Retain every independent trial, including failures, rather than only the best result. Mark missing measurements explicitly. Link reused samples without attributing them twice. Give n and range/median for aggregates. Separate asynchronous submission from actual completion.

## Conclusion and limits

State whether the evidence establishes a benefit, the adoption decision, remaining confounders, and missing measurements.

## Reproduction and rollback

Give exact parameters, required artifacts, checks, rollback configuration/backups, and device recovery checks.

## Evidence

Link raw logs, anonymous measurements, sessions, and related records. Keep private content out of Git.
