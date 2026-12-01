---
title: Dry-column short-circuit interleaved experiment
status: Current
document-kind: evidence
scope: Native and Node WASM controlled experiment at a69e2d6e; default-off tradeoff retained
canonical-for: []
last-reviewed: 2026-12-01
related-documents: [dry-column-experiment.md, native-lane.md, wasm-core-7aa-results.md]
---

# Short-circuit dry-column experiment

The narrower accumulation revision passed every bounded correctness gate and
improved the zero-Water near-empty fixture, but retained slower wet workloads.
**Keep it default-off and do not promote it as a general Web optimisation.**
This is the second measured candidate, separate from the original bitwise-OR
experiment at `63722e63ad8a29c1d9ac26905184cbc2caa73e6c`.

At source `a69e2d6ef244cc857eea6fd1baa6da75369a9dfc`, the only native revision
changes the local boolean accumulation from `has_water_mass |= predicate` to
`has_water_mass = has_water_mass || predicate`. The predicate reads a scratch
mass value that was just assigned. The macro
`CYBERSAND_PERFORMANCE_DRY_COLUMN` remains opt-in. The gathered-mass proof and
mandatory head/meta, dry/clean, flux, apply and future-activation updates are
unchanged; see [dry-column-experiment.md](dry-column-experiment.md).

## Evidence and exact gates

[Run 46562519244](https://github.com/techrote/cybersand/actions/runs/46562519244)
passed all three jobs. Each job passed 30 receipt/coordinator contract tests.
The complete corpus uses all 12 registered fixtures, native and pthread workers
one/four and compatibility worker one, with one fresh process per arm/group.

The timing subset is near-empty512, dense2048, Wave512 and Current1024.
Native executes ABBA then BAAB (four fresh processes per arm/group); compatibility
and pthread WASM execute one ABBA block (two per arm/group). The coordinator
completed every scheduled case: native 64, compatibility 16 and pthread 32.
Together with the complete corpus, this is **232 unique performance receipts**.
No failed row or scheduled case was omitted. Every comparison reported exact
physical, state and content equality; source/build/executable joins passed.

Native also passed both independent future-state suites across macro OFF/ON and
workers one/four. The future-activation suite compared all 328 witnesses, including
late first wetting after epoch rollover, masks, partial regions, erase/re-entry
and alternate liquid parameters. The existing empty-derived suite compared its
full 1416 values (177 checkpoints with eight fields). The pinned workflow checks
exact counts and entire payload equality except the worker field.

| Profile | Job | Artifact | ZIP SHA-256 |
|---|---|---|---|
| Native | [142353306079](https://github.com/techrote/cybersand/actions/runs/46562519244/job/142353306079) | 15447041467 | `d12b15d09a382e8b6f51449bde27c9a02d64bdda81af3733490bb241bbc2553b` |
| Compatibility WASM | [142353305735](https://github.com/techrote/cybersand/actions/runs/46562519244/job/142353305735) | 15447065946 | `8fa85b86dd0d86677e4951ef8bf3e08e6b50c879c7f3424b7946ddc35e20c208` |
| Pthread WASM | [142353306208](https://github.com/techrote/cybersand/actions/runs/46562519244/job/142353306208) | 15446411903 | `a26d475b8692780c4e9e2fde228c29522b4fc4b8a605754201fca55f18e4369c` |

[dry-column-interleaved-results.json](dry-column-interleaved-results.json)
retains every printed summary and official comparison row, compiler command,
binary hash, completion record and gate. Full original campaigns, per-case
stdout/stderr, ordering, binaries and lifecycle witnesses remain in those
artifacts. The local executor was unavailable during this reduction, so the
artifact ZIPs were not independently re-downloaded. The successful hosted gates
and their exact source are reported without inventing missing raw values.

## Interleaved timing results

Time is the median of each receipt's measured-tick p50, in milliseconds.
The comparison tool then divides candidate by control. The throughput column
instead uses measured native ticks divided by the harness's complete measured
wall window, aggregated by the comparison tool. A positive time change is
slower; a positive throughput change is faster. These are unpaced native or
Node core rates, not browser frames or actual wall-clock game progression.

| Profile | Fixture | Workers | Control ms | Candidate ms | Tick-time change | Native-throughput change |
|---|---|---:|---:|---:|---:|---:|
| native | current-mixed1024 | 1 | 14.921 | 14.762 | -1.07% | +1.19% |
| native | current-mixed1024 | 4 | 7.456 | 7.402 | -0.72% | +0.82% |
| native | dense2048 | 1 | 253.517 | 256.068 | +1.01% | -1.15% |
| native | dense2048 | 4 | 122.377 | 122.702 | +0.27% | -0.62% |
| native | near-empty512 | 1 | 1.159 | 0.998 | -13.93% | +15.00% |
| native | near-empty512 | 4 | 1.010 | 0.919 | -9.00% | +11.20% |
| native | wave512 | 1 | 7.464 | 7.565 | +1.34% | -1.24% |
| native | wave512 | 4 | 4.395 | 4.403 | +0.20% | -0.55% |
| compat | current-mixed1024 | 1 | 13.124 | 12.960 | -1.25% | +1.12% |
| compat | dense2048 | 1 | 275.357 | 281.933 | +2.39% | -2.26% |
| compat | near-empty512 | 1 | 1.363 | 1.254 | -7.99% | +8.15% |
| compat | wave512 | 1 | 8.087 | 8.391 | +3.75% | -3.50% |
| threaded | current-mixed1024 | 1 | 10.337 | 10.201 | -1.32% | -0.78% |
| threaded | current-mixed1024 | 4 | 5.001 | 4.851 | -2.99% | +2.47% |
| threaded | dense2048 | 1 | 210.557 | 211.021 | +0.22% | -0.69% |
| threaded | dense2048 | 4 | 90.639 | 92.240 | +1.77% | -1.56% |
| threaded | near-empty512 | 1 | 0.981 | 0.856 | -12.73% | +14.17% |
| threaded | near-empty512 | 4 | 0.870 | 0.798 | -8.21% | +10.74% |
| threaded | wave512 | 1 | 6.121 | 6.198 | +1.25% | -1.19% |
| threaded | wave512 | 4 | 3.526 | 3.641 | +3.28% | -3.31% |

The zero-Water scene improves in all five interleaved runtime/worker cases.
Compatibility still slows Wave512 by 3.75% and dense2048 by 2.39%. Threaded Wave
is 1.25%/3.28% slower at one/four workers; dense is 0.22%/1.77% slower. Native
Wave and dense changes are smaller but remain unfavorable in these summaries.

Current1024 executes the alternative Current solver, so this Wave branch is
inactive. It varies by roughly -0.7% to -3.0% in tick-time summaries, and its
one-worker threaded throughput even moves in the opposite direction to its
median tick time. That control demonstrates remaining host and code-layout
variation and reinforces why tick medians, semantic throughput and tails must
remain distinct.

The full-corpus one-repeat campaign is also retained, including regressions
outside the four interleaved fixtures. It is a broad correctness and exploratory
performance check, not a replacement for the interleaved evidence.

## What the revision establishes

The experiment confirms that dry arithmetic can be skipped without changing
the bounded future-state witnesses, and that per-cell certification has a
measurable tradeoff. It does not justify paying that cost in every wet workload
for a near-empty gain. The short-circuit expression was motivated by the
original candidate assembly's per-Water-cell flag update; new machine-code
inspection is still separate from these dynamic outcomes.

The ordinary-control WASM payloads at this source are byte-for-byte identical
to the controls at `7aa12f4393c093304c96c2404069780439c3de67`:

- Compatibility: `efb245f781c6c55cbeb6cd13bd0a2a529b4f302feec8f9bd06a32477cfac4644`.
- Pthreads: `6e835651865cf7c1fbbd5a6729e483db8886af25593ef179a2e362ce7ebb064b`.

This is direct build evidence that the revised opt-in code does not enter the
ordinary WASM control. JS glue filenames differ because the output basenames
differ.

ABBA/BAAB controls order without eliminating all hosted variance. Dense2048
has only 16 measured ticks per process, so rare-tail statements remain weak.
The original and revised candidates ran on different hosted runs and designs;
the smaller dense penalty here cannot be credited solely to the one-line
revision. These are cloud results, not owner Firefox/TITAN RTX measurements.
Any later narrower certificate experiment must retain this result and pass its
own exact-source correctness and timing gates.
