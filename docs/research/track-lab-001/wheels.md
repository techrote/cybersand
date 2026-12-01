---
title: TRACK-LAB physical wheels and bogies
status: Current
document-kind: reference
scope: Real Rapier wheel and bogie prototypes, measured mechanism behavior and retained limitations
canonical-for: [track-lab-physical-wheels]
last-reviewed: 2026-12-01
related-documents: []
---

# Physical wheels and suspended bogies

These are isolated TRACK-LAB-001 experiments, **Draft/HOLD**. They change neither
PixelTanks integration nor the accepted Rapier scheduler, bridge or runtime.
The principal's matched campaign owns the final architecture ranking. All
measurements here are cloud Linux evidence; physical Windows feel remains open.

## Implemented mechanisms

[wheel_track.gd](../../../godot/track_lab/models/wheel_track.gd) uses four actual
circle rigid bodies on four actual GrooveJoint2D suspension rails. Its virtual
belt is a procedural convex outline, with no collision or hidden supporting
force between wheel circles. Each wheel receives bounded motor torque, with
the opposite torque on the chassis. Ground traction comes from Rapier friction.

[bogie_track.gd](../../../godot/track_lab/models/bogie_track.gd) instantiates the
same driver with two real rocker bodies. Each rocker slides on a suspension
rail and carries two wheel pins. A finite angular spring/damper bushing and
soft angular stop resist excessive rocker rotation; no body angle is clamped.
This comparator has seven bodies and six joints, including the neutral chassis.

Suspension springs, dampers, preload and bump stops use paired equal/opposite
impulses. Every spring and motor reads the same pre-command state before any
impulse is applied. Suspension force is bounded by six times the shared weight,
distributed across suspension carriers. Motor torque and absolute mechanical
power use shared budgets, rather than granting every wheel a whole engine.
Braking shares the finite torque/power budget. Neutral drive coasts.

The four-wheel baseline debits 0.24 game-mass per wheel from the chassis.
The bogie baseline also debits 0.12 per rocker. Both preserve total mass 6,
initial assembly COM at the common spawn and initial pitch inertia 850.
The baseline wheel chassis therefore has mass 5.04 and the bogie chassis 4.8.
Subsequent COM and inertia change naturally as suspension parts move.

The models accept the common left/right/brake contract. The side-profile
simulation uses the mean track command. It cannot represent yaw or physically
validate differential steering; the principal's separate planar apparatus
owns that evidence.

## Contact and measurement boundary

Each contact row reports position, world normal, tangent, belt speed, relative
wheel-center speed, slip proxy, normal load, requested traction and suspension
state. Slip uses the actual wheel angular speed rather than assuming the
commanded belt speed was achieved. Contact IDs identify a wheel and a
per-step solver slot; they are not persistent terrain-feature identities.

Normal load is the magnitude of the reported contact-normal impulse divided
by the fixed step. Requested traction is motor torque divided by wheel radius,
distributed across that wheel's reported contacts. It is **not** a measured
ground reaction. `traction_applied` remains null and `traction_measured` false.
This distinction follows the pinned addon's actual
[contact callback](https://github.com/appsinacup/godot-rapier-physics/blob/v0.35.2/src/spaces/rapier_space_callbacks.rs)
and [direct-state implementation](https://github.com/appsinacup/godot-rapier-physics/blob/v0.35.2/src/bodies/rapier_direct_body_state_impl.rs):
the public contact impulse contains the normal component; tangent impulse is
stored separately and is not returned through this Godot method.

The footprint is an explicit nominal patch: longitudinal length 0.6 wheel
radius and lateral width twice the configured track width, representing both
projected tracks. It is not measured contact area. These patches and normal
loads are an interface for later terramechanics work, not soil pressure
calibration. Contact reports are capped at 16 per wheel and flag cap saturation.
No deformable terrain or additional cellular force is implemented here.

## Executed mechanism qualification

[test_wheel_track.gd](../../../godot/track_lab/tests/test_wheel_track.gd) drives
the common fixture through the unchanged manual Rapier bridge. The retained
[Linux mechanism result](wheel-mechanisms-linux.json) binds its source inputs
with SHA-256 and checks those files remain unchanged during execution. It
records Godot 4.7 stable official `5b4e0cb0f`; the application selects the
existing Rapier2D 0.35.2 runtime. Root qualification separately binds runtime
binary identity and final committed source.

Both models complete 1,140 actual semantic ticks per fixture. Checks cover
mass/COM/inertia, real body/joint counts, flat drive, braking, reverse,
engine budgets, pre-integration momentum conservation, explicit sleep/wake,
thrown belt, joint retirement for a lost wheel and complete teardown.

| Mechanism witness | Suspended wheels | Suspended bogies |
| --- | ---: | ---: |
| Bodies / joints | 5 / 4 | 7 / 6 |
| Full drive distance over 6 seconds | 238.018 cells | 236.391 cells |
| Speed after that drive | 44.717 cells/s | 44.482 cells/s |
| Residual speed after 3 seconds braking | +0.0142 cells/s | -0.1961 cells/s |
| Reverse distance over 4 seconds | -148.354 cells | -148.891 cells |
| Driven ticks with contact, of 360 | 360 | 360 |
| Last-second idle vertical pose excursion | 0 | 0.000854 cells |
| Greatest observed engine power | 8,000 | 8,000 |
| Greatest summed absolute motor torque | 990 | 990 |

The [initial failed run](wheel-initial-negative.json) remains retained. Its
velocity-only rest gate expected absolute vertical velocity below 0.5, but
the measured endpoint velocity remained approximately +0.97 despite a constant
actual chassis pose. Both ray and wheel lanes observed this pre-step impulse /
Rapier integration-phase behavior. The revised check measures actual pose
excursion and separately bounds and retains raw endpoint velocity. The physical
force implementation was not changed to erase that result. The initial run's
complete source hash was not retained and is not presented as exact-source
qualification.

Continuous suspension actuation keeps these baseline assemblies awake at rest.
Their explicit sleep gate preserves an externally sleeping assembly and drive
wakes every live part. This does not establish automatic sleep convergence or
support-removal wake behavior; those remain separate common-campaign questions.

## Suspension sensitivity and negative specimens

[test_wheel_sweep.gd](../../../godot/track_lab/tests/test_wheel_sweep.gd) executes
48 development specimens and 43,200 actual ticks; the retained
[sensitivity result](wheel-sensitivity-linux.json) contains complete override
definitions and decimated trajectories. These runs vary spring rate, damping,
preload, travel, wheel count/radius and speed. They are sensitivity evidence,
not equal-configuration architecture rankings. All stayed within the fixture's
finite-state and maximum-motion guards, which does not mean all completed.

The important failures are physical and reproducible:

- The baseline 8-cell step stopped both models around x=160, with the common
  hull's leading edge at the step. The visual belt supplies no extra collision
  geometry to bridge that obstacle.
- The baseline 60-cell drop overturned both models. Maximum pitch reached pi;
  finite solver state did not constitute successful landing recovery.
- On alternating bumps, the baseline wheel model advanced approximately
  102.6 cells in the 9-second drive window, while the bogie advanced 186.4.
  Both eventually stalled, and neither cleared the complete course.
- Lower damping increased bump traversal to approximately 200 cells in both
  families, with larger pitch excursions. This is a tuning tradeoff, not a
  reason to silently change one candidate's common configuration.
- Six smaller wheels improved the independent-wheel bumps case but worsened
  the bogie case. Wheel count alone did not supply a universal improvement.
- The doubled-speed drop specimens remained upright within about 1.13 radians
  and travelled farther than the slower drop specimens. This specific outcome
  does not qualify general high-speed landings.

## Bounded damage and lifecycle

`lost_wheel` retires one real axle or suspension joint. The loose wheel remains
a real rigid body, retains its mass and regains collision with the retained
assembly. Its contact rows are marked detached and no longer count as support
or drivetrain participation. `damaged_suspension` reduces one spring/damper
pair to 20%; `thrown_track` removes drive and braking transmission; and
`reduced_traction` reduces wheel friction to one quarter.

Shutdown retires constraints before auxiliary bodies, restores the borrowed
chassis properties and clears model references. It never owns or deletes
terrain. Reconstruction is a fresh fixture with the same authored parameters,
not restoration of opaque solver state.

The evidence supports a serious **specialist** role for wheels/bogies where
real wheel geometry, mechanical load transfer and limited part damage matter.
The retained step and landing failures prevent this lane from independently
recommending either as the general production tracked-locomotion default.
