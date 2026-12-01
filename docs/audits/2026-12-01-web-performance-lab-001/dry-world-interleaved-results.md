---
title: Zero-visible-Water certificate interleaved results
status: Current
document-kind: evidence
scope: Native and Node WASM experiment at 229e9ef8; qualified correctness, mixed timing, default off
canonical-for: []
last-reviewed: 2026-12-01
related-documents: [dry-world-certificate.md, dry-column-interleaved-results.md, wasm-core-7aa-results.md]
---

# Zero-visible-Water certificate results

The third candidate passed the complete corpus, interleaved exact-state gates,
and all three future-state suites. It improved the zero-Water near-empty scene
but still showed wet-workload regressions and a large inactive-control shift in
the compatibility job. **Keep it default-off. No general Web speedup or
production promotion is justified by this result.**

The candidate is `CYBERSAND_PERFORMANCE_DRY_WORLD`, at exact source
`229e9ef82e81963362eab7dc3177cbf4574e8d04`.
It reads the authoritative visible Water quantity once per Wave column task and
only skips three arithmetic sections when that quantity is exactly zero. The
original per-column experiment remains separately available. The invariant,
ordering argument and pre-publication default-off proof are in
[dry-world-certificate.md](dry-world-certificate.md).

## Exact-source evidence and successful qualification

[Run 46565428539](https://github.com/techrote/cybersand/actions/runs/46565428539)
completed all three jobs. Each passed the 30 receipt/coordinator contracts.
The full corpus covers 12 fixtures, workers one/four for native and pthreads,
and worker one for compatibility, with one process per arm/group.

The four-fixture timing subset uses native ABBA then BAAB (four processes per
arm/group) and WASM ABBA (two per arm/group). All scheduled cases completed:
native 64, compatibility 16 and pthread 32. Full and interleaved campaigns together
retain **232 unique performance receipts and 80 successful comparison groups**.
Every accepted equal-work comparison preserves physical, state and content
hashes. Source, build, executable identity and completeness gates passed.

Native qualification additionally compared all of the following across ordinary
and candidate builds at workers one/four:

- All 328 existing late-activation witnesses across four 300-tick scenarios.
- All 1416 values from the existing empty-derived suite: 177 checkpoints with
  eight fields each.
- All 291 new zero-visible-certificate witnesses across three 48-tick scenarios,
  including a parcel-only World that later receives a real boundary deposit,
  wet/partial/erased/resumed states, a masked paused one-unit Water cell and
  a 65,535-unit Wave carrier.

The candidate lifecycle build also enables the **untimed**
`CYBERSAND_PERFORMANCE_DRY_WORLD_VERIFY` check. It inspects actual gathered
scratch mass when the certificate says dry. Every new witness independently
sums stored carriers and Water population and compares them with the ledger.
No verifier is added to the performance executables.

| Profile | Job | Artifact | ZIP SHA-256 |
|---|---|---|---|
| Native | [142363019219](https://github.com/techrote/cybersand/actions/runs/46565428539/job/142363019219) | 15448956209 | `47aeaa5f5ec31a26b6d3c01716d1380a9c948b9d3e5d71bf4cdea1813f2a6de8` |
| Compatibility WASM | [142363018924](https://github.com/techrote/cybersand/actions/runs/46565428539/job/142363018924) | 15447758071 | `18dec70487ab785d5666f360741aa4002a521d8194357c606456905d7c3410bd` |
| Pthread WASM | [142363019171](https://github.com/techrote/cybersand/actions/runs/46565428539/job/142363019171) | 15447319885 | `b0da036547dbca0ce93cde64220a82c0eab8f227c9b86a2429d813be00225a13` |

[dry-world-interleaved-results.json](dry-world-interleaved-results.json)
preserves all compact reducer summaries and official comparison rows printed
by the completed jobs, compiler commands, binary hashes and gate reports.
The original artifacts retain complete campaigns, case order, raw timing,
stdout/stderr, lifecycle payloads and their source hashes. This report uses
those source-bound hosted gate reports; it does not invent unseen per-case
values from medians.

Subagent B independently reviewed the gather/head/scatter path, Wave writes,
barriers and reductions, boundary deposit ordering, ledger transitions and
authoritative scan. No new predicate or ledger race defect was found under the
existing exclusive-owner, valid-ledger and conservative-Wave contracts. This is
mission-team technical review, not external review or owner approval.

The new wet/paused/erased scenario requires flux at an earlier wet point and a
later zero-visible state. It does **not** require nonzero retained flux and zero
visible Water in the same witness. That stronger simultaneous condition is not
claimed. The earlier empty-derived suite and the retained-face source argument
remain separate evidence.

## Interleaved results, including regressions

The time statistic is the median of each receipt's measured-tick p50. The
throughput statistic is the median of complete measurement-window native
ticks per wall second. Positive time change means slower; positive throughput
change means faster. These are native/Node core measurements, not rendered FPS
or actual browser game progression.

| Profile | Fixture | Workers | Control ms | Candidate ms | Tick-time change | Native-throughput change |
|---|---|---:|---:|---:|---:|---:|
| native | current-mixed1024 | 1 | 14.904 | 14.679 | -1.51% | +1.44% |
| native | current-mixed1024 | 4 | 7.422 | 7.380 | -0.56% | +0.54% |
| native | dense2048 | 1 | 248.992 | 256.214 | +2.90% | -2.69% |
| native | dense2048 | 4 | 121.780 | 123.905 | +1.75% | -1.70% |
| native | near-empty512 | 1 | 1.157 | 0.988 | -14.60% | +15.34% |
| native | near-empty512 | 4 | 1.020 | 0.935 | -8.32% | +11.02% |
| native | wave512 | 1 | 7.454 | 7.598 | +1.94% | -1.98% |
| native | wave512 | 4 | 4.390 | 4.412 | +0.49% | -0.38% |
| compat | current-mixed1024 | 1 | 16.279 | 18.076 | +11.04% | -9.20% |
| compat | dense2048 | 1 | 345.714 | 349.645 | +1.14% | -1.54% |
| compat | near-empty512 | 1 | 1.764 | 1.602 | -9.18% | +9.87% |
| compat | wave512 | 1 | 10.398 | 10.674 | +2.65% | -3.11% |
| threaded | current-mixed1024 | 1 | 9.933 | 9.912 | -0.21% | +0.19% |
| threaded | current-mixed1024 | 4 | 5.224 | 5.251 | +0.52% | -1.07% |
| threaded | dense2048 | 1 | 234.672 | 234.956 | +0.12% | -0.10% |
| threaded | dense2048 | 4 | 119.680 | 119.212 | -0.39% | +0.51% |
| threaded | near-empty512 | 1 | 1.092 | 0.980 | -10.29% | +10.92% |
| threaded | near-empty512 | 4 | 1.061 | 1.000 | -5.74% | +7.36% |
| threaded | wave512 | 1 | 6.875 | 6.946 | +1.04% | -0.94% |
| threaded | wave512 | 4 | 4.108 | 4.116 | +0.22% | -0.25% |

Near-empty improves in all five runtime/worker cases: about 14.6%/8.3% in native,
9.2% in compatibility, and 10.3%/5.7% in pthreads. The candidate therefore improved this bounded zero-Water workload in
these runs.

That gain does not make it a universal win. Native dense2048 is 2.90%/1.75%
slower, and native Wave512 is 1.94%/0.49% slower at one/four workers.
Threaded wet-workload changes are smaller but are retained without being rounded
into a blanket pass. Compatibility Wave is 2.65% slower and dense is 1.14% slower.

Current1024 does not execute this Wave path, yet its compatibility tick-time
summary is 11.04% slower, with 9.20% less measured semantic throughput. This is a
nonspecific control shift: host variability or binary/code-layout effects remain
possible, and the result cannot be attributed to skipped Wave arithmetic.
Native and threaded Current controls also remain in the table. ABBA balances
order; it does not isolate every source of variance.

The complete one-repeat corpus remains in the JSON, including active-front,
representative1024, masked, resting and sparse results. None is omitted because
it is less favorable. Dense2048 has only 16 measured ticks per process, so its
p99/max estimates have limited tail coverage.

## Default-off behavior and disposition

The ordinary-control WASM payloads at 229e9ef are byte-for-byte identical to
their counterparts at 7aa12f43:

- Compatibility: `efb245f781c6c55cbeb6cd13bd0a2a529b4f302feec8f9bd06a32477cfac4644`.
- Pthreads: `6e835651865cf7c1fbbd5a6729e483db8886af25593ef179a2e362ce7ebb064b`.

The complete ordinary C++ translation unit also passed the earlier exact
preprocessing comparison recorded with the source proof. Neither candidate
macro is enabled by product build defaults. No simulation law, persistence
representation, authoritative state or worker ownership changes are promoted.

Retain the apparatus, proof, successful bounded state witnesses, near-empty
improvements and wet/control regressions. Keep both candidate families off.
Differences between the original per-column, short-circuit and global-certificate
runs are not a controlled three-way comparison: hosts and experiment designs
changed. No next optimisation variant is implied.

## Concrete actor follow-up target

The actual 7aa browser actor fixtures observed by the scheduling lane retain
healthy enabled WaveFlow with two substeps and zero stored Water, in a 512 world
with material 58 walls. This includes the naturally sleeping eight-body windows.
Those worlds satisfy the new certificate condition and are a relevant future
candidate for a matched-host application A/B.

**No actor/browser workload has been measured with this source variant.**
The standalone near-empty gain is not an actor or app speedup claim. A later
integration-owner test should hold host, browser, source, actor fixture, viewport
and presentation settings fixed and compare ordinary versus candidate builds
in balanced order. It should preserve the actual Water ledger/policy witness,
native tick and World-stage timing, Rapier steps/time, callback cadence,
presentation/GPU cost and event latency. Wet Wave and Current controls are
required to keep the tradeoff visible.

That test belongs to WEB-RENAISSANCE-002's candidate/evaluator process. The
laboratory provides a source-bound optional experiment and a clear test target.
These hosted results remain distinct from owner Windows/Firefox/TITAN RTX
measurements.
