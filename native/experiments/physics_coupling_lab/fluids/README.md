# Fluid coupling experiments

PHYSICS-COUPLING-LAB-001 fluid lane. **Research / Draft-HOLD.** These files do
not change Water, the Rapier bridge, production scheduling or Pixelboats. The
source baseline inspected is `2e8d81dd9510657e537e52a6e9e493e9576bf89c`.

## Experiments and boundaries

`main.cpp` links the real native World and emits JSONL. The common lab runner
records compiler, exact source inputs, executable hashes and repeated results.
The executable benchmarks by default and accepts `--no-benchmark` and `--trace`.
The trace is 300 actual reference-trajectory samples, suitable for plotting.
No graphical application,
Rapier simulation or physical Windows test is implied by its timings.

| Arm | What it actually exercises | Boundary |
|---|---|---|
| Interior occupancy, 4/16/64 points | Authoritative native Water samples under a rectangle | A retained negative buoyancy control: overlap is not immersion |
| Exterior columns + clipped envelope | At most 128 local native reads, two observed surface heights, constant-size polygon clipping, buoyancy and 1/4/16-site drag | A connected, vented, column-supported surface is an explicit fixture premise |
| Cleared native footprint | 80 complete Water cells moved to a separate collection pocket; 24 native ticks; quantity ledger and authority scan | Controlled owner relocation tests accounting, not a physical ejection path |
| Container/breach roundtrip | Serialized native FreeMass debit/credit plus exact finite container ledger | Public native writes are booked as ExternalEdit; this is not a hidden production sidecar |
| Neutral float / flooded mass | Semi-implicit reference body, explicit prescribed plane, 60/30/15/7.5 Hz coupling | No Rapier, no dynamically coupled native free surface, no SI calibration |
| Current and drag | Explicit imposed current, body point velocities and aggregate translation/rotation energy stop clamp | Current is not fabricated from Water quantity or viscosity |

The buoyancy arm computes a force from displaced envelope area and its centroid.
The area is exact for the sampled plane and one rectangle; those representations
are approximations of the environment and a hollow or compound hull. A partial
top Water cell uses a declared bottom-filled interpretation. Overfill never
multiplies geometric volume. The exterior sampler refuses missing dry boundaries,
fragmented columns, blocked columns, excessive slope and exhausted read budgets.
It cannot discover hydraulic connectivity from two columns.

The reference force model books buoyancy against a **prescribed environment
reservoir**. Its impulse ledger is explicit, but it does not give the native
Water equal-and-opposite momentum or claim closed-system momentum conservation.
The container arm preserves exact quantity and declares its ownership boundary;
container momentum, internal sloshing and changing centre of mass are not modeled.

## Source evidence and failed approaches

- `native/src/world.cpp`, `World::liquid_mass`: returns zero under transient body
  masks. `stored_material` plus `stored_state_a` are required to inspect stored
  Water, including masked overlap. `get` and display projections are unsuitable.
- `native/src/world_pressure.inc`, `World::water_quantity`: includes visible
  Water and pressure overfill, including masked cells. Quantity is not volume.
- `native/src/world.cpp`, `World::relocate_stored_cell`: transfers complete stored
  payloads into Empty unmasked destinations; its caller owns path admissibility.
- `native/src/world.cpp`, `World::set_cell_state`: enforces whole-cell/Water state
  domains, refuses live masked writes and books native quantity transitions.
- `native/include/cybersand/quantity_ledger.hpp`: external ownership crossings
  have an explicit ExternalEdit category. This lab balances it with its container.
- `godot/native_extension/cyber_native_cell_world.cpp`,
  `accumulate_boundary_pressure`: current local density/Water-scaled boundary
  impulses are not a hydrostatic depth field or calibrated buoyancy contract.
- `docs/systems/water-design.md`: native FreeMass has conserved fractional mass;
  it has no persistent lateral velocity. Other solver families remain distinct.

**Rejected control:** using water sampled inside a body as displaced volume.
After a successful displacement clears the footprint, the native stored overlap
is zero while the body remains immersed. The external-surface arm still sees its
80-cell immersed envelope. Using `liquid_mass` makes this failure occur as soon
as the mask is installed, even before displacement.

**Rejected interpretation:** using Water overfill as extra geometric occupancy.
A cell with four full-cell quanta cannot occupy four geometric cells. Overfill
belongs to the quantity/pressure owner, and only capped occupancy enters geometry.

**Refused domain:** assuming every local Water patch is a hydrostatic plane.
Deep columns with no observed free surface, falling/disconnected columns,
overhangs, opposed liquid regions and steep surfaces need another representation.
Refusals are retained as information. They do not authorize a larger scan.

## Small handoff to the synthesis team

The successful restricted arm needs a copied body envelope and centre of mass;
body linear/angular velocity, mass/inertia and sample identity; local surface
height/normal with an explicit validity domain; density; optional known current;
and a timestep/budget. It returns immersed area, centre of buoyancy, a bounded
wrench, observation counters and refusal/cap outcomes. It reads no whole-world
copy and creates no cellular collider.

**Rejected control:** concentrating drag only at the submerged centroid. A fully
submerged symmetric rotating body has its centroid at its centre of mass, so that
one point has no rotational velocity and returns zero drag torque. Four clipped
subareas recover a negative torque using the same native surface observation;
sixteen are retained as a cost/convergence arm. The unclamped full-rectangle
linear-drag moment oracle checks 25% torque underestimation with four sites and
6.25% with sixteen; one centroid underestimates it by 100%. Fifty drag-only combined-motion
cases check that the aggregate clamp does not increase kinetic energy in the
uniform-current reference frame. Independently stopping each drag site can
over-damp their combined body response, so the clamp acts on the summed wrench.

Fluid occupancy, fluid quantity and displaced volume must remain different
fields. A container transition needs capacity, a serialized transfer result,
source/destination ownership and an exact pending/refused quantity. The synthesis
mission should decide whether production already exposes an adequate local
surface/head field and how its freshness is tied to body samples. These
experiments establish requirements and negative controls, not that decision.

The native reads cannot establish global water support or hydraulic connectivity.
Flooding's trajectory is specifically a ballast-mass proxy: it does not model
open-cavity hydrodynamics, internal centre of mass or a sloshing fluid inertia.
Adding more drag sites does not fix a bad external-surface premise.
This prototype assumes the rectangle's geometric centre is its centre of mass
and derives uniform-rectangle inertia from mass and extent. Asymmetric payload
inertia is another future input, not something these specimens have qualified.

### Development qualification and retained interruption

On 1 December 2026, `coupling-fluid-development-001` completed two native-linked
runs with equal semantic output. During subsequent changes the workspace filled
and an edit was briefly truncated; the header was restored. The retained
`coupling-fluid-development-002` attempt failed at compilation with
`g++: fatal error: Killed signal terminated program cc1plus`, followed by executor
unavailability. It is not a passing run or an adjudicated source failure.

After recovery, `coupling-fluid-development-003` passed both executions with
13,047 checks and equal semantic rows, including distributed drag. The benchmark
subsequently gained nonzero linear/angular velocities; use the final aggregate
receipt's exact inputs for delivery qualification and timing, not this earlier
development result. CPU figures exclude native stepping, rigid integration,
rendering, global discovery, container transactions and solver scheduling.

`coupling-fluid-development-004` then passed two executions with 13,049 checks
and equal semantic rows, including the moving-body benchmark inputs and analytic
rotational-drag oracle. Its 64-body, four-site arm measured 96.953 microseconds
p50 and 152.705 microseconds p95 for the batch; the sixteen-site arm measured
175.258/245.452 microseconds. These are development host observations, not a
frame budget or target-machine claim. The final aggregate receipt remains the
delivery authority.
