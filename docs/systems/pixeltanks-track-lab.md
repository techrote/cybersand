---
title: PixelTanks comparative track laboratory
status: Current
document-kind: reference
scope: Opt-in tracked locomotion models, matched fixtures, contact-footprint interface and comparison limits
canonical-for: [pixeltanks-track-lab, track-contact-footprint]
last-reviewed: 2026-12-01
related-documents: [../research/track-lab-001/mission.md, ../architecture/rigid-body-and-cellular-coupling.md]
---

# PixelTanks comparative track laboratory

**Experimental / Draft-HOLD.** The implemented TRACK-LAB-001 recommendation is **raycast suspension with virtual traction as the production candidate**. Continuous footprint and physical suspended wheels are specialists; the current bogie tune is rejected for general precision locomotion, and the articulated chain is a lab/reference rather than the production default. The [mission record](../research/track-lab-001/mission.md) owns the dated evidence and ranking. Selection is not final PixelTanks integration or physical owner acceptance.

PIXELTANKS-GENESIS-001 or its explicit successor owns vehicle integration. RAPIER-RENAISSANCE-SYNTHESIS-001 or its accepted successor owns physics architecture. Native matter, Terramechanics, Material Renaissance, weapons and general gameplay remain separately owned.

## Implemented models

| Evaluator choice | Mechanism | Intact dynamic bodies / joints |
|---|---|---:|
| Raycast | Four real station rays with unilateral spring/damper support and finite virtual traction | 1 / 0 |
| Physical wheels | Four real circle bodies, suspension grooves and finite opposing motor torques; independent visual belt | 5 / 4 |
| Bogie | Four real wheels on two physical rockers with suspension/pivot constraints | 7 / 6 |
| Continuous | Eighteen normalized ray bins over a rounded footprint; six/thirty-two sample sensitivity | 1 / 0 |
| Articulated | Thirty-two actual physical links, four suspended internal wheels and closed pin-joint chain | 37 / 36 |

Read the [raycast](../research/track-lab-001/raycast.md), [wheel/bogie](../research/track-lab-001/wheels.md), and [continuous/articulated](../research/track-lab-001/continuous-articulated.md) mechanism records for implementation, tests and failures. The articulated reference transmits drive through real contacts; it uses frictional wheel-to-link drive rather than a toothed sprocket and excludes link-to-link collisions. It is not a decorative chain around a separately propelled hull.

## Common chassis and ownership

[fixture.gd](../../godot/track_lab/fixture.gd) admits a 40×10 cell-unit hull with total assembly mass 6, matched initial COM and configured aggregate inertia 850. Auxiliary mass is debited from the hull. The baseline uses gravity 156, intended speed 46, force 220, power 8,000, four stations over span 30, radius 4.5, unloaded extension 7, travel 10, spring 110 and damping 16, at 1/60 second. Actual inventory and tolerances accompany each run; suspension can redistribute mass after construction.

The unchanged [CyberRapierPhysicsBridge](../../godot/scripts/rapier_physics_bridge.gd) owns one main-thread space and its fixed step. There is no competing scheduler/bridge, native-cell mutation or terrain deformation. Terrain uses layer 1, hull layer 2 and auxiliaries layer 4. Constraints retire before endpoints; common cases record construction/destruction costs and surviving body nodes.

Models implement `configure(host,chassis,config)`, `step(dt,command)`, `bodies()`, `joints()`, `diagnostics()`, `draw(canvas)`, `damage(kind)` and `shutdown()`. `bodies()` returns auxiliaries only. **`step()` already applies impulses.** Returned footprint rows are observations; do not apply the returned forces a second time.

Common nominal spring/damping settings do not make the complete impact response identical. Raycast caps support at six times weight and engages a bump stop in the final 12% of travel; continuous uses four times weight and a later bump term. Physical constraint stops add geometry. Spring, damping, travel and wheel/sample-count sensitivities preserve these distinctions.

## Common controls and proving ground

[scenarios.gd](../../godot/track_lab/scenarios.gd) supplies exact commands and disturbance events to both the runner and evaluator. Track commands are in [-1,1]. **Common brake qualification is binary 0/1**; fractional laws differ between models. Neutral coasts, and braking overrides drive in the tested binary cases.

The side-profile propulsion command is `(left+right)/2`. Its rotation is pitch, not yaw; roll is unavailable. [run_steering.gd](../../godot/track_lab/run_steering.gd) separately drives an actual planar Rapier body through straight travel, gentle turn, one-track braking, pivot, neutral steer, reverse steering, high-speed turn and zero grip. It uses authored flat loads and a finite friction circle. This is shared steering feasibility, not an architecture-specific steering comparison or a combined 3D vehicle.

The full catalogue has 42 common cases: fourteen terrain courses, seven control probes, five hull-bevel sensitivities, six additional materials, four damage probes and six suspension sensitivities. Flat, slopes, four-cell stairs, eight-cell steps, ditch, ridge, rubble, alternating bumps, narrow ledges, small/large drops, wall and wide gap are fixed polygons. The steep slope is explicitly engine-limited. A wall refusal is useful success evidence even though its traversal outcome is incomplete.

The common hill/descent probe reaches the ramp toe after unbraked settling; it must not be cited as an equal full-grade hold or controlled-descent comparison. The separate [full-grade control specimen](../../godot/track_lab/tests/test_full_grade_control.gd) uses all five models on one long 10% plane with brake from the first settling tick. It records exact hold/low-descent/stop/release phases, every loaded contact's grade exposure, pose-derived endpoint and final-second speeds, source hashes and cleanup. It is an eighth focused suite, not a change to the 42-case corpus. Local evidence shows full-grade holding for the sampled models but a downhill speed-target miss for all five; wheel/bogie rollback is a limitation of the current proportional brake. See the [mission evidence](../research/track-lab-001/mission.md) before asserting controlled descent.

The micro-positioning profile holds brake for 120 ticks, drives +0.02 for 12 ticks, holds until 300, drives −0.02 for 12 ticks, then holds through 599. It measures a small move, stop and return. Distances remain cell units: no cells-per-metre conversion establishes centimetre accuracy. The original rectangular hull is retained; five separate cases apply a matched four-cell lower-corner bevel without changing total mass, dimensions, initial COM/inertia or controls.

## Traction and material scope

[terrain.gd](../../godot/track_lab/terrain.gd) supplies neutral authored coefficients: rock 0.90, gravel 0.65, sand 0.50, mud 0.28, snow 0.32, clay 0.52 and wet sediment 0.22. These are not calibrated soil laws. Sampled traction is bounded by normal load, coefficient, force and power; physical wheels use finite torques with real solver contact.

The pinned [Rapier wrapper](https://github.com/appsinacup/godot-rapier-physics/blob/v0.35.2/src/rapier_wrapper/collider.rs) uses the minimum friction-combine rule, making intact wheel/ground and link/ground coefficients equal to the authored terrain coefficient. Common hull friction is 0.15. Articulated link material also changes internal wheel-to-link drive friction; material sweeps therefore confound ground traction and transmission for that reference.

Virtual power accounting bounds requested force at the larger commanded/contact speed. Physical accounting bounds pre-impulse requested shaft power, not measured subsequent constraint work. Neither is a full measured energy audit.

## Neutral contact-footprint interface

The model rows contain world-space value observations. The runner copies/serializes them through [portable.gd](../../godot/track_lab/portable.gd). Future cross-owner consumers should take their own value copies; live RIDs, bodies and mutable solver state do not belong in a Terramechanics packet.

| Field | Meaning |
|---|---|
| position, normal, tangent | World contact geometry and tangential direction |
| footprint | Nominal longitudinal length and width, not a measured deformed patch |
| contact_id | Model-local station or manifold slot; physical contact slots may change between steps |
| normal_load | Estimated spring support or previous completed solver normal impulse divided by dt |
| relative_speed | Tangential motion relative to the observed support under the model's stated kinematics |
| belt_speed | Virtual commanded/coasting belt speed or measured wheel/link-relative speed |
| slip | Regularized `(belt_speed-relative_speed)/max(1,abs(belt_speed),abs(relative_speed))` |
| traction_requested | Virtual force demand or wheel motor allocation; unavailable per contact for articulated links |
| traction_applied | Known sampled impulse command, or unavailable physical tangential solver force |
| common_commanded_speed, command_speed_error | Common command target and its regularized difference from contact-relative speed |
| command_speed_error_active | Whether drive/brake makes the comparison active; coasting is inactive |
| observation_phase | Pre-step contact state; physical normal impulses belong to the preceding completed solver step |

A physical wheel can stall with little measured wheel slip while still missing its command. Keep model slip and common command error separate. No loaded contact is no supported slip observation, not perfect traction. Whole-trial averages must be read with contact continuity and sampled records rather than treating unsupported zero placeholders as success.

The pinned getter exposes normal impulse only. Measured tangential contact force is unavailable: wheel rows use `traction_applied:null`; articulated rows set `traction_applied_available:false` and `traction_requested_available:false`. Their zero placeholders are not measurements of zero drive. Sampled normal loads remain estimates even during sleep, and known actuation is distinct from measured solver response.

Ray stations split their load into left/right half-load rows. Other side-profile models project both tracks into a row with doubled nominal width. Count each convention once. Raw row/manifold counts and nominal patch areas are not interchangeable quality scores. Continuous 6/18/32-sample tests keep total nominal area 468 while refining resolution.

TERRAMECHANICS-LAB receives contact position/footprint, load, tangent, traction demand, relative/belt speed and slip with availability/phase semantics. It owns pressure response, sinkage, shear, compaction and transport. No such system is hard-wired into a track implementation.

## Damage, moving support and presentation

Bounded probes implement lost wheel, damaged suspension, thrown track and reduced traction. Names identify concepts, not matched severity: some models soften one station, continuous softens its entire support, and articulated reduced traction lowers motor capacity. Loose wheels retain mass; joint removal and teardown remain observable. This is not general destruction development.

The qualified proving ground is static. Before sampled models consume moving platforms/debris, they need tangent-motion/material-change wake handling. Raycast support velocity also needs corrected origin/COM treatment for rotating nonzero-COM supports; continuous damping mixes observation phases and omits static conveyor velocity. The zero-COM reaction test proves paired impulses, not these broader cases. The raycast record retains negative reproduction instructions.

The later [Mechanogenesis locomotion correction](../research/pixeltanks-mechanogenesis-001/locomotion.md)
adds independent executable raycast wake and nonzero-COM support witnesses,
selected completed-pose grade regulation, and bounded active struts. That
successor evidence does not rewrite the original Track Lab corpus or close
the continuous model's separate moving-support limitations.

Procedural belts are independent of physics. Wheel/bogie drawings follow the physical wheel geometry without requiring a body for each visible segment. Continuous shows an unloaded nominal capsule and separate loaded contact dots; it is not a production deforming belt. Articulated links are actual bodies. These visual distinctions are labelled in the evaluator.

## Evaluator and qualification

[evaluator.tscn](../../godot/track_lab/evaluator.tscn) switches 1–5 in one scene with the same course, material, profile and reset. It offers manual/scripted input, pause, suspension tuning, wheel count, bounded damage and live contacts/slip/cost. P pauses/runs; R resets; manual A/D reverse/forward, Q/E tracks, Shift reverses a track and Space brakes. The sidebar scrolls for tuning/damage. It labels side-profile limits, model-dependent slip, common command error and unavailable physical traction.

[qualify.py](../../tools/track_lab/qualify.py) stages an exact-source sparse project, verifies accepted platform runtime bytes and declared checkout transformations, hashes actual inputs, performs clean import and executes focused suites plus two fresh-process repetitions of every architecture. It predeclares the selected extension before server startup; only that bootstrap and an ignore marker are retained, not generated class/import caches. Without the selected-extension bootstrap, late editor discovery reproduced a first-import exit crash in the minimal startup control; the fault location remains a Rapier-owner investigation rather than a proven locomotion-solver defect.

The dedicated workflow uses GitHub-hosted Linux and Windows. Artifacts retain source/project/runtime manifests, raw reports and five rendered captures. The Windows ZIP is retained as qualified only after its generated launcher passes fresh extraction, import, smoke, graphics, corrupt/missing-payload refusal and child-exit propagation. Integrity checks detect accidental corruption; they are not an external signing service.

[compare.py](../../tools/track_lab/compare.py) derives JSON/Markdown comparisons and a console receipt. It separates baseline traversal, explicit negative challenges, controls, damage and sensitivities. Its sampled recovery envelope is stated in the output, and missing exposure/departure and non-recovery remain explicit. Per-repeat medians are cloud observations, not pooled production budgets.

Finite motion, assembly admission, complete execution, report/source integrity and cleanup are qualification checks. In the new grade specimen, fixture faults fail uniformly while honest hold/descent target misses remain separate behavioral outcomes. Terrain completion is a separate outcome. Same-platform repetition compares six-tick sampled traces; it does not prove unsampled state equality, cross-host/cross-platform lockstep or physical Windows feel. Final integration and owner judgement remain pending.
