# NATIVE-CREATIVE-AUTHORING-003 — experimental Draft/HOLD

Base: main `05e8049054bc3b7ef8c87a809ffd1c57fcba972e`. Donor lineage: #690, #699, #703, #711. No donor branch merged.

## Implemented
- Versioned `paint_authoring_slice_v1` handles bounded rectangle capture, complete-operation preflight and per-cell exact apply via original radius-zero native emission. Each call returns exact processed prefix, stored IDs, revision and terminal reason. No raw grid writes or revision coalescing.
- `CYBERSAND_PAINT_NATIVE_SLICES=1` selects native slice ABI; missing ABI refuses, unset preserves scalar executor and original receipt.
- `CYBERSAND_PAINT_NATIVE_BURST=1` (only with native slices) enables up to four unchanged 4,096-cell steps within a soft 6 ms worker-cycle budget. Entire existing pause/generation/revision/tick/authoring/settings/permission/World-transition context is refreshed between slices. Exact source and lifecycle checks remain in the owner. Telemetry distinguishes actual application steps from capture or validation.
- **Taper Line** in the ordinary paused Workbench dropdown. Radius decreases along the directed canonical Bresenham centreline; use the same material choice, preview, history and bounded native transaction. Original Line and existing tools retain their selected indices.
- Existing authoring operation/capture limits (262,144 cells, 4,096 per slice), protected rectangles and history schema unchanged.

## Evidence
The historical physical baseline (not remeasured in this environment) is 3402.410 ms total 262,144-cell Fill (#699), including 1067.945 ms capture and 2135.142 ms validation/apply. The old burst pilot #703 had no measured edit improvement. No performance gain is claimed until the new campaign executes.
- Existing native and geometry tests extended with exact cross-slice duplicate refusal/full unchanged region, opt-in ABI witness, directed taper geometry and capacity tests.
- Branch-scoped source-built hosted Linux workflow: retained pinned Godot/Rapier, scalar and native-single mounted contract parity and geometry; ABC/CBA repeated for three Fill sizes, four independent trials per arm. Rendered pixel-change witness plus complete independent native material readback and p95/p99/max frame gaps. Source/dll identity, raw logs and failure frames retained. Summary reports advisory 25% and pacing thresholds separately; a negative result is retained.
- Maximum application steps per actual worker turn recorded. #712 injected same-cycle Stop/settings/World-transition fences remain **NOT_RUN**; observed multiple steps alone cannot close the issue.

## Remaining
Native source build, actual Godot execution, hosted Windows, physical owner GPU A/B, portable evaluator, independent review, broader procedural brush/stamp/transform/terrain gallery. No merge, Ready promotion, production default change, protection relaxation, or LFS publication authorized.
