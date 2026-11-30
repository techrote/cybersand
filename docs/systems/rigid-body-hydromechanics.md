---
title: Opt-in rigid-body hydromechanics
status: Current
document-kind: contract
scope: PIXELBOATS-001 branch implementation of bounded distributed buoyancy and wet-surface resistance; Draft/HOLD pending source qualification and owner evaluation
canonical-for: [rigid-body-hydromechanics]
last-reviewed: 2026-11-30
related-documents: [../architecture/rigid-body-and-cellular-coupling.md, physical-actor-rigs.md, ../operations/workbench-water-lab.md, ../architecture/wave-flow-v1.md]
---

# Opt-in rigid-body hydromechanics

## Status and ownership

PIXELBOATS-001 adds an opt-in hydromechanical response to ordinary Shared
Workbench physical actors. The motorboat selects it through its copied authored
definition. Other compatible Workbench bodies may opt in through their prepared
actor settings. Existing actors and production Water defaults retain their
previous behavior when that setting is absent. This source contract describes
the candidate implementation; qualification evidence and physical owner
acceptance are separate.

The native World remains the sole owner of Water and its quantity. Existing
rectangle masks, swept overlap reconciliation, bounded ejection and ballistic
spray retain their owners. Rapier retains each rigid body, mass and inertia. The
new solver returns copied force/torque observations through the existing
session, epoch, instance, generation and sample identity. It creates no cell
owner, separate ocean, physics space or direct-velocity movement path.

Source: [pure wrench model](../../native/include/cybersand/hydromechanics.hpp),
[native observations](../../godot/native_extension/workbench_hydromechanics.inc),
[prepared-owner admission](../../godot/native_extension/workbench_granular_coupling.inc),
and [main-thread response bridge](../../godot/scripts/workbench_physics_bridge.gd).

## Buoyancy and the displaced waterline

Each admitted rectangle contributes midpoint quadrature with exact area weights.
The native adapter reconstructs submerged fraction from Water immediately beside
the complete compound silhouette on each horizontal row. It interpolates the
two exterior gauges across the body and vertically between cell centres. A
gauge behind hard terrain or another body's mask contributes no inferred Water.
Masked, unresolved stored overlap cells never become buoyancy authority.

The lift impulse for a sample is `density × wet_area × gravity × sampled_dt`,
directed upward. Its moment is taken around the actual sampled centre of mass.
This gives distributed flotation, load-dependent draft, migration of the centre
of buoyancy, pitching and genuine instability without an upright target or
self-righting torque. Rotated shape samples move continuously through the
reconstructed waterline instead of switching whole pixel forces at once.

This is a local cross-section reconstruction. It is not an exact pressure field,
continuum fluid solve or universal submerged-volume oracle. A wave shorter than
the masked cross-section, a close wall, a narrow flooded cavity, and steep local
surface discontinuities can make the two-gauge approximation inaccurate. The
finite grid and existing ejection can raise the measured surface beside a body:
its initial post-ejection draft is not necessarily the authored pre-body level.

The first vessel is a **solid displacement hull** with six nonoverlapping
rectangles, 49 × 12 cells overall. Its uniform-density centroid and moment of
inertia are calculated from those same rectangles. The visible stepped keel,
stern and rising bow correspond to actual collision and native occupancy. The
cockpit styling supplies no interior compartment. Flooding, retained internal
cargo Water, trapped-air pressure, slosh loading and drainage are deferred.

## Relative resistance and water entry

Only exterior surfaces contribute resistance; shared rectangle seams are
excluded. Point velocity includes the body's linear motion and angular motion
about its centre of mass. Resistance uses that velocity relative to the
observed Water flow. Normal pressure combines a small linear term and a
quadratic speed term. Tangential skin resistance is smaller. A downward-facing
wet surface adds tunable quadratic entry resistance, so a hard landing has a
different deceleration and pitching response from a gentle entry.

The Wave family supplies retained face flux as an approximate horizontal flow
observation. Conversion uses the neighbouring Water quantity, `1/4096` flux
units, configured solver substeps and sampled body timestep; the inferred speed
is bounded at two cells per sampled timestep. Inertial Water supplies its native
q16 horizontal and vertical state. Current Water supplies zero retained-flow
velocity because that family exposes no comparable persistent velocity field.
All three may receive the same geometry-driven buoyancy and resistance, but
their wave and current mechanics remain different.

The total resistance impulse is limited to avoid overshooting the minimum
kinetic energy in the sampled mean-flow frame. Force and angular resistance
share this calculation; angular damping is not a stabilizing angle controller.
Nonuniform real flow can supply energy to a body. This approximation does not
establish exact energy or momentum conservation across the two solvers.

An additional numerical capacity limits a single hydromechanical result to a
cost of `mass × 32`, where cost is the greater of linear impulse and torque
divided by the body's radius of gyration. The receipt reports both the
resistance limiter and this capacity scale. Reported component impulses include
those scales and sum to the returned hydromechanical wrench. This capacity is
separate from drag, buoyancy density and the existing granular/contact budgets.

## Reciprocity, wakes and spray

The unchanged native material displacement path handles the moving hull's
occupancy. Optional ballistic spray remains actual booked Water transferred to
the existing bounded parcel owner. An opted-in hull also applies the bounded
horizontal Wave wake feedback owned by
[the Water driver adapter](../../godot/native_extension/water_driver_coupling.inc).
That feedback runs once during accepted coupling preparation, never in a
readback. It changes retained face flux without creating Water quantity.

The buoyancy/resistance readback itself is pure. Calling it twice neither spends
another impulse nor changes material state. Existing Workbench response
validation independently prevents duplicate, retired, stale or geometrically
incompatible packets from reaching Rapier. The generic legacy constant Water
boundary push is suppressed only for opted-in owners, whose Water response is
provided by this model; other materials and unopted bodies keep their previous
path. Bounded overlap reactions remain separately observable.

Wakes and body reactions are reciprocal approximations with finite per-sample
budgets, not an exact conservation proof. An ordinary liquid relocation, native
retained flux, a ballistic Water parcel and a presentation-only marking remain
different mechanisms.

## Controls and prepared settings

The boat is **Inlet Runner**, stable model ID `pixelboat_motor`, in the ordinary
Shared Workbench's Pixelboats family. It is not offered by legacy F5 hosts that
cannot publish compound hydromechanical geometry. The boat has no equipment,
passengers, artificial gyro, ground motor or automatic velocity clamp.

| Control | Physical effect |
| --- | --- |
| W / Up / Space | Slew forward body-axis throttle toward full thrust |
| A/D or Left/Right | Independent bounded anticlockwise/clockwise torque |
| S / Down | Slew toward reverse thrust; astern maximum is 55% of forward |
| Release | Slew throttle to zero, then coast through passive water resistance |
| Shift | 1.5× thrust boost; no boost of steering torque |
| Q / E | Trim the stern propulsor through ±12°, producing its real offset moment |
| Workbench/Pixelboats reset | Restore the prepared authored start through the ordinary owner replacement |

The propulsor uses a copied native 3 × 3 Water probe at its stern mounting point.
Only actual unmasked Water contributes to that probe. Dry air supplies no
propulsion. A stale probe expires after two controller advances. Cancelled
input immediately clears unconsumed force and torque without erasing momentum.
Forces are installed only for one ordinary Rapier step and then cleared.
A/D steering adds at most 3,200 model torque units independently of water
contact. This is an explicit player-actuated pitch assist, not an automatic
righting force. Neutral steering adds zero torque.

| Prepared setting | Default | Admitted range |
| --- | --- | --- |
| Effective Water density | 0.02 | 0.002–0.08 |
| Wet-surface drag multiplier | 1 | 0–4 |
| Entry resistance multiplier | 1 | 0–4 |
| Boat thrust multiplier | 1 | 0–3 |
| Throttle slew, per second | 2.4 | 0.25–10 |

The existing mass/inertia multipliers provide physical loading comparisons.
Hydromechanical coefficients and the probe mount are immutable within a native
prepared owner. A tuning change requires the existing fresh prepared-session
transaction; malformed, nonfinite or changed live profiles are refused.

## Capacity and observations

Existing compound admission allows at most eight nonoverlapping rectangles per
physical owner, each within the complete 128 × 128-cell shape envelope.
Overlapping rectangles are refused before response calculation, so quadrature
does not double-count their volume. A rotated admitted envelope spans less than
182 rows; the adapter provides 192 rows including interpolation guards. Each
rectangle uses at most 64 × 64 volume samples and 256 perimeter samples.
Workspace is fixed-size stack storage with no tick-time allocation in the pure
model. Godot dictionary publication follows the existing copied-results path.

The `hydromechanics` result identifies model
`displaced-volume/wet-surface-v1` and reports wet area, total solid area, wetted
surface, mean-flow proxy, buoyancy and resistance impulse/torque, capacity
scales, sample counts and propulsor wetness. It is consumed only with the
ordinary matching body response. A geometry/capacity refusal makes the complete
native response invalid rather than silently omitting one body's force.

Regression routes:
[standalone native mechanics](../../native/tests/test_hydromechanics.cpp),
[actual native/Rapier witnesses](../../godot/tests/test_pixelboats_hydromechanics.gd),
and [ordinary Workbench gameplay](../../godot/tests/test_pixelboats_workbench.gd).
Hosted execution and graphical evidence qualify their exact source/runtime and
conditions; the owner's Windows hardware experience remains the acceptance gate.
