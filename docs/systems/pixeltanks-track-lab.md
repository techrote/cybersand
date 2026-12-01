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

**Experimental / Draft-HOLD.** TRACK-LAB-001 compares locomotion on accepted main without importing the unmerged PixelTanks application or changing the Rapier bridge. PixelTanks owns final vehicle integration. The [mission record](../research/track-lab-001/mission.md) records evidence and recommendation.

## Matched chassis and ownership

[fixture.gd](../../godot/track_lab/fixture.gd) constructs the same 40 by 10 cell-unit hull, total assembly mass 6, nominal initial aggregate inertia 850 and initial assembly centre of mass. Auxiliary mass is debited from the hull. Each run records the actual inventory; suspension can redistribute mass after construction. Frozen configuration, terrain fixture and exact tick-indexed commands accompany measurements.

The unchanged CyberRapierPhysicsBridge owns one main-thread space and its fixed step. Models sample pre-step state, then apply bounded impulses. There is no new scheduler, native-cell mutation, terrain deformation or production default. The lab owns static ground on layer 1, hull on layer 2 and auxiliaries on layer 4; constraints retire before endpoints.

Models implement configure(host,chassis,config), step(dt,command), bodies(), joints(), diagnostics(), draw(canvas), damage(kind), shutdown(). bodies() returns auxiliaries only. Consumers receive copied value rows, never live RIDs or nodes.

## Controls and geometry limits

Track commands range from -1 to 1; brake from 0 to 1. Side-profile propulsion uses (left+right)/2 with common finite force, power and intended speed. Neutral coasts; brake overrides propulsion. A separately labelled planar fixture tests differential steering. Side-profile rotation is pitch, not yaw; roll is unavailable. Distances are cell units with no claimed centimetre conversion. Separate planar tests do not qualify a combined 3D vehicle.

## Contact-footprint interface

Rows describe position, normal, tangent, nominal footprint, normal load, requested traction, observable applied traction, belt speed, relative speed, regularized slip and stable contact index. Neutral terrain coefficients cover rock, gravel, sand, mud, snow, clay and wet sediment; these are not calibrated soil laws.

Sampled models report estimated spring support and applied impulses. Physical wheels/links report the previous completed solver step's normal impulse divided by dt. The pinned addon exposes normal impulse only: measured tangential traction is unavailable. Torque/radius is a request, not a measured friction force. Solver contact points and sampled footprint contacts remain separate counters. Footprint area is nominal. A projected row represents both tracks unless it explicitly names a half-load track side.

TERRAMECHANICS-LAB owns pressure response, compaction, sinkage, excavation and transport. No such system is hard-wired here.

## Interpretation

Finite motion, mass, cleanup and report integrity are qualification checks. Obstacle completion is a separate outcome; an incomplete obstacle remains incomplete. Costs separate mechanics, Rapier step and total fixture time. Cloud timing is advisory. Repetition qualifies only the actual runtime/platform. Owner Windows mechanical feel and production integration remain pending.
