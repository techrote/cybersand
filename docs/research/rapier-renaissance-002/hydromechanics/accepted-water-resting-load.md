---
title: Accepted-main Water resting load and explicit body waking
status: Current
document-kind: reference
canonical-for: [rr002-accepted-water-resting-load]
scope: Independent source derivation and reduction of one principal-investigator application record; component attribution remains conditional
last-reviewed: 2026-11-30
related-documents: [README.md, source-models.md, cross-review-computational.md, quality-and-owner-procedures.md]
---

# Resting Water contact can keep a body awake

At accepted main `2e8d81dd9510657e537e52a6e9e493e9576bf89c`, the principal investigator's ongoing ordinary-application impacts run records four stationary reference barrels that remain awake. At retained step 41,340, each accepted sample has age zero, impulse `(0,+1.91999995708466)`, zero torque and zero positional correction. The bodies rest at y≈431.001129 with negligible velocities. This lane independently preserved that exact journal line and reduced it against the accepted source. It did not run a new application process or claim that the still-running longevity experiment had completed. [Retained record and reduction](evidence/accepted-water-load-02/accepted-water-load-review.json)

## Source-derived mechanism

The [barrel definition](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/physical_actor_catalog.gd) is an 8×14 rectangle. The [impacts basin](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/workbench_water_comparison_scenes.gd) has its hard floor starting at y=438. The recorded barrel bottom is therefore at that floor, while the top is well below the Water surface.

Two accepted-native terms can supply the persistent downward load:

| Term | Source rule | Conditional top-face contribution |
|---|---|---:|
| Boundary adjacency | `accumulate_boundary_pressure` applies 0.19 times material density/1000 and the declared Water push scale, directed from each movable adjacent cell toward the body | Eight full Water cells above the hull: +1.52 y |
| Wave contact | The Wave column pass explicitly offers downward contact when Water rests above a transient body. Ordinary gameplay uses two Wave substeps; the bridge contact gain is 0.025 and Water descriptor density is 1000 | Eight full top cells × two passes: +0.40 y |

The combined prediction is `8 × (0.19 + 2 × 0.025) = 1.92`. Its binary32 value is `1.9199999570846558`, matching all four recorded totals after JSON decimal formatting. Full symmetric wet side loading cancels; a hard floor is excluded from the native movable-material boundary term. [Adapter source](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/native_extension/cyber_native_cell_world.cpp) · [Wave contact source](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/native/src/world_wave.inc) · [Workbench accumulation](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/native_extension/workbench_granular_coupling.inc)

This is a **conditional source explanation matching the observed total**, not an instrumented component decomposition. The journal does not contain the complete immediate Water-face census or separate displacement/boundary/pixel/spray components. The source diagnostic `diagnostic_body_metrics` can expose boundary and pixel contributions in a suitably isolated follow-up. That observation would distinguish the expected +1.52/+0.40 split from another combination yielding the same total.

This accepted model is not the supplementary donor's opt-in displaced-volume buoyancy. The legacy terms are local adjacency/contact impulses; no Archimedean support requirement can be inferred from them. The reported `native_unresolved` count also needs its own material/overlap diagnosis and must not be renamed as a count of missed Rapier contacts.

## Sleeping and quality interpretation

The accepted [Workbench bridge](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/workbench_physics_bridge.gd) applies a nonzero impulse and explicitly sets `BODY_STATE_SLEEPING` to false whenever correction, impulse or torque is nonzero. A persistent nonzero accepted Water load therefore supplies an application-level reason for repeated wake calls even after floor contacts reduce motion to negligible levels.

This observation does not demonstrate a Rapier sleeping defect. It also does not establish that the load is mechanically desirable or that suppressing wake calls is safe. A sleeping policy must distinguish an unchanged supported load from a changed Water boundary, new impact, changed topology or actuator request. Ignoring impulses merely to obtain a sleeping body could change later response or violate the accepted coupling contract.

The useful backend requirement is to expose consistent sleep state and allow a declared application activation policy. The application requirement is to record why a wet body was awakened and whether the triggering load or boundary state changed. Native activity, active-body count and visible motion are separate workload dimensions.

## Reproducibility and limitations

The [reducer](../../../../tools/rapier_renaissance_002/hydromechanics/review_accepted_water_load.py) retains the original JSONL line and source digests. The corrected reduction passes twelve checks, including all four accepted, age-zero impulses and reported awake states. Its first attempt used literal double equality against Godot's shortened decimal text and failed four comparisons despite a difference below 5×10⁻¹⁵. That [failed reduction](evidence/accepted-water-load-01/accepted-water-load-review.json) is retained; the corrected comparison requires equal reconstructed binary32 values and decimal error below 10⁻¹².

```sh
python3 tools/rapier_renaissance_002/hydromechanics/review_accepted_water_load.py \
  --journal docs/research/rapier-renaissance-002/hydromechanics/evidence/accepted-water-load-02/original-journal-line.jsonl \
  --step 41340 --output /absolute/path/to/new-accepted-load-review
```

This selected record is evidence about one settled state of one source-pinned application workload. It does not replace the principal investigator's eventual whole-run analysis, demonstrate the frequency of the same condition in all scenes, or quantify the performance benefit of a different activation policy.

## Prospective accepted-native component control

The [prepared diagnostic](../../../../tools/rapier_renaissance_002/hydromechanics/accepted_water_load_probe.gd) uses public `diagnostic_reset`, `diagnostic_fill_rect`, `prepare_workbench_coupling`, `simulation_tick` and `diagnostic_body_metrics` on a newly created private World. It does not borrow an application World, touch a live owner or load Rapier. The [runner](../../../../tools/rapier_renaissance_002/hydromechanics/run_accepted_native.py) admits only the recorded accepted Linux native SHA-256 `c35f1b936b1bb68a3a386cf7b2f2bb1be71e00e5402908935805a54fdbc62c4d`, verifies all 123 accepted-manifest source inputs and retains the original binary provenance.

The pre-execution protocol prescribes the 8×14 barrel at `(108,431)` against a hard floor at y=438, full Water above and beside it, and zero mechanical velocity. It records preparation-time and post-tick diagnostic components for three native ticks. Six arms distinguish two versus one Wave substeps, cleared versus retained authoritative Water inside the body mask, and separate boundary/contact coefficient zero controls; a Current Water arm supplies a different-law comparison. These are explicit diagnostic configurations. In particular, the public diagnostic Wave default uses per-cell push while gameplay enables mass-weighted push; the two give the same push for full cells, which the local quantity census must verify. A three-tick fixed-pose diagnostic is not the application's settling trajectory.

The expected full-cell, two-substep decomposition is boundary `(0,+1.52)` plus pixel contact `(0,+0.40)`, with zero net displacement contribution and zero granular event/passive contribution. The one-substep control predicts pixel `+0.20`. Coefficient-zero arms test each contribution independently. These are predictions recorded before execution. Actual results, refusals or failed apparatus will be retained separately after the principal's shared runtime window opens.

```sh
python3 tools/rapier_renaissance_002/hydromechanics/run_accepted_native.py \
  --godot /absolute/path/to/recorded-Godot-linux \
  --library /absolute/path/to/accepted-native-linux.so \
  --output /absolute/path/to/new-accepted-water-components
```

This runner's strict Linux binary guard is intentional. A Windows port must bind its own accepted binary, source manifest and platform evidence; the Linux observation would not establish platform equivalence.
