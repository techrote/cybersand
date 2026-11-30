---
title: Material Renaissance 002 authored gallery cost characterization
status: Current
document-kind: evidence
scope: Advisory distributions and observed worker topology for six authored native gallery compositions
canonical-for: [material-renaissance-002-gallery-costs]
last-reviewed: 2026-11-30
related-documents: [owner-evaluation.md, artistic-lab.md, living-lab.md, catalogue-closure.md, performance-closure.md]
---

# Material Renaissance 002 — authored gallery cost characterization

## Result and limits

All six authored gallery scenes were measured in 36 independent native processes: three repetitions at one and four requested workers. All 12 scene/phase state comparisons agree across worker counts, and all repeats agree. The measured early and later intervals cover **18,432 semantic ticks**, with **82,944 ticks advanced** including the maturation intervals. No source or executable drift was detected.

These are advisory Linux costs for the current gallery. They do not change the registered ≥95% gate, clear the predecessor's failure, demonstrate statistical significance, or predict Windows frame rate. Godot, rendering, actors and interactive edits are outside the timed probe. The principal's separate headless and graphical application runs were active on the shared host; other lanes held builds and simulation workloads. CPU exclusivity is not claimed.

## Apparatus

The probe loads the exact rectangle edits from the six `godot/data/material_renaissance002/` JSON recipes, preserves their order, and paints them through native World authority in a finite 512×512 region. It does not use a staged approximation or a new simulation engine. Native defaults remain in effect except for the requested worker count; the existing parallel dispatch threshold is **8**.

Each process times ticks 1–256, advances untimed through tick 2,048, and times ticks 2,049–2,304. Setup, state hashing and source validation occur outside timing. The late interval is labelled `after_2048` rather than presumed dormant. All per-tick intervals, all process outputs, material counts, visited/moved cells, active-block counts and observed-worker histograms are retained.

The plan, recipe hashes, source manifest, binary hash and alternating worker order were written before the first process. The campaign ran from **2026-11-30 23:13:58 UTC to 23:16:10 UTC**, pinned to verified available CPUs 5–8. The compiler was GCC 14.2.0 with `-std=c++20 -pthread -O2`. Each table cell is the median of three complete 256-tick interval means; no sample or slow tick was removed.

## Cost of the complete compositions

| Authored scene | Early mean, 1 worker (ms/tick) | Early mean, 4 requested (ms/tick) | After 2,048, 1 worker (ms/tick) | After 2,048, 4 requested (ms/tick) |
|---|---:|---:|---:|---:|
| Crystal Garden | 5.999059 | 2.974282 | 2.692787 | 1.722131 |
| Capillary Orchard | 2.528832 | 2.460572 | 2.704089 | 2.552248 |
| Foam Foundry | 2.700948 | 1.873788 | 1.835096 | 1.534178 |
| Boundary Atelier | 0.571983 | 0.417806 | 0.000978 | 0.000908 |
| Remembering Arbor | 0.675693 | 0.653886 | 0.000944 | 0.000861 |
| Nutrient Conservatory | 0.360760 | 0.374347 | 0.000803 | 0.000941 |

These figures cover every material in each composition. They do not isolate the marginal cost of one new kernel. Crystal Garden retains a large finite liquid bath, Capillary Orchard includes Oil and fire interactions, and Foam Foundry continues to contain other active materials after its Reactive Foam has cured.

## Actual participation and dormancy

| Authored scene | Maximum observed pool workers, early / late with 4 requested | Cells visited in one late 256-tick interval | Late zero-visit ticks | What remains at tick 2,304 |
|---|---:|---:|---:|---|
| Crystal Garden | 4 / 4 | 2,660,659 | 0/256 | 32,696 Crystal Solution cells; converted Quartz and the unseeded control coexist |
| Capillary Orchard | 4 / 1 | 3,284,741 | 0/256 | 5,472 Wick Fibre cells with the authored Oil/fire composition still active |
| Foam Foundry | 4 / 1 | 2,006,784 | 0/256 | No Reactive Foam remains; cured products and other scene materials persist |
| Boundary Atelier | 4 / 0 | 0 | 256/256 | 8 Edge Weavers, 98 Memory Mesh and 35 Nutrient Vein cells |
| Remembering Arbor | 4 / 0 | 0 | 256/256 | 1,327 Memory Mesh cells retaining the drawn network |
| Nutrient Conservatory | 4 / 0 | 0 | 256/256 | 312 Nutrient Vein cells retaining the resource conduits |

Visited/moved counts and final tuples are identical across all repeats and both requested-worker counts. The late Capillary and Foam scenes observe only one pool worker despite requesting four; their topology therefore differs from Crystal Garden, which still observes four. A requested count alone does not establish parallel execution.

All three living compositions reach genuine material dormancy in the later interval: zero visited cells, zero moved cells and no observed material workers in every one of 256 measured ticks, while their built matter remains. Their roughly 0.8–1.0 microsecond interval means include native maintenance, including the periodic epoch clear. They are not application frame times. The three artistic scenes remain active, so their later values must not be presented as rest costs.

## Evidence and reproduction

The checked-in compact evidence is `evidence/gallery-cost-registration.json`, `evidence/gallery-cost-summary.json` and `evidence/gallery-cost-execution-context.json`. The summary retains all 24 group distributions and all 12 worker-state comparisons. The complete raw `runs.jsonl`, converted rectangle inputs, exact probe binary and capture files belong in the mission's external evidence bundle; their hashes are retained in the registration and summary.

Compile `tools/material_renaissance_002/gallery_cost_probe.cpp` with `native/src/world.cpp`, `native/src/material_rules.cpp`, `native/src/scheduler_geometry.cpp` and `native/src/settled_world_discovery.cpp`, using the native include directory and the options above. Run `tools/material_renaissance_002/gallery_cost.py --binary <probe> --output <new-directory> --cpus <four-available-CPUs>`. The tool refuses an existing output directory, registers its plan before timing, retains every completed raw process, and refuses incomplete or semantically inconsistent summaries.

The most useful production observation is that bounded construction, remembered signal paths and depleted nutrient transport retain their visible result while returning to native dormancy. The largest active gallery cost belongs to the intentionally dense crystal bath. The next performance work should use scenes large enough to expose actual participating workers and preserve the distinction between active-state cost and dormant maintenance.
