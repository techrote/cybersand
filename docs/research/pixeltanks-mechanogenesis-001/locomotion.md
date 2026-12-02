---
title: Mechanogenesis locomotion and active suspension
status: Current
document-kind: research
scope: Selected raycast control corrections, bounded strut actuation and source-bound locomotion evidence
canonical-for: [mechanogenesis-locomotion]
last-reviewed: 2026-12-02
related-documents: [../../systems/pixeltanks-mobility.md, ../../systems/pixeltanks-track-lab.md]
---

# Mechanogenesis locomotion and active suspension

**Draft/HOLD.** This lane changes the existing selected raycast model and its
ordinary PixelTanks vehicle adapter. It introduces no additional physics space,
clock, body integration or native material owner. Source-local real-Rapier tests
are component evidence; the principal's combined application and Windows package
campaigns remain separate, as does the owner's physical Windows evaluation.

## Selected controller

The ordinary `raycast_virtual` adapter selects `grade_transport`. Its speed
controller uses completed-pose contact-relative motion, matching the suspension
damper and brake observation phase, and subtracts gravity along the actual
contact tangent. Target speed has a finite slew. Per-station normal load,
material friction, shared drive force and shared power still bound traction.
Unsupported stations obtain neither support nor traction. The original
`legacy_endpoint` law remains the Track Lab default and an explicit matched
negative control; earlier source-qualified comparisons are unchanged evidence.

The donor full-grade failure reproduces with the original controller: about
3.708 cells/s downhill for a requested 2.3 cells/s. The new controller's local
matched observation is about 2.265 cells/s, for mass 6 and 12 on the tested rock
and mud coefficients. These are authored game units and coefficient models,
not SI soil calibration. Grade compensation cannot defeat insufficient friction,
engine force or brake authority.

Brakes have their own finite force and absorption-power rating. The production
adapter defaults to twice the engine contact-force limit, retaining the same
friction cap. A retained mass-12 specimen with only 220 force of braking cannot
settle within three seconds after a two-second neutral descent on a 10% grade.
It retains about 12.54 cells/s in its final second. Raising controller gain does
not repair this force deficit. The [original failed development receipt](locomotion-brake-rating-negative.json)
preserves its actual source-file hashes and observations. The executable suite
keeps that under-rated specimen as an explicit negative alongside the separately
rated 440-force braking candidate. No stopping threshold was relaxed.

## Moving support and nonzero centre of mass

Consecutive transforms measure body-origin velocity. The model now uses a
contact-to-origin angular lever with that observation, while retaining the
contact-to-COM lever for the solver's endpoint COM velocity. Both chassis and
support use the correct frame. The actual rotating-support witness has a
four-cell support COM offset and minus-three-cell chassis offset; all eight
ray rows are compared with independent completed transforms.

Sleeping support admission includes tangential support motion, support identity,
material identity/friction, normal and modeled load changes, in addition to
extension. A conveyor can therefore wake and transport a braked chassis without
changing any ray distance. A material change at unchanged geometry invalidates
the previous sleep hold. Equal/opposite contact reactions on dynamic supports
remain applied once at the same world point.

## Bounded active struts

Mechanogenesis Pump/Unweight/Kick do not edit gravity or add a chassis velocity.
Pump retracts the strut rest targets, crouching the machine; releasing it charges
the springs as the targets return. Unweight runs a short extension/retraction
stroke. Kick extends the leading struts more strongly to create actual chassis
pitch. Brace increases dissipative damping. Ride changes the common rest target;
Trim adds an opposite front/rear target offset. These are virtual actuated
suspension struts, not independently simulated wheel bodies.

Each station has a bounded stroke and rest-target rate. Increasing spring
compression stalls at the actuator force rating. Positive and negative spring
potential changes share the same finite actuator power budget: each move is
limited using the exact positive-spring energy difference at the observed
extension, including authored preload. Controlled release is recorded as
absorbed work. The calculation is bounded to twelve scalar subdivisions per
station when a power limit is reached. Passive impact spring loads may exceed
the actuator's lifting rating; that does not authorize an additional active lift.

The default actuator rate is 8 cells/s, total lifting-force rating twice assembly
weight, and total charging/absorption power eight times weight in game units.
Drive response, brake response, slew and actuator ratings are optional reusable
definition fields, with bounded runtime admission. Their defaults do not require
a new catalogue or a second vehicle implementation.

The model records rest lengths, charged work, absorbed work, total power and
stalled station count. This is an explicit spring-rest actuator accounting model,
not a complete hydraulic circuit, fuel/heat law or exact physical belt-energy
simulation. No contact means no external suspension reaction. The unsupported
active/neutral comparison follows exactly the same actual trajectory locally.

## Mass custody and semantic continuation

The ordinary raycast Ballast key refuses the old implicit mass reservoir.
Native captured cargo and actual attached objects remain the machinery owner's
mass sources. Existing explicitly authored ballast and its physical Drop Weight
split retain their original ownership and momentum semantics; this lane does
not synthesize native material or supply a new cargo bank.

Vehicle semantic state optionally includes `raycast_actuation`: schema, station
rest lengths and the bounded drive target. Restore validates station count,
finite values and travel/speed bounds before mutating a candidate. It preserves
actual rest lengths while clearing held controls. Support observations, solver
warm starts and transient manoeuvre phases are reconstructed, not serialized.
An old save without this optional field uses the configured rest state and makes
no exact active-stroke continuation claim.

## Executable qualification

`godot/tests/pixeltanks/test_mechanogenesis_locomotion.gd` requires the selected
real Rapier backend. It runs matched grade/load/material cases, the under-rated
brake negative, support wake, offset-COM transport, ordinary vehicle manoeuvres,
actuator power/stall, restoration/refusal, unsupported control and complete
body retirement. It emits actual source-file hashes, runtime version, steps and
per-case observations. The original 79-check raycast suite remains applicable
and preserves its tall-step and thin-ledge negatives.

```text
godot --headless --audio-driver Dummy --path godot --script res://tests/pixeltanks/test_mechanogenesis_locomotion.gd
godot --headless --audio-driver Dummy --path godot --script res://track_lab/tests/test_raycast_track.gd
```

Set `CYBERSAND_MECHANOGENESIS_LOCOMOTION_REPORT` to retain the complete new receipt.
The principal's final source-bound campaign owns platform and combined results.
No local component test establishes native terramechanics parity, actual cargo
conservation, full large-world traversal, owner handling quality or GPU pacing.
