---
title: PixelFlyers flight and atmosphere
status: Current
document-kind: contract
scope: Optional planar aircraft forces, bounded atmospheric fields and actual Rapier flight witnesses; integrated Windows owner qualification is separate
canonical-for: [pixelflyers-flight, pixelflyers-atmosphere]
last-reviewed: 2026-12-02
related-documents: [physical-free-flight.md, physical-actor-rigs.md, ../architecture/rigid-body-and-cellular-coupling.md, ../research/pixelflyers/evidence/flight/README.md]
---

# PixelFlyers flight and atmosphere

## Current source and ownership

The optional [flight model](../../godot/scripts/pixelflyers/flight_model.gd)
provides `thrust`, `lumped` and `surfaces` alternatives through one force contract.
The [analytic atmosphere](../../godot/scripts/pixelflyers/atmosphere.gd) supplies
sampled air density and wind. These are bounded authored game approximations,
not calibrated aerodynamics or a compressible-fluid solver. They do not replace
the inherited physical actor catalogue, its velocity-assisted 4LY profiles,
Rapier ownership, native cell authority or PUBPRES publication.

The caller owns the actual body, input lifetime, native material owner and
semantic time. `configure(profile)` accepts finite, bounded authored values;
failed configuration preserves the previous accepted profile. `advance(motion,
controls, atmosphere, dt, material)` returns forces and telemetry. It never sets
position, orientation, velocity, body mass or global gravity. Every admitted step
is between 1/600 and 1/20 second; the ordinary owner uses 1/60 second.

Motion contains actual `position`, `velocity`, `angle`, `angular_velocity`,
`mass`, `inertia`, and optional local `center_of_mass`. Distances are cells,
time is seconds, mass is the authored engine quantity, angles are radians.
The world frame is +x right, +y down. Body +x is the aerodynamic chord direction;
the configurable local thrust axis distinguishes hovering and forward-thrust craft.

Each force entry has `force`, `offset`, `kind`, and `id`. **Offsets are world
vectors relative to the body origin.** `total_force` sums the supplied force
entries. `total_torque` is their torque about the actual center of mass plus the
separate actuator `control_torque`. An owner either applies each offset force and
`control_torque`, or applies the summed force centrally and `total_torque`; it must
not do both. Ordinary base gravity is excluded from `total_force` and remains
Rapier-owned. Sustained force participates in Rapier's substep integration through
the owner’s constant-force/torque channel, which the owner clears after each step.
The actual-step force/torque oracle qualifies this convention independently.

## Flight alternatives

| Model | Force approximation | Intended role and explicit limit |
|---|---|---|
| `thrust` | Body-axis thrust, steering torque, angular damping and optional body drag | Accessible hovering/exploration and preservation of torque-and-thrust control; no wing lift |
| `lumped` | One authored lifting region, applied at COM by default, with body drag | Low-cost fixed-wing/glide experiments; a central lift region alone supplies no aerodynamic pitch torque |
| `surfaces` | Up to 16 independently evaluated lifting regions | Local rotational airspeed, force placement, material area/centroid changes and emergent planar aerodynamic torque |

Relative air velocity is body velocity minus sampled wind. Each distributed
surface adds the rigid body's rotational velocity at that surface relative to
its actual center of mass. The host can call `sampling_points(motion, material)`
to obtain at most 16 `{id, position, offset}` values, then query the shared
atmosphere at each world position. Pass those samples as
`atmosphere.surface_samples`, each with `id`, finite world-coordinate `wind`,
`density` in 0–4, and optional Boolean `valid`. A supplied array must cover every
configured surface exactly once; invalid, duplicate, unknown or missing samples
refuse the whole force step. Omitting that field retains the original single
ambient sample convention. A thrust-only model has no lifting-surface samples.

Sampling and force placement use the same surviving-region centroid and lumped
COM policy, so a structural change cannot leave the sampling point at the old
authored location. Each surface receipt distinguishes `point_velocity`, `wind`,
`relative_velocity`, `density` and whether a spatial sample was supplied. The
central `airspeed` and `wind` remain separately identified. The owner samples
that central field at `position + center_of_mass.rotated(angle)`, since body
linear velocity and central drag are COM quantities. Ambient velocity
is subtracted once; no wind force is added independently. Effective dynamic pressure is `0.5 * density *
airspeed^2 * aero_scale`. The positive angle-of-attack convention is flight-path
angle minus body/surface chord angle in the y-down frame. Lift is perpendicular
to relative flow; drag opposes it. A bounded linear attached-flow coefficient
blends smoothly into a flat-plate `sin(2 * alpha)` approximation beyond the
configured stall angle. Separated-flow drag increases with incidence. Returning
to attached conditions restores lift immediately; there is no hidden stall latch.

The discrete drag limiter includes the angular response of an off-centre force.
For COM-relative lever `r` and unit relative-flow direction `d`, it uses the point
effective mass `1 / (1 / mass + cross(r, d)^2 / inertia)`. Each surface receives
its authored-area share of `0.8 * effective_mass * speed / dt`. Central body drag
uses ordinary linear mass because its lever is zero. This is an impulse budget,
not a change to the body's actual mass or inertia. Surface receipts expose
`drag_effective_mass` separately. A bounded high-drag rotating fixture previously
reversed point flow and increased kinetic energy when the limiter used only
linear mass; the corrected helper and actual Rapier regression retain that
negative result in the [drag-budget evidence](../research/pixelflyers/evidence/flight/aerogenesis-002-drag-budget.json).
The still-air drag-only witness qualifies this dissipation check; a moving or
spatially varying atmosphere can physically transfer energy to the aircraft.

Default values are fully specified by `default_profile(model)`. The root aircraft
catalogue chooses values per aircraft rather than changing the model's source.
`lumped_at_center_of_mass=true` is the Tier-B default: occupied area still
changes lift, but the aggregate force acts at the actual COM. Setting it false
retains the off-center material-region experiment. Distributed surfaces always
use occupied centroids. This avoids unintended pitch torque in the lightweight
model when payload or authored nose mass places the COM far from a wing region.

The main wing's default incidence is 0.03 rad; the tail's is 0.08 rad, providing
positive-lift trim with a tail behind the center of mass. This is a side-view
model. It has no independent roll, yaw, banking turn, three-dimensional wingtip
vortex or sideslip representation.

Drag has a dt-dependent no-reversal budget, and a common force scale preserves
force lines of action when the acceleration or offset-torque cap is reached.
The final torque is bounded by actual inertia and the configured maximum angular
acceleration. The force sample is limited before quadratic arithmetic; actual
body velocity is never overwritten. Finite extreme-motion tests guard against
intermediate overflow in optional assistance as well as aerodynamics.

## Material geometry and dynamic mass

A copied material view may contain `aerodynamic_surfaces`, each with `id`,
`area_fraction` and local `center`, plus `propulsion_fraction`. The native material
owner derives those values from actual occupied authored regions. Optional
`supported_fraction` separates functional lifting matter from retained occupancy;
optional `attached_fraction` separates matter still attached to the aircraft from
disconnected matter awaiting custody transfer. They obey
`0 <= supported_fraction <= attached_fraction <= area_fraction <= 1`.
Without support metadata, the original occupied-area behavior remains.

Supported area with a connected regional structural root supplies lift and
lift-associated drag. An independently supported control cable cannot replace a
failed wing/tail root; raw native supported-cell counts remain observable even
when functional lifting area becomes zero. Attached unsupported skin
retains parasite and separated-flow drag; disconnected matter contributes neither
parent lift nor parent surface drag. A regional `control_authority` in 0–1 scales
active trim, flap lift/drag and surface airbraking, with disconnected root or
linkage explicitly disabling those active effects, leaving passive supported
aerodynamics intact. The global `control_authority` separately scales the manual
steering and stabilisation torques. An optional bounded `drag_multiplier` in 1–4
models authored roughness in the regional observation; it is not a fracture law.
An optional `body_drag_multiplier` has the same bounds. The force helper never
infers those changes from an invented health score.

Distributed surface force application points move to the supplied material
centroid. Lift and regional drag currently share that point and its atmospheric
sample; a separately reported drag centroid is not yet a separate force point.
The default lumped model retains its explicit
whole-aircraft force-at-COM approximation. Missing or zero-area material therefore changes lift and
torque without an abstract hull-health multiplier. The caller supplies actual
current mass, center of mass and inertia separately. All local geometry must use
the same body-origin coordinate frame.

The force helper does not rescan aircraft cells. The material owner caches
geometry by revision and provides bounded copied region metadata. The helper
also supports a bounded `surface_availability` mapping for controlled experimental
witnesses, but that mapping is not a claim of native material modification.
The pure geometry test establishes force consequences of supplied area/centroid
changes; the native structure and integrated aircraft tests must establish the
actual cell-to-body path.

The actual aircraft owner updates cargo mass, COM and inertia only after the
worker acknowledges the transferred inventory. At a COM change it preserves body
origin and angular velocity, correcting COM linear velocity by
`omega × rotated(new_com - old_com)`. This preserves surviving material-point
velocity; it does not promise fluid momentum continuation for at-rest whole-cell
deposition. Receipts share the worker's one-million-value modular counter.
Duplicate, stale and ambiguous half-window receipts cannot change ownership or
mass. Repeated parcel acknowledgements are filtered against the still-owned
native outbox before atomic settlement.

Propulsion availability scales the engine budget. Optional translation assistance
shares that budget with manual thrust, so assistance cannot bypass an injured
engine or create a second full thrust supply. Resource exhaustion is communicated
by `powered=false`; `glide=true` also disables propulsion and powered assistance.
The authored manual control torque remains a gameplay actuator, not a claim of
real-world pressure-driven control-surface mechanics.

## Controls and force accounting

| Control | Mechanical effect |
|---|---|
| Thrust / reverse | Smoothed body-axis engine force; reverse has an explicit per-aircraft ratio |
| Steering | Bounded signed torque; positive is clockwise |
| Pump | Add `(pump_multiplier - 1) * mass * gravity` downward at the COM |
| Unweight | Add `(unweight_multiplier - 1) * mass * gravity` at the COM |
| Both Pump and Unweight | Ordinary effective gravity, multiplier 1 |
| Brace | Additional bounded angular damping; never an orientation lock |
| Boost | Rising-edge engine pulse with finite duration/cooldown; holding cannot retrigger continuously |
| Airbrake | Additional physical drag coefficient |
| Flaps | Modified attached lift and drag coefficients |
| Aerodynamic trim | Adjusted incidence, distinct from physical ballast redistribution |
| Glide | No propulsion or powered assistance; aerodynamic forces continue |
| Glide attitude assistance | Optional bounded rotational stabilisation while unpowered; no translational force |

Pump/Unweight leave inertial mass and global gravity unchanged. Their force is
excluded from propulsion saturation so a high throttle cannot silently weaken
the requested gravity multiplier. Telemetry reports actual additive gravity
force and effective weight separately from base gravity. Input cancellation must
clear held controls and active propulsion. The force helper's `cancel()` resets
all response and controller memory. The ordinary aircraft owner's cancellation
boundary preserves a validated copy of assistance targets and boost cooldown
while clearing throttle and active boost; those retained values are semantic
aircraft state, not held input. Manual aircraft replacement starts with fresh
actuator state. Neutral controls still compute passive aerodynamics and damping.

Assistance can be `manual`, `attitude`, `velocity`, `hover`, `altitude`, or `glide`.
Attitude mode retains a target attitude and advances it through the same steering
input. Velocity/hover modes apply bounded velocity feedback and local weight
compensation. Altitude mode adds a bounded vertical target velocity from a retained
or explicitly supplied altitude. An explicit altitude command replaces the
retained setpoint until the assistance mode changes or is cancelled; releasing
that command does not silently return to the mode-entry altitude. All assistance uses forces or torque. Hover
holds velocity, not position: wind and transients may cause finite accumulated
drift, which the physical five-minute witness records rather than conceals.

The optional flight-profile field `assistance_scale` is bounded to 0–1 and
defaults to 1. Existing saved profiles without the field remain valid. It scales
both optional stabilisation torque and optional translation assistance before
the shared final force/torque envelopes. Zero disables those contributions while
preserving direct thrust, steering, passive damping and aerodynamic forces.
Controller gains such as `assist_strength` retain their established aircraft
values. Receipts expose the selected `assistance_scale`; the effective
`assistance_control_scale` also includes pressure and structural authority where
applicable. The actual disturbed-glide witness checks that zero matches manual
flight exactly and half strength gives an intermediate physical response.

The explicit `glide` assistance mode retains the same attitude target and applies
only torque. It works with the Glide switch or a failed engine, but still needs
available native controls. Its pressure factor is
`clamp(density * airspeed^2 / 80^2, 0, 1)`, multiplied by native control authority
and the owner's assistance scale;
zero relative airspeed, vacuum or a severed control linkage gives no assistance.
The 80-cells/s reference is an authored game parameter, not a calibrated aircraft
control-surface law. This mode creates no extra lift, thrust or altitude-hold
force. Existing assistance modes and the manual reference retain their original
behavior. Receipts expose `assistance_control_scale` separately from the available
structural authority.

`continuation_state()` exports a versioned seven-field actuator value containing
smoothed throttle, active boost duration, boost cooldown, assistance mode and
the retained angle/altitude targets. `validate_continuation(value, profile)` and
`restore_continuation(value)` reject unknown fields, nonfinite numbers, profile
envelope violations and cooldown preceding active boost. A refused restore
preserves all accepted actuator state. Held controls and solver internals are
never exported; the boost edge detector starts released. Existing `cancel()`
still clears all response/targets. The application decides which save or explicit
structural reconstruction may retain continuation and which manual replacement
starts fresh. The pure model's JSON-roundtrip witness establishes identical
released-input force continuation; combined application persistence remains a
separate qualification gate.

## Sparse analytic atmosphere

The configuration has uniform density and wind, an altitude density scale height,
altitude shear, gusts, reproducible spatial/time-varying turbulence, and up to 16
elliptical regions. Each region supplies local wind, an updraft or downdraft and
an effective density multiplier. A smooth compact spatial weight reaches zero
with zero slope at each ellipse boundary. Density is capped to 0–4 authored
units; the final wind vector is capped to 320 cells/s. Returned thermal, regional,
gust and turbulence components describe the contributions before the final wind
cap. The sampled final `wind` is the actual mechanical input.

The atmosphere samples semantic time rather than render-frame count and has no
mutable RNG stream. Identical configuration, seed, position and time give
identical same-host values. The two sine/cosine turbulence waves are an authored
field, not resolved fluid turbulence or a temperature simulation. A declared
thermal is not evidence of automatic thermodynamic coupling to a fire.

Presets are `clear`, `crosswind`, `gusts`, `thermals`, `storm`, and `shear`.
No dense 8-million-cell atmospheric array is allocated. The analytic representation
was selected for its bounded regional work and measured microsecond-scale sampling.
Actual native smoke, weather particles, exhaust and water interactions belong to
the environment/material transfer owners, not this field sampler. Density affects
aerodynamic forces and never changes the body's inertial mass.

## Qualification and remaining gates

The [flight evidence record](../research/pixelflyers/evidence/flight/README.md)
separates helper invariants from actual retained-Rapier motion. It includes
independent force/torque and gravity oracles, common-start flight-model comparison,
unpowered glide, updraft interaction, airbrake response, one-cell-wall CCD at
1000 cells/s, and a 300-second actual physics run. Native witnesses add live wing
removal, actual collider/mass/COM/inertia updates, surviving material velocity,
native World cargo transfer, modular replay rejection and mixed debris ACKs.
Force-only route calibration supplies measured inputs for integrated traversal.
These Linux-host results have pinned source/runtime identities. They do not
establish rendered large-world throughput, combined aircraft lifecycle, Windows
packaging or physical TITAN RTX playability. Those remain integrated mission gates.

The Aerogenesis II force suite retains the original uniform-flow cases and adds
independent per-surface wind/density, rotating-point velocity, regional linkage
and attached-skin drag oracles. The actual Rapier suite compares the same rotating
aircraft in centre-sampled and spatially sampled shear, checks the resulting
trajectory difference, and verifies each applied velocity/rotation increment
against `F * dt / mass` and `torque * dt / inertia`. This is evidence of actual
local-air force integration, not a calibrated flight-handling claim.
The [2 December specialist receipt](../research/pixelflyers/evidence/flight/aerogenesis-002-alpha-development.json)
records the exact source/runtime overlay, all four passing lane results, measured
trajectories, unchanged catalogue regressions and retained negative findings.

The native material-flight suite also flies the stock ZEPHYR airframe/profile
through matched calm, finite propagated gust, coherent thermal and downdraft
fields using the same local-surface seam. All cases use zero propulsion and zero
translation assistance. It checks distinct surface wind samples, the thermal and
downdraft altitude consequences, finite gust retirement and continued physical
trajectory effects. Headwind and tailwind cases start at the same air-relative
velocity and check ground displacement against the independent `wind * time`
oracle while retaining matched pitch and air-relative response. A high-incidence
stall fixture compares a held attitude target with a bounded nose-down command:
both can naturally recover, while the command hastens attached flow and improves
forward glide in that specimen. Initial motion is the only kinematic setup.
The [handling addendum](../research/pixelflyers/evidence/flight/aerogenesis-002-handling-addendum.json)
records those results and the user-adjustable assistance-strength witness.
The ordinary-rig sampler fixture separately checks actual COM sampling after
ballast and native wing changes, per-surface rotational velocity, the lumped COM
policy, the thrust-only model and the resulting real Rapier force increment.
Separate native edits exercise linkage loss with retained
tail material, root loss with an attached skin bridge, partial/full propulsion
loss and progressive recoverable wing damage. Those fixtures preserve removed
cells in the native outbox and qualify reconstruction of functional observations.
They do not qualify native terrain contacts, fragment adoption or owner flight
feel, which remain the combined host's gates.

`test_glider_launch.gd` separately opens the ordinary production launcher with
`--pixelflyers --pixelflyers-environment=thermal_frontier --pixelflyers-aircraft=pxf_zephyr`.
It checks the full 8192×1024 World, stock unpowered ZEPHYR, authored initial
airspeed and all ten catalogue identities, then flies 360 ordinary coupled steps
through the first thermal. The owner-facing controls subsequently select half
assistance for 120 steps and manual for 60. Both changes retain physical motion
and the shared weather clock; manual removes optional stabilization. This
[development witness](../research/pixelflyers/evidence/flight/aerogenesis-002-ordinary-glider-launch.json)
binds unchanged source and runtime hashes at both ends. It overrides OS focus
for headless execution only, preserves native terrain work and joins both
launcher owners on teardown. It is separate from rendered and physical Windows
acceptance.
