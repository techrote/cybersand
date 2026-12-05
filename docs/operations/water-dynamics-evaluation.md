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

Suggested comparisons (based on the [six sustained native groups](../audits/water-dynamics-006/sustained-decision-54f5c626.md)):
- Compact waterfall lip: Balanced Lip versus Gameplay Wave for lower-cost Wave drainage; Fast Lip for a stronger throw. PF inertia 8/16 for fast discharge; pour 12 is a benchmark-only intermediate point (set manually with the existing pour control if desired).
- Waterfall gorge: compare sheet, splash and pool response. Inertia 12 won the 600-tick ordinary gorge, while 16 won the magnified native-only gorge. Do not judge only throughput.
- Canal system: Gameplay Wave and Balanced Lip are much cheaper than PF inertia, but much slower to redistribute unequal levels. Watch settlement and responsive camera/edit controls.
- Reservoir: PF inertia 8 had the greatest sustained drawdown; higher pour did not improve the endpoint. Dense large reservoirs remain computationally expensive.
- Floating Oil and floodplain: watch interactions; PF bulk does not implement the same Water per-cell reaction/mixing kernel as standard PF. River quantity changes need material-specific accounting. No parity claim.

The frozen [Windows owner evaluator](https://github.com/techrote/cybersand/actions/runs/47527202385/artifacts/15935642434) is the already executed candidate at 54f5c626. Its inner ZIP SHA-256 is `180f905ef9ab407de0c4c964c0d8d4de588f47a0530b6aab742877603d195ce3`. Later experimental source is not included in that archive. Use a new extraction; the launcher preserves an isolated profile. No profile automatically changes the accepted launch configuration.

Record solver readback, native tick times, worker count, approximate subjective feel, any refusal, frozen frame or error. Preserve exact initial scene and note any edits. Repeat on the owner's actual GPU and CPU. Hosted graphical runs are not physical owner acceptance.

No new default. No Salva integration. Do not publish or merge based solely on the short native comparison.
