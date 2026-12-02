---
title: Native structural geometry and lifecycle protocol
status: Current
document-kind: reference
scope: Frozen-source Registry experiments, storage phase timing and reference mechanical invariants
canonical-for: [rr002-native-structural-protocol]
last-reviewed: 2026-11-30
related-documents: [README.md, physics-protocol.md, outage-and-evidence.md]
---

# Native geometry and lifecycle experiments

## What executes

The geometry and lifecycle instruments compile the exact frozen public `object_shard.cpp` with its four required headers. Registry material state, geometry, capacity checks, staging, commit, clock transfer, retirement and reset execute that source. Godot, Rapier, native World, chemical evolution and the live coordinator are absent. Physics reservation/installation acknowledgements are synthetic storage-phase transitions and are never described as real backend receipts.

The optional geometry phase variant adds clocks to a separate generated copy. It records the exact original and instrumented source hashes and retains both in a source capsule. No production source or accepted library is changed. Compiler, flags, host, affinity, masks, edits, repetitions and raw outcomes accompany every run.

## Geometry corpus and comparability

Fourteen deterministic fixtures include a solid, larger bounding boxes containing the same solid, a frame, horizontal/vertical combs, a perforated plate, staircase, separated islands, checkerboard capacity refusal, a prospective larger shape allowance, seeded corrosion and the naturally 512-shape connected perforated plate used by the physics instrument. A second edit of that plate removes 32 central cells: it can distinguish final-cover capacity from a temporarily larger intermediate cover in sequential edits. Such cases do not perform equivalent work and cannot support a batch/sequential speedup ratio.

The accepted-size cases use fixed `max_area=16,384`, `max_total_area=65,536`,16 storage slots and512 shapes. Keeping the shared scratch limit fixed distinguishes per-shard bounding-box storage from changes in registry configuration. The `256 × 256` retained box and4,096-shape checkerboard are explicitly prospective storage variants outside attached M4 bounds. Their costs are not capacities demonstrated for the current application.

Each trial measures preparation/population, initial geometry publication,256 clean rebuild no-ops, a same-role structural material change, one local batch, and the equivalent sequence of acknowledged single-cell edits when all edits fit. One repetition is warm-up. An independent coverage raster rejects overlaps, holes filled by a candidate or omitted structural pixels. Long-double unit-cell moments check mass, COM and inertia against native geometry. Failed batch capacity must preserve payload digest, revision and exact source coverage.

The source `StructuralEditTiming.geometry_ns` includes the exact post-edit cover preflight and the later coherent geometry rebuild; `mutation_ns` times the cell writes. The instrumentation separates rebuild-cover work, connectivity, mass/inertia, digests, publication and the batch's preflight cover. The reused preflight cover means the rebuild-cover stage is nearly empty for a batch. Comparing only that stage to initial decomposition would be misleading.

Source-reported storage counters are recorded separately for the shard and whole registry. They are not a global allocation profiler, a process resident-memory measurement or a leak detector. The sanitizer lane explicitly disables leak detection on this hosted environment and provides address/undefined-behavior coverage only.

## Lifecycle corpus

One native parent contains64 disconnected2×2 structural islands, four Sand cargo cells and four Smoke product cells. It represents a post-separation compound before the live coordinator has physically admitted every fragment. Its initial pose and rigid velocity field are prescribed solely for a reference calculation.

The actual Registry stages the next-largest island, verifies cancellation before transfer, reserves a synthetic physical slot, commits exact material and clocks, acknowledges the new geometry and activates the child. The parent retains its original local origin and bounding box. Cases compare32×32 and128×128 parent storage with the same occupied structure,16 attached-size slots, and a prospective64-slot storage configuration.

At16-slot capacity, a stop control verifies unchanged source inventory and active parent phase. A recovery control deliberately erases an existing child, retires its empty storage and admits another fragment. Deleted material is explicitly accounted as authored deletion; this is not automatic fragment disposal or conservation of erased mass. A64-slot case can separate all64 islands without deletion. Repeated whole-session resets verify exact disposed role counts, invalidated old handles and retained-storage behavior.

## Mechanical reference oracle

The lifecycle probe mirrors the public coordinator's child-origin and COM-velocity formulas. It compares aggregate body mass, linear momentum, angular momentum about the world origin and kinetic energy against independent original-cell sums. Each massive cell includes intrinsic square inertia1/6; products have zero rigid mass. The resulting closure witness validates the representation algebra and actual Registry mass partition, not executed coordinator/Rapier trajectories.

The reference includes authored deletion by recomputing the surviving original-cell domain. A pure split should preserve its rigid velocity field and aggregate moments; deletion may change total momentum and energy because matter has been removed. Floating arithmetic tolerances are numerical oracle checks, not newly asserted gameplay-quality thresholds.

## Useful negative conclusions

A capacity refusal need not lose material, yet still has a mechanical consequence: disconnected pieces stay in one rigid body under the live coordinator's documented deferral policy. A shrinking occupancy need not shrink retained parent bounds, so body count and occupied-cell count alone cannot predict native work. A faster packing heuristic need not reduce mutation history or contact cost. These are distinct hypotheses with distinct observation layers; the instruments keep them separate.
