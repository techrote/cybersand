---
title: CI Renaissance observed runner work and setup attribution
status: Historical evidence
document-kind: audit
scope: Same-source job costs, nested process timings, retry accounting and shared-budget limits
last-reviewed: 2026-12-02
---

# Runner economics

Current accepted-main
[GDExtension run 46772438207](https://github.com/techrote/cybersand/actions/runs/46772438207)
consumed **17,847 observed runner-seconds, or 297.450 unweighted runner-minutes**,
including the actual retry. Its first attempt used 17,419 seconds; three new
retry executions added 428 seconds. Retained successful job representations
consume no new time. Naively summing both API attempt inventories overcounts
17,034 seconds. The original failed Windows case and original failed coverage reducer
remain evidence, even though the retry eventually completes.

These observations concern tested source
`7b991938a2b66e3d82e062873eac654eada02282`, tree
`0b031d490a90845bc3b0fa5c71f26d0eb70d3ec3`. Parent-owned baseline and retry
receipts supply the complete per-attempt producer register. The
[cost observations](runner-cost-observations.json) here add phase attribution
and fixed-duration scheduling sensitivities, without replacing those receipts.

## Where regression time goes

The first attempt contains all 565 Linux and 533 Windows case observations.
The failed original Windows observation is counted as actual work and excluded
from successful timing estimation. Process/import telemetry is nested inside
job execution time; adding it to runner time would double count.

| Original attempt 1 | Linux | Windows |
|---|---:|---:|
| Complete source-derived shards | 36 | 34 |
| Actual shard runner-seconds | 7314.000 | 9106.000 |
| Case process seconds, including original failures | 5495.225 | 6776.050 |
| Project import seconds | 334.696 | 518.312 |
| Job time outside regression wrapper | 1395.000 | 1621.000 |
| Wrapper remainder after cases/import | 89.079 | 190.638 |
| Case share of shard job time | 75.133% | 74.413% |

The wrapper remainder includes harness work, result serialization, runtime
checks and readbacks. It is not a measurement of filesystem overhead alone.
Job-step boundaries have one-second precision while case/import telemetry has
finer timing; small differences include rounding and inter-step gaps.

The clean premerge accepted-#845 run at tested merge
`27f017d05ac48d8a915bb1ae66a6d3f4ba9aef9a` consumed 17,571 whole-workflow
runner-seconds. Its same 36/34 shard population consumed 7,361/9,010 seconds,
with cases taking 5,472.806/6,740.378 seconds and imports 331.219/493.955 seconds.
That close phase scale is useful context, but the hosts/queue/source differ;
the comparison is not a controlled performance experiment.

## Repeated setup is material, but accepted reductions already exist

On main, source checkout alone occupies 893 Linux seconds and 1,119 Windows
seconds across the 70 shards: **2,012 runner-seconds (33.533 minutes)**, or
12.25% of original shard runner time. Average checkout is 24.806 seconds Linux
and 32.912 seconds Windows. The current regression checkout explicitly fetches
full history because material authoring validates immutable compatibility
ancestry. Replacing it with a shallow checkout would invalidate that contract.

Other measured original-attempt costs include 156 seconds to restore Linux
runtime artifacts, 22 seconds to verify/install them, and 77 seconds to prepare
Godot. Windows spends 47 seconds downloading the shared Rapier producer payload,
73 seconds verifying its bytes/custody, 47 seconds downloading the native
candidate, eight seconds installing it and 32 seconds acquiring official Godot.
These are aggregate API step costs; archive download/extraction stages are not
all independently timed within them.

The Windows harness controls run once on shard zero (38 seconds in this run),
and the blocked-main-thread watchdog controls run once per platform, two
seconds each. They already avoid repeated complete harness qualification on
every shard. Runtime builds are already shared; committed Windows Rapier is
acquired once in its producer and distributed by verified artifact. This
programme must preserve those accepted mechanisms rather than claim them as
new reductions.

Outside-wrapper time plus imports averages 48.047 seconds per Linux shard and
62.921 seconds per Windows shard. Some controls are one-per-platform and
checkout varies, so those averages are only a scale estimate for additional
shard overhead. The provisional long-case hints alone would have increased
36/34 to 44/43 shards under the old 300-second quotient. The
[bounded indivisible-unit correction](regression-sharding.md) retains 36/34,
avoiding seventeen proposed additional preparations without deleting a single
case. No runner saving against current main has yet been measured; current
main already has 36/34.

This attribution motivates a separately registered sparse-working-tree
experiment for regression shards, retaining full history and all required
inputs. No checkout exclusion is admitted by this report. Source/tree identity
does not by itself prove that every file needed by a command was materialized.

## Same-source qualification and account demand

The main-source Native workflow
[46772438057](https://github.com/techrote/cybersand/actions/runs/46772438057)
uses 5,071 observed runner-seconds. Documentation/provenance
[46772438073](https://github.com/techrote/cybersand/actions/runs/46772438073)
uses 533 seconds. Combining their original execution intervals with GDExtension
attempt 1 yields a peak of 23 actual simultaneous jobs and 23,023 runner-seconds.
Including the actual GDExtension retry brings these three workflow totals to
23,451 seconds, or 390.850 minutes. This is a stated three-workflow population,
not a claim that all programme requirements have completed. The recovered
palette reference uses another source and is deliberately excluded from this
same-source sum.

The six Native family jobs start within one second of each other, but their
actual durations differ: soliding-normal finishes well before worldgen and
sanitizer tails. Holding six background slots throughout an offline regression
simulation is a conservative scenario assumption, not observed continuous
Native occupancy. The [scheduling analysis](runner-scheduling.md) varies other
demand explicitly instead of assuming the owner has 40 free slots.

The documented owner-reported 40 standard hosted slots are shared among
simultaneous PRs, specialized campaigns and other repositories. The routine
8/8/6 matrix settings describe potential job admission, not physical cores,
account-wide availability or a reservation. No other programme was cancelled
or interrupted for this lane's work. No owner-wide billing rate or private
quota has been inferred.

## Timing and accounting admission

The root retry-accounting implementation was independently reviewed against
the original historical 8/8 two-attempt metadata. The attempt endpoint reports
creation at `2026-11-22T00:37:47Z` but start at `00:37:46Z` for its first
attempt. Treating that one-second API-origin inconsistency as missing
executions would discard a valid complete cost population.

The correction preserves full run/source/consecutive-attempt and complete-job
admission, counts the 60 actual historical executions once (11,734 seconds),
and preserves three original non-success executions. It records a machine
clock limitation and leaves event-origin intervals unavailable. It does not
invent a corrected clock, turn an unknown duration into zero, or infer test
qualification from a metadata success. Eighteen retry controls and thirteen
single-attempt metric controls passed after this correction.

Original inputs and archive identities own the observations; reports are
derived views. Case coverage reducers still authenticate actual execution and
runtime identity independently. Missing files, source mismatch, incomplete
pagination, contradictory retained aliases and failed required reducers cannot
be converted into a successful qualification by an attractive timing report.

## Admission disposition

Read-only, failure-sensitive modelling and corrected retry accounting are
**SAFETY GO — PERFORMANCE BENEFIT INCONCLUSIVE** once cumulative tooling gates
pass. The planner remains **PERFORMANCE HOLD** until prospective hosted results.
Higher fan-out and production RAM-first remain **PERFORMANCE HOLD**. Current
measured work is an authenticated baseline; this lane has not demonstrated a
hosted wall-time or runner-minute improvement against that baseline.

Future comparisons must retain both platforms' original exits, complete
inventory/coverage, setup and artifact costs, failed attempts, actual runner
peaks and shared-capacity limitations. Linux/Windows billing weights, rounding
and account arrangements can differ from this unweighted time accounting;
actual financial cost requires the owner's billing data.
