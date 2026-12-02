---
title: Prospective Windows draw-region diagnosis
status: Approved design
document-kind: evidence
scope: Bounded source-bound investigation of retained Windows elapsed-wall spikes
last-reviewed: 2026-11-29
---

# Prospective Windows draw-region diagnosis

Registered before observing the probe. Epoch 7 application `d641c62184bc6bc06285b4282bcfbc40a826f32c`
retains all original results. In its Windows paused survey first enabled arm,
the observer region measured 2.58150 ms/callback, including 348,619 microseconds
across 23 draw submissions. The second arm measured 0.15488 ms/callback.
Windows active-publication p95/p99 also worsened substantially. These are
preserved negative observations, not excluded outliers or attribution to an OS.

This diagnostic does not change the registered mode budgets, publish a new
production mode, relax an acceptance check or change the native World engine.
Normal production execution leaves the probe disabled with no trace allocation.

## Fixed experiment

Run ten fresh graphical processes: `off`, `normal`, `instrumented`, `text_only`,
`graph_only`, then the reverse order. Each uses the existing paused blank 512²
native fixture, fixed two workers, existing pinned engine/renderer/window,
60-second warmup and a 30-second measured window. Every enabled arm must begin
and end with the real full 96-entry observation history. Off retains zero
observer work. All arms use the same test-owned static diagnostic disclosure
and bounded callback/post-draw timestamp apparatus.

The production presentation mode is Compact for every enabled arm. `normal`
uses the default draw path without subregion timers. `instrumented` preserves
all drawing and adds timers. `text_only` omits the three graph groups;
`graph_only` omits body text while retaining graphs and their axis labels.
Both ablations preserve the real observation, statistics, formatting and history
work. Their visual output and receipts explicitly say diagnostic only and not
acceptance. Unknown variants refuse. A screenshot cannot silently represent an
ablation as a production Compact evaluation.

## Timing and custody

The existing complete `_draw` elapsed-wall region and processing-plus-draw
accounting are retained. A preallocated 128-record ring separately records
panel drawing, fallback shape comparison/work, body text, and each graph's
background, geometry and label regions. Actual fallback/text/geometry call
counts distinguish a skipped region from a short one. Total draw time includes
probe bookkeeping; subregions are disjoint within the full draw elapsed region.
The difference between normal and instrumented arms discloses probe cost.
No trace allocation, printing or disk write occurs inside a draw callback.

Test-side callback and `frame_post_draw` timestamps each use an 8,192-entry
ring; the latter is a Godot submission boundary, not GPU or monitor completion.
Exports disclose capacities, overwritten counts, retained endpoints and exact
measured-window coverage. Missing coverage, changed variant, uncommitted or
changed source, missing native progression/custody, original engine errors and
partial campaigns refuse verification. Original failed attempts are immutable;
there is no automatic retry. A new attempt needs an empty output directory.

The source-bound registration precedes every process. Engine/native digests,
executed input bytes, raw intervals, full-history witnesses, lifecycle receipts,
per-process RSS, original logs and screenshots are retained and checked after
execution. All ten arms are descriptive diagnosis only. No median target,
statistical equivalence or physical Windows/NVIDIA acceptance is inferred.

Wall timers can localize an elapsed delay but cannot determine whether a thread
executed, was preempted or waited on the rendering server. If needed, a later
explicit external Windows scheduler/thread CPU trace may distinguish those
possibilities. This probe makes no unsupported attribution and adds no native
application instrumentation.

Run `python tools/wb_ergonomics/draw_probe.py run --source CHECKOUT --godot PINNED_EXE --output NEW_DIRECTORY`.
Read-only replay is `python tools/wb_ergonomics/draw_probe.py verify DIRECTORY`.
