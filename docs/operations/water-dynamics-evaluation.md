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

## Cumulative 010A historical comparison

Use the cumulative evaluator's Claude Fast Lip entry (the ordinary Workbench
with `--workbench --claude-fast-lip`) for the original #922 launch bundle. The
normal Workbench entry keeps PF bulk, pour 8 and inertia. Both entries use the
same cumulative product and retain the Water Lab, detailed numeric settings,
performance instrumentation and available mechanical/vehicle environments.

Within Water Lab, **Gameplay Wave**, **Wave Fast Lip · reference**, **Wave
balanced lip · exploratory**, **Raw Wave · reference (spill off)** and the PF
profiles remain independently selectable. Stage, Apply, and confirm actual
native readback. The Fast Lip button and profile 6 now follow the original
Claude staging order, including switching back from PF. Compare the same
authored start, six workers and fixed tick count after each reset; record
wall-clock time separately. Do not compare an evolved canvas against a fresh
one or treat a safely refused overfilled Wave-to-PF conversion as a reset.

The exact original owner `water-silly-adv2-canvas.txt` recipe is retained under
`native/bench/data/pf_renaissance/` with SHA-256
`10124fe9a7fac8e483554e2b7d1afc35e0466a10d121ca0014c08948a723f276`.
Its 1,530 original stamps provide the named Workbench comparison start.
The original owner angled and shallow-angle map saves have not been recovered.
Synthetic incline fixtures must retain that label. The owner rejection of the
earlier #977 evaluator remains in force; neither this integration correction
nor a passing automated comparison substitutes for renewed physical acceptance.
