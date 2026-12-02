---
title: Continuous footprint and articulated track experiments
status: Current
document-kind: research
scope: Implemented TRACK-LAB-001 candidate C mechanisms, contact semantics and retained negative observations
canonical-for: [track-lab-continuous-and-articulated]
last-reviewed: 2026-12-01
related-documents: [../../architecture/rigid-body-and-cellular-coupling.md]
---

# Continuous footprint and articulated track experiments

Research / Draft-HOLD. These candidates run in the common two-dimensional side profile and consume the accepted main-thread Rapier bridge. Longitudinal demand is the average of the original left/right commands. The separate planar steering experiment belongs to the common evaluator. No physical Windows handling judgment, deformable terrain, replacement physics scheduler or production integration is claimed.

## Implemented candidates

| Candidate | Bodies including chassis | Joints | Mechanism |
| --- | ---: | ---: | --- |
| [Continuous footprint](../../../godot/track_lab/models/continuous_track.gd) | 1 | 0 | Eighteen default lower-envelope contact bins with explicit unilateral suspension and bounded traction |
| [Articulated reference](../../../godot/track_lab/models/articulated_track.gd) | 37 | 36 | Thirty-two physical links in a closed pin-jointed loop around four suspended physical wheels |

The continuous model accepts 6–32 samples. Increasing resolution divides the same effective spring, damping, preload, engine-force and power budgets; it does not multiply available traction or nominal area. Samples follow the lower capsule envelope, including curved ends. Each supporting sample receives a normal force, bounded bump-stop response, local contact velocity and slip proxy. Tangential force is limited by both friction times normal load and the shared drive budget. Wall and ceiling normals are rejected. Neutral coasts; braking includes bounded gravity-tangent compensation. Load and nominal area remain model quantities rather than measured soil pressure.

Completed-pose differences drive suspension damping. On the pinned backend, the direct endpoint velocity can retain a gravity/substep phase offset while successive poses are stationary. The model retains solver velocity for telemetry and does not subtract an invented correction from it. Actual sleep admission requires 120 quiet ticks with balanced support force and torque. Input, changed support or damage wakes the body. This sleep policy belongs to the prototype, not the shared physics owner.

The articulated reference has genuine wheel/link and link/terrain collision. A bounded torque drives one end wheel through friction against the belt; the opposite end wheel is free. Four groove constraints guide suspension. Thirty-two pin constraints close the physical belt. There is no artificial ground propulsion, positional guide repair or link snapping. Link/link self-collision is excluded to bound this reference; there are no sprocket teeth or three-dimensional lateral guides. These are material model limitations, particularly when interpreting a thrown belt.

All auxiliary mass is debited from the hull: links total 0.8, wheels total 0.72 and chassis 4.48, for total mass 6. Initial assembly center of mass and inertia match the fixture targets. Outer belt radius remains 4.5; inner wheel radius is approximately 2.908 to allow the finite link chords around the wheel. Road-wheel count is fixed at four in this reference. Loss of a wheel releases a real suspension joint and retains the detached body; thrown-track damage opens a real belt pin and disables drive. Rebuilding restores topology.

## Contact and damage contract

A projected row represents both tracks, with nominal width twice the configured per-track width: 12 at the common setting. Continuous bins partition nominal longitudinal area. Physical link contacts divide a link's nominal area among its reported external contacts. Neither is a measured three-dimensional contact patch. Rows expose normal load, tangent, requested/applied traction, belt/contact speed, slip, suspension fraction, saturation and explicit measurement availability.

The pinned Rapier contact-normal getter already supplies the world-space normal. Its contact-impulse getter exposes the normal impulse only. Therefore articulated per-contact tangential traction is unavailable: the zero placeholder must be read with its availability flag, not interpreted as measured zero traction. Motor demand and link slip are reported separately. See the upstream [contact callback](https://github.com/appsinacup/godot-rapier-physics/blob/v0.35.2/src/spaces/rapier_space_callbacks.rs) and [direct-state getter](https://github.com/appsinacup/godot-rapier-physics/blob/v0.35.2/src/bodies/rapier_direct_body_state_impl.rs).

The original common campaign used damage names `damaged_suspension` and `reduced_traction`, while these two models initially accepted only the short aliases `suspension` and `traction`. Consequently those two original cases were no-ops for candidate C. Both canonical names now map to actual parameter changes. The continuous asleep diagnostic also now sums actual applied traction, rather than a hypothetical balancing request. The expanded focused test checks these corrections. A fresh isolated Linux run recorded 99 passing contract checks on the corrected working source; exact-head hosted qualification remains separate. Articulated reduced-traction damage limits the available motor torque, while continuous reduced-traction damage reduces its modeled friction coefficient. These bounded damage concepts are not identical material failures.

## Retained observations and failed specimen

The cloud runtime was replaced during the mission. Complete local traces and the first common campaign's raw reports were lost. [The recovery record](evidence/continuous-articulated-recovery.json) explicitly preserves partial observations from tool output, runtime/source hashes and the distinction between original runs and reconstructed tests. It is not a substitute for fresh hosted evidence.

Observed continuous sensitivity used 600 settling ticks followed by 60 ticks at command 0.02:

| Samples | Nominal combined area | Actual crawl distance |
| ---: | ---: | ---: |
| 6 | 468 | 0.830810546875 |
| 18 | 468 | 0.831481933594 |
| 32 | 468 | 0.831420898438 |

All three settled to actual sleep and woke on command. A separate gentle-slope brake specimen had zero completed-pose drift over its final 600 ticks and slept. A fresh corrected working-source run reproduced these three crawl distances and zero hill-hold drift exactly.

The initial articulated damage specimen settled for 600 ticks, forced the assembly asleep, woke it with drive for 60 ticks, then simultaneously removed one wheel constraint and opened one belt pin. Continuing for 180 damaged ticks crossed the common bounded-motion limit. Four wheel centers were outside the loop and peak pin-anchor separation reached 829.192687988281. The run had 85 checks with one failed stability assertion.

The follow-up specimen stopped at the first reported fault, after 35 damaged ticks, with peak anchor separation 139.615203857422. Its 85 passing checks verified contracts, failure detection and bounded retirement. They did **not** establish stable damaged locomotion: the observation explicitly reports `reference_stability_pass: false`. The reconstructed focused test retains that distinction and permits the known bounded-motion fault only in this deliberately destructive reference case. Global bounds are not relaxed.

Earlier source observations also showed slow articulated flat progression and incomplete obstacle approaches. A model that never reaches a drop cannot receive credit for surviving that landing. Wheel-center containment is only a derailment heuristic; pin-anchor separation, released topology and body motion must be read together.

## Requalification after restoration

[The corrected Linux focused report](evidence/continuous-articulated-corrected-linux.json) preserves the complete new report, all staged-source hashes, engine identity and command. It used the same accepted bridge scripts and Rapier library in an isolated project, with unrelated main-project autoloads absent. It recorded 99 checks with no contract failures. The destructive articulated specimen again reached the bounded-motion fault at damaged tick 35, with anchor separation 139.615203857422 and explicit failed reference stability.

At an isolated stationary snapshot, continuous support fell from 935.1239 to 327.2934 after suspension damage. Reduced-traction damage lowered its applied modeled traction from 173.9130 to 91.6421. Articulated available motor torque fell from 639.7670 to 223.9185. Its normal contact load comes from the previous completed solver step, so the immediate damage snapshot does not measure a new physical support response. No unavailable tangential solver force is inferred from these figures. The stage is explicitly identified as working-source evidence; this report does not claim exact-head qualification or comparative timing.

## Disposition and handoff

**Continuous footprint: SPECIALIST.** It offers a clean spatial pressure/slip handoff and useful richer terrain sampling, while retaining one rigid body. The common campaign should determine whether its extra sample cost earns a production upgrade over sparse ray suspension. Nominal pressure is an interface to TERRAMECHANICS-LAB, not soil deformation implemented here.

**Articulated track: LAB/REFERENCE.** It supplies real closed-chain contact, lifecycle cost and useful failure specimens. Its friction-driven belt, substantial body/joint count, slow approach and destructive-topology instability do not support production selection. This is evidence against this implemented reference's production use, not a universal impossibility claim about toothed articulated tracks.

Run the common qualification on the corrected source for comparative traversal, timings and ranking. The focused `test_continuous_footprint.gd` covers resolution, sleep/wake, slope hold, canonical damage effects and the bounded negative reference. Final PixelTanks integration and physics defect ownership remain with their named owners.
