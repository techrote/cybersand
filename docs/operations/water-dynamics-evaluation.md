---
title: Water Dynamics 006 portable evaluator
status: Planned
document-kind: guide
scope: Draft Windows Water Lab evaluation, profile comparisons and physical acceptance boundaries
canonical-for: []
last-reviewed: 2026-12-05
related-documents: [workbench-water-lab.md, ../audits/water-dynamics-006/campaign-47511385100.md]
---

# Water Dynamics 006 — owner evaluation

**Draft/HOLD; no production promotion.** Extract the source-matched Windows candidate ZIP into a new directory. Use Open Workbench.cmd (the existing verified portable launcher). This is the ordinary Workbench with the Water Lab; not a new simulation authority or an exported production release.

Open Water Lab → Solvers & scenes, select a Water profile and press Stage Water profile. Choose one of the eleven additional scenes and press Load / reset scene. Save your authored work first. Confirm Applied/native status, then run. Compare with the same scene and worker count; for PF use the same gas setting. The native campaign used gas off, four workers and ordinary scheduling geometry. Other Water parameters remain inspectable.

Suggested comparisons:
- Compact waterfall lip: Gameplay Wave, Balanced Lip, Fast Lip, PF inertia 8 and high-inertia 16.
- Waterfall gorge: compare sheet, splash and pool response; do not judge only throughput.
- Canal system: Gameplay Wave and Balanced Lip are cheaper than PF inertia under dense active load; watch settlement and responsive camera/edit controls.
- Floating Oil and floodplain: watch the interactions; PF bulk does not implement the same Water per-cell reaction/mixing kernel as standard PF. No parity claim.

Record solver readback, native tick times, worker count, approximate subjective feel, any refusal, frozen frame or error. Preserve exact initial scene and note any edits. Repeat on the owner's actual GPU and CPU. Hosted graphical runs are not physical owner acceptance.

No new default. No Salva integration. Do not publish or merge based solely on the short native comparison.

## Claude fidelity correction (001C)

The dedicated owner evaluator explicitly passes `--workbench --claude-fast-lip` to restore #922's original startup. Plain `--workbench` retains accepted main's PF reference. Fast Lip's direct button and gallery entry share Claude's original gameplay-bundle, override, then Wave-enable sequence. The original #922 reference, full native readback and matched original `water-silly-adv2-canvas` must be tested independently. The prior owner rejection is not superseded by compilation or successful regression tests. No native-law changes or new parameter values.
