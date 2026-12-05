---
title: Strata Worldgen Renaissance 004 candidate
status: Planned
document-kind: guide
scope: Experimental branch source and outstanding qualification for seeded layered environments; not accepted production behavior
canonical-for: [strata-worldgen-004-candidate]
last-reviewed: 2026-12-05
related-documents: [../systems/strata-environments.md, ../systems/strata-workbench.md, ../systems/strata-optics.md, ramcache-strata-integration.md]
---

# Strata Worldgen Renaissance 004 — experimental candidate

Disposition: **Draft / HOLD**. Base: `05e8049054bc3b7ef8c87a809ffd1c57fcba972e`. Accepted #785 and GEN-007 are the foundation, not evidence of qualification of this successor.

## Implemented

Ten large procedural four-plane environments and an eleventh bounded native GEN-007 district appear in ordinary Workbench → Strata Theatre → Scenes. The existing scene load replaces the authored start only after ordinary admission. Save any current work first. A seed control is exposed only for the new recipes; the default seed is restored when a recipe is selected. The recipe seed is reproducible, not a promise of evolving simulation determinism. The proposed ordinary save name includes the seed; if you rename it, retain the seed separately for regeneration. Saved scenes retain the existing authored-material document, not a new procedural persistence format.

The generator produces ordered native material-ID rectangles, not textures. Play ground, platforms, foundations, Water and Lava are explicit; decorative planes remain static. The GEN-007 quarter compiles the existing two-style native project and reads four complete C++ generator chunks, converts nonempty cells to coalesced material rectangles, and uses only the rear architecture plane. No fallback pretends to be GEN-007 if native configuration or chunk generation fails. These are new compositional families, not new native sampler algorithms. Existing five-style presets and part/preview/Undo/Redo contracts are unchanged.

All scenes stay within the admitted 512–2048 extent, 32768 rectangle/plane and 16 Mi-cell ordered write bounds. The accepted source validator owns validation, hash, bounds and material admission. Spawn envelopes are checked in the new regression; no vehicle traversal, structural load rating or physical acceptance is asserted. Water and Lava are initial simulation state and their evolved containment is not qualified by geometry alone.

Classic remains the default. Diorama / Rear architecture / optical depth 1.3 is still available through the existing optics UI. No changes to native publication, renderer, persistence format or persistent-area host boundary. The historical optional optics performance waiver is not extended.

## Evidence and outstanding gates

The new test `godot/tests/test_strata_worldgen.gd` exercises deterministic proposals, alternate seeds, strict validation, four planes, Classic, spawn envelopes and native C++ generation through the existing binding; it prints timings, write counts and hashes. A new graphical harness `godot/tools/qualify_workbench_strata4.gd` exercises actual Workbench admission, native graphical brush/Undo/Redo, reviewed import, Classic and Diorama 1.3, authored save, independent process reopen and complete native readback; it records the existing static mode costs and request-to-post-admission-frame time. `tools/ci/qualify_strata_worldgen.py` uses the established process-tree resource sampler. Execution, matched baseline performance, complete visual review and portable Windows packaging remain required before any promotion. Do not treat this source-only publication or previous owner acceptance as a current execution receipt.

A local run with a source-matched native runtime:
```sh
godot --headless --path godot --script res://tests/test_strata_worldgen.gd
```
