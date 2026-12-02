# Destruction and ObjectShard-shaped rigid-body workloads

**Research/Draft-HOLD.** `destruction.gd` owns neutral workload construction and
physical oracles. The shared runner owns measurement, source identity, deadlines,
resource accounting and envelope classification. No ObjectShard, scheduler,
native material, persistence or production bridge implementation is changed.

## Workload corpus

`cases()` is the executable case inventory. `REGISTRATION` freezes physical
bounds; a candidate failure is retained rather than answered by changing those
bounds. Counts refer to dynamic specimens unless stated otherwise. Static
terrain consumes additional admission slots, exposed as `static_overhead`.

| Case | Physical demand and rejection oracle |
|---|---|
| `destruction_tower_collapse` | A stack of up to 32 blocks per column stands on a real support. At step 30 the support is retired and the base is impulsed. The bottom must drop at least 40 pixels, contacts must occur, and body centres must not pass more than two pixels below the chamber floor. |
| `destruction_fragment_pile` | Deterministic seeded fragments fall and collide. Real reported contacts, complete body identity and floor containment are required. |
| `destruction_high_contact_pile` | A four-column walled well packs fragments into a tall contact graph. The run must actually report at least 1.5 contact points per requested body at its peak; a fast run with no contacts cannot qualify this workload. |
| `destruction_coherent_breakup` | Unit-mass pieces initially share connected compound carriers. At step 60 every carrier is retired and its pieces inherit exact world transforms, linear velocity and the tangential velocity from the parent angular velocity. Server readback checks mass, momentum, piece poses and obsolete-parent absence. |
| `destruction_settle_sleep_wake` | Independent floor-supported fragments settle naturally for 600 steps. At least 95% must sleep before the registered impulse, at least 95% must wake on the next completed step, and every body must travel at least one pixel by the fixed observation checkpoint. |
| `destruction_create_destroy_churn` | Every 12 steps the entire moving population is removed and recreated with new logical generation IDs. Old and new footprints overlap, so a leaked collider can produce forbidden ghost contacts. Exact generation retirement and live population are checked. |
| `destruction_body_demotion` | Actual body modes change from dynamic to static at step 120 and back at step 180. Static poses must remain within 0.0001 pixels. A later impulse must produce at least one pixel of real motion. This is a rigid-body mode workload, not native settled-cell reabsorption. |
| `destruction_capacity_recovery` | The scenario fills the **configured total laboratory capacity**, which may differ from the requested body count. It requires an explicit failed admission, removes one body, admits one replacement without resetting the World, observes its motion, then requires another failed admission. This tests the laboratory adapter contract, not ObjectShard production capacity. |
| `destruction_rapid_shape_replacement` | Moving zero-gravity bodies alternate between one rectangle and four rectangles covering the same region every six steps. Exact server shape counts, unchanged mass and pose, uninterrupted travel and absence of ghost contacts are checked. |
| `destruction_debris_storm` | Small seeded rectangles enter a thin-walled chamber at 100–300 px/s downward and up to 180 px/s horizontally, with spin, mass variation and CCD. Real contacts and chamber containment are required. |
| `destruction_long_rest` | A 3,600-step run establishes a natural-rest anchor after 900 steps, then measures 2,700 further steps. Translation drift is bounded to 0.25 pixels and angle drift to 0.01 radians. Speed, angular speed and final sleeping fraction remain checked. |

All event-bearing cases have minimum durations. A shortened run cannot earn a
pass before its wake, breakup, recovery, replacement or observation checkpoint.
The principal empty-world case owns the zero-body baseline; these scenarios
declare nonzero minimum populations and never silently increase a requested count.

## Deliberately hostile controls

These are executable interventions in the apparatus. Their result is expected
to be **physical FAIL**, with the registered failure codes present. An unrelated
parse error, missing extension, timeout or wrong adapter does not establish
control sensitivity.

| Control | Paired treatment | Required rejection |
|---|---|---|
| `destruction_retained_parent_control` | Leave one obsolete compound parent alive while admitting its children. | `breakup_parent_retired` |
| `destruction_omitted_wake_control` | Keep the naturally sleeping population and omit the wake impulse. | `sleep_wake_awake` and `sleep_wake_motion` |
| `destruction_missing_floor_control` | Keep floor geometry but set both its collision layer and mask to zero. | `destruction_floor_containment` |

These controls supplement the principal skipped-step, lifecycle and receipt
controls. A performance comparison must keep correctness failures visible;
zero wake work or absent collisions can produce misleadingly attractive timing.

## Source-grounded workload characteristics

Source inspection on 1 December 2026 used accepted main
`2e8d81dd9510657e537e52a6e9e493e9576bf89c` and read-only ObjectShard candidate
`eac25f8f8994ec4d2f52a35862a5ca18b6f1f275` from PR #797. The latter is evidence
for fixture design; its code and ownership system are not imported.

| Observed source | Relevant characteristic and its use here |
|---|---|
| [ObjectShard storage limits](https://github.com/techrote/cybersand/blob/eac25f8f8994ec4d2f52a35862a5ca18b6f1f275/native/include/cybersand/object_shard.hpp) | Absolute limits include 64 shards, 65,536 cells per area and 4,096 collider rectangles. Defaults are much smaller: three shards, 4,096 cells per area, 12,288 total cells and 256 shapes. High-count engine cases are expressly outside these production admission claims. |
| [M4 capacity recovery fixture](https://github.com/techrote/cybersand/blob/eac25f8f8994ec4d2f52a35862a5ca18b6f1f275/godot/tests/test_object_shard_m4_capacity_recovery.gd) | The real Workbench fixture fills 16 supported material-body slots, removes one bridge cell, requires an explicitly deferred child with conserved material, demotes a settled carrier and then admits the child. This motivates refusal/retry and coherent replacement here. Native quantity ownership still requires that separate production fixture. |
| [Rest stability probe](https://github.com/techrote/cybersand/blob/eac25f8f8994ec4d2f52a35862a5ca18b6f1f275/godot/tests/probe_object_shard_rest_stability.gd) | The probe uses 1/60-second steps, 1,800 settling plus 1,800 post-intervention steps, 0.25 px/s rest speed, 0.015 rad/s angular rest speed and 180 consecutive rest steps. Its controlled mass/shape interventions motivate long-rest and exact replacement demands; this lab does not claim to replay the owner's incomplete historical actions. |
| [Current packed body coupling](../../scripts/rigid_body_coupling.gd) | Executable `MAX_BODIES` is 4,096 at the inspected main source, while parts of the coupling prose still describe the earlier 64-record contract. The laboratory records its actual body count and admission cap separately and does not silently choose an old prose cap as a universal limit. |
| [Existing manual-step test](../../tests/test_rapier_manual_step.gd) | Ordinary qualification already checks actual manual Rapier progression, pause ownership and a one-pixel floor. The new corpus adds lifecycle and scale demands alongside that infrastructure. |

## Measurement boundaries

Positions, velocities, sleep flags, modes, masses and shape counts come from the
actual physics server. A deterministic input seed and a sorted physical digest
are useful diagnostics; they do not prove cross-platform solver determinism,
complete Rapier state persistence or exact replay after reconstruction.

Contacts are reported contact **points**, summed over bodies. A physical pair can
be counted more than once, and reporting is capped at 64 points per body. Inspect
the shared saturation metric before treating this as the entire contact graph.
The fixed two-pixel centre escape test detects gross floor traversal; it is not a
zero-penetration proof for arbitrary rotated shapes.

The shared receipt separates solver, query flush, fixture callback, observer,
creation, destruction, replacement and reconstruction costs. A 3,600-step rest
specimen spans 60 seconds of simulated time. It is not a wall-clock endurance
claim; the principal soak lane and process watchdog own long execution tests.

## Preserved development failure

The first tower specimen had a finite floor and no lateral chamber walls.
Its retained receipt observed `tower_0003` at x=-16.645, already outside the
floor footprint, before the y containment check failed at completed step 145.
This was an apparatus geometry defect, not evidence of Rapier floor tunnelling.
The corrected fixture adds actual side walls, retains the original two-pixel
floor predicate and 40-pixel collapse threshold, and increases declared static
overhead from two to four. The original source, identity and failure receipt are
retained separately; subsequent runs do not overwrite them.

The first full lane campaign found the same missing-boundary defect in the
compound-breakup room: `piece_0000` had reached x=-40.760 before its floor check
failed at completed step 138. That receipt still independently established the
breakup handoff's mass/velocity checks; it did not establish room containment.
Breakup and ordinary pile rooms now have actual side walls as well, with their
static overhead raised from one to three and all numeric oracles unchanged.
The retained-parent and missing-floor controls use the same corrected geometry.

Current-source execution outcomes and timing belong to the source-bound campaign
receipts. This page records fixture semantics and does not grant owner Windows
acceptance or select a production architecture.
