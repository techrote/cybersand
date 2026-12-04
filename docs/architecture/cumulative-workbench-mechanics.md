---
title: Cumulative ordinary Workbench mechanics
status: Current
document-kind: contract
scope: Experimental same-World coherent-material mode in ordinary Workbench; Draft/HOLD and source-specific qualification
canonical-for: [cumulative-workbench-mechanics]
last-reviewed: 2026-12-04
related-documents: [mechanical-consumers.md, workbench-mechanical-material.md, ../operations/cumulative-mechanical-owner-evaluation.md]
---

# Cumulative ordinary Workbench mechanics

The experimental Structures control belongs to ordinary `main.tscn` and
`shared_workbench.gd`. It uses the installed native World, existing paint history,
palette, camera, render publication and restart controls. Opening the panel
creates no simulation World and changes no production default. Qualification
belongs to the exact cumulative candidate, not to its independently tested donors.

## Ownership and admission

`workbench_mechanical_controller.gd` obtains the existing worker's exclusive
main-thread lease at an acknowledged paused boundary. The worker joins its Thread
before returning that same `CyberNativeCellWorld`. Its native pool remains World
owned. Logical edit mailboxes remain available; the previous worker loop cannot
execute concurrently. One material component owns the selected isolated Rapier
space and creates no second native World. Main stops stepping and publishing the
previous physical owner while this lease is active.

The route admits actor-free canvases with each side between 64 and 1024 cells,
at most 1,048,576 cells, within original population/geometry limits. Ordinary
Setup-v2 starts begin at 512 per side. Active actors, Persistent Areas, pending
edits/capture, layered Strata documents and larger canvases refuse explicitly.

The native coordinator requires a completed native tick. At tick zero, Enable
requests exactly one ordinary single step, reports preparation in the status,
then waits for its existing completion receipt before handing over the World.
No hidden warm-up loop or direct native tick is performed inside admission.

## Time, authoring and presentation

One completed interval advances native semantic time by 1/60 second exactly once.
Mechanical segments subdivide that interval; the panel exposes 1, 2, 4, 8 and 16.
Ordinary Play/Pause and Step use the same owner. Held or partially committed
turns pause and require explicit replacement, rather than uncommitted retry.

Ordinary PAINT queues retain their owner/receipt contracts. The joined worker's
main-thread pump services edits without advancing time. Native mutations use the
material coordinator and its quantity ledger. Changed geometry is synchronized
before the next solver turn. Unsupported ownership replacements refuse.

The material overlay draws detached pixels and completed poses in `world_view`,
using Main's content rectangle and camera. Texture caches follow native identity
and material revision. It contains no simulation write path. Native background
materials keep the ordinary publication pipeline. Inspection, split, impulse,
ignition and supported return enter the component's admitted boundary.

## Persistence and replacement

Save start retains authored Setup-v2/generated/flattened-start semantics and
explicitly excludes evolved chemistry, moving inventory and mechanical state.
Saved starts reopen with Structures off. Current native-material capture and
Flatten refuse; mechanical plausibility is not represented as semantic replay.

End mechanics provides a restore confirmation. Restore, new canvas and load
replace the entire scene/native owner. Mechanical retirement precedes native
lease release and fresh worker startup. Restart carries accepted Water options
and authored generated/material baselines without serializing live inventory.
Native worker changes require a new start. The 16-body cap, 512 rectangles per body,
material aggregate budget and global 32,768 terrain rectangle bound are unchanged.

## Scope and qualification

Six ordinary recipes cover Acid timber, Lava/Water, granular obstruction, living
landscape edges, free authoring and a 1024-square mixed world. Living species
remain native; proximity to timber does not admit rigid botanical conversion.

`test_cumulative_mechanical_workbench.gd` executes real Main, native PAINT,
segmented stepping, splitting, capture refusal, authored Save, pause, replacement
and menu retirement. Graphical mode retains framebuffer captures. Source-specific
receipts distinguish that execution from independent component/worker suites,
physical Windows acceptance, retained CCD/throughput/maturity failures and full
vehicle or native-material reconstruction obligations.
