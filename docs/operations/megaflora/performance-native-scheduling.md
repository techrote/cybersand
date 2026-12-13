---
title: Botanical performance native scheduling
status: Current
document-kind: evidence
scope: MEGAFLORA-PERFORMANCE-001 exact epoch-reset mechanism, mutation custody and scoped qualification
canonical-for: [megaflora-performance-native-scheduling]
last-reviewed: 2026-12-02
related-documents: [botanical-renaissance-performance.md, ../../architecture/simulation-tick-and-threading.md, ../../architecture/chunk-tile-and-buffer-model.md]
---

# Botanical performance native scheduling

## Conservative zero-epoch certificate

The candidate retains the existing eight-bit epoch and its 255-tick cycle.
When the cycle wraps, every stored cell epoch still becomes literal zero before
pending events or material work. A chunk that has remained untouched since its
previous clear already has precisely that representation, so its cell array can
be skipped.

One derived boolean in `World::Chunk` records whether epochs may be nonzero.
Fresh and restored chunks start uncertified. At tick entry the coordinator
harvests the existing `changed_this_tick` witness before clearing that witness.
The wrap path additionally reads the preceding tick/between-tick witness, clears
all cells of each uncertified chunk, then certifies that chunk. A between-tick
paint or erasure invalidates the certificate before its witness is retired even
if no material work follows. A recently active chunk may still pay one full
chunk clear at its next wrap. Repeated quiet wraps avoid all resident cell-array
visitation.

There is no lazy cell representation, altered epoch equality, hash normalization,
new persistent cell field, allocation, worker store or per-cell bookkeeping.
The existing physical hash and supported snapshot formats are unchanged. The
boolean's compiler-specific header size is included by existing storage accounting.
This mechanism can prefilter the separate #815 parallel-clear experiment: it
does not select that donor's worker path or create a second scheduler authority.

## Mutation-path audit

| Epoch-writing path | Existing serialized mutation witness |
| --- | --- |
| Ordinary `write_cell` and authoring `set` | Direct `changed_this_tick`, or `JobEffects::record` followed by the phase merge |
| Whole-tuple movement, swaps and FreeMass transfer | Both source and destination publish the same direct/merged witness |
| Pressure take/give | The local `witness` helper publishes direct or merged chunk effects |
| Ballistic Water deposit and release | `write_transferred_water` publishes the direct witness |
| Bulk Wave Water creation/removal | Worker-local `half.changed` and touched bounds are reduced by the existing serialized Wave merge |
| Supported physical restore | Each newly allocated chunk begins uncertified, including saved stamps on Empty cells |
| World clear/replacement | Retires all previous chunk certificates with their storage |

Wake-only and deadline-only observations need not invalidate a zero certificate:
they do not stamp any cell. Temperature-only edits may conservatively invalidate
it and therefore cannot cause an unsafe skip. A failed partial tick remains
quarantined under the existing World contract.

## Exact development comparison

The first candidate is compared against unchanged #862 source
`867b31fcb3bee9a7b092e74641e30053fe1bb27a` using the identical standalone
[`test_epoch_clear_certificate`](../../../native/tests/test_epoch_clear_certificate.cpp)
fixture. The [identity receipt](evidence/performance-native/epoch-first.json) binds
both world sources, fixture, compiler, executable bytes and complete output digest.
The [checkpoint stream](evidence/performance-native/epoch-trace.csv) retains exact
state, physical and supported serialized-byte digests.

Both executables pass 15,924 assertions; their complete output bytes match.
Eleven 1,024-tick trajectories cover one/four-worker phased execution plus serial,
quiet authoring, developing/damaged flora, FreeMass, pressure and Wave. State and
physical hashes enter the comparison every tick. Declared checkpoints cover
254/255/256, 509/510/511, late static edits/removal, new chunks, excluded-region
edits, re-entry, support cuts and finite nutrient addition. Supported snapshots
are restored across later wraps and checked for exact physical continuation and
byte-identical immediate reserialization. Wave serialization remains unsupported.

`make epoch-clear-certificate-test` compiles the additional
`CYBERSAND_VERIFY_EPOCH_CLEAR_CERTIFICATE` oracle. At every wrap it checks every
cell, including any skipped chunk, and terminates if a nonzero stamp survives.
This deliberately expensive oracle is absent from ordinary application builds.
`make epoch-clear-certificate-sanitize` supplies the corresponding ASan/UBSan
entry point; its declaration does not imply it has already passed.

This first receipt establishes scoped Linux development correctness. Combined
candidate, ordinary native/material suites, current-source Windows/MSVC execution,
matched production performance and owner acceptance remain separate gates. The
original failed botanical campaigns remain unchanged in the predecessor report.

## Optional phase and work profile

`make build/megaflora_work_profile` builds a separate diagnostic copy of the scale workload with
`CYBERSAND_NATIVE_WORK_PROFILE`. Ordinary native builds contain none of these
fields, timers or counters. This standalone diagnostic appends `work_` columns
to the diagnostic per-tick CSV and declares the extra work in its measurement
contract. The ordinary `native/bench/megaflora_scale.cpp` remains byte-identical
to the #862 control; the instrumented driver is
`native/bench/megaflora_scale_profile.cpp` and is not used for acceptance.
Every translation unit sharing `TickStats` must use the same define;
this is not a runtime or ordinary Workbench setting.

The profile separates tick entry, epoch clearing, queued events and ballistic
Water, pressure preparation, bulk Wave, active-core gathering, job preparation,
phase execution/barriers, effect merging and tick finish. Epoch/event/pressure/
Wave intervals are nested inside entry and must not be added to it again.
The remaining difference from the external native timer includes function and
clock overhead, completion bookkeeping, and optional post-tick settled-discovery
or pressure-certificate work. The profile does not claim complete CPU accounting.

Job-local counters report scanned cells and botanical kernel admissions; the
coordinator reduces these at the existing barriers. A scan count includes cells
rejected by epoch or material activity checks. Botanical admissions include
sources subsequently rejected by an obstacle mask. Epoch counters distinguish
cell arrays actually cleared from certified chunks skipped; metadata counters
name chunk visits in the two entry loops and finish loop. No scan is added merely
to count population. The separate optional botanical census owns planner,
proposal, nutrient and structural events.

Execution times include dispatch and waiting. Per-job elapsed sums overlap when
workers run concurrently, and are neither elapsed tick time nor measured CPU
utilization. `job_max_ns` identifies the longest observed individual job; it does
not assign work to particular workers. Existing `observed_workers` continues to
report actual pool participation. No hardware cache, branch or bandwidth counters
were available from this instrumentation.

The diagnostic adds 176 bytes to each `TickStats` on this GCC platform, including
its fixed four-phase array. With the unchanged scale reserve of 8,192 results,
that is 1,441,792 additional reserved bytes, already included by native owned
storage estimates. It adds no persistent cell bytes, unbounded event stream,
allocation during scanning or worker-shared counter increments.

`make native-work-profile-test` checks accounting over quiet wraps, ordinary
edits, active mixed botanical/material work, one/four workers and serial mode.
The local build passed 19,603 assertions. The existing eleven 1,024-tick epoch
trajectories also passed 15,924 assertions with instrumentation enabled, producing
the same complete output SHA256 as the unchanged control. These are semantic
checks, not tests of a minimum clock duration.

### Development profile and measured diagnostic cost

The [source/binary receipt](evidence/performance-native/native-profile-first.json)
and [complete compressed raw file map](evidence/performance-native/native-profile-runs.json.gz)
retain the exact recipes, per-tick CSVs, snapshots, summaries, compile inputs and
process outputs. This profile uses B1 plus the original #862 botanical kernel,
not the later combined botanical optimisations. It ran on the same shared Linux
AMD EPYC host as the exploratory activity-table measurements; other development
work was present. One-worker observations used CPU 8, and the four-worker
observation allowed CPUs 0–7. These are causal diagnostics, not a hosted acceptance
campaign or a qualified worker speedup claim.

| Full diagnostic workload | Native seconds | Scan cells | Botanical admissions | Execution / native time |
| --- | ---: | ---: | ---: | ---: |
| Fungal 512×512, 8,192 ticks, one worker, profile repeat 1 | 3.3094 | 68,722,688 | 8,595,461 | 96.72% |
| Fungal 512×512, 8,192 ticks, one worker, profile repeat 2 | 3.1886 | 68,722,688 | 8,595,461 | 97.06% |
| Retained forest 2048×1024, 2,048 ticks, one worker | 55.4261 | 690,987,008 | 109,677,361 | 98.65% |
| Same retained forest, four workers | 20.3351 | 690,987,008 | 109,677,361 | 96.18% |

The two forest executions have identical content hash, 111,266,935 visits,
2,945,823 reported changed updates and 94,437 final botanical cells. The fungal
ABBA observation retained all 8,192 ticks, 8,614,610 visits, 233,839 changed
updates, 8,323 final botanical cells and identical content hash in both builds.
Full trajectory equivalence comes from the independent fixture, not those totals.

The fungal plain/profile/profile/plain native totals were 3.6392, 3.3094, 3.1886
and 2.9577 seconds. Their broad overlap does not establish a reliable active-work
instrumentation overhead. The raw receipt separately reports active and rest
cost; the timer overhead is material when the underlying tick is already nearly
idle. Production timing must continue to use the ordinary diagnostics-off build.
The concentrated execution share supports continued local kernel/read reduction:
metadata sorting or parallel orchestration alone cannot explain most active
botanical cost in these samples.

## Retained activity-classification experiment

The separate [research packet](../../../tools/megaflora_performance/experiments/native-activity/README.md)
retains the unapplied compact activity-table patch, exhaustive predicate oracle,
full matched-work exploratory receipts and the adverse **88.365%** one-worker
heavy-growth retention observation. All 36,306,944 predicate comparisons passed,
but timing results were inconsistent across interleaved runs. The classifier is
not selected into the ordinary candidate; exact predicates alone are insufficient
performance justification. No threshold or workload was changed to select it.

The first profile receipt binds the instrumented driver under its development
filename before this diagnostic copy was separated. That historical source hash
is retained unchanged. The follow-up restores the ordinary acceptance driver
exactly and moves the identical measurement logic into the explicitly guarded
profile driver; no historical result is relabelled as an acceptance run.

## Source-address reuse experiments

The separate [source-admission packet](../../../tools/megaflora_performance/experiments/source-admission/README.md)
retains two exact coordinate-reuse patches, oracle results and complete raw
exploratory measurements. Passing source-address and trajectory checks did not
establish performance suitability: the first variant observed **88.571%**
heavy-growth retention and **97.643%** full 32,768-tick botanical-forest retention.
A cursor-based variant had modest positive short samples but remains unselected
pending complete-work qualification against the stronger A5 kernel. Neither
patch is part of the ordinary candidate.
