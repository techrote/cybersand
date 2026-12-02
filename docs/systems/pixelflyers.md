---
title: PixelFlyers runtime and authoring
status: Current
document-kind: contract
scope: Additive aircraft architecture, material and force ownership, admission and persistence contracts
canonical-for: [pixelflyers-runtime]
last-reviewed: 2026-12-01
related-documents: [../operations/pixelflyers-programme.md, workbench-actor-composition.md, ../architecture/rigid-body-and-cellular-coupling.md, pixelflyers-flight.md, pixelflyers-logistics.md, pixelflyers-hydromechanics.md, pixelflyers-mass-properties.md]
---

# PixelFlyers runtime and authoring

PixelFlyers adds material-backed aircraft to the existing Workbench and physical
session. The implementation is on the principal integration branch and remains
**Draft/HOLD pending owner physical Windows evaluation**. Individual evidence
records qualify only their recorded source, engine, runtime and workload.

## Ownership and composition

| Owner | Responsibility |
|---|---|
| Workbench / native worker | Mutable World, cellular reactions, actual material transfer and immutable publications |
| Physical actor session | Rapier bodies, existing semantic step, shared weather advancement, input leases and teardown |
| Shared weather object | Continuous local field samples, bounded transported cloud/plume state; no native material ownership |
| Aircraft rig | Bounded forces, aircraft resources, accepted material receipts and published observation |
| Native aircraft structure | Local material cells, exact occupancy, connectivity, mass properties, collider decomposition and removed-material outbox |
| Aircraft catalogue | Versioned immutable archetype defaults and validated persistent state |
| Flight Lab | Real runtime controls, copied observations and bounded explicit recording |

Configuration, persistent material/mechanical state, held input, runtime handles
and telemetry remain distinct. The old flyer fleet and its 4LY control schema
retain their implementation. PixelFlyers uses the same completed-body publication,
native body masks, camera mapping and material presentation boundary.

## Force semantics

Thrust, lumped aerodynamics and distributed surfaces share one force evaluator.
Units are authored game mass, cells and seconds. Atmospheric density is an
effective aerodynamic scalar independent of inertial mass. The current sparse
analytic fields support density falloff, regional wind, shear, seeded gusts,
thermals and donor terrain-flow approximations without allocating a dense
atmospheric field across the World. Ordinary flight uses one
[shared weather owner](pixelflyers-weather.md), advanced only after completed
coupled physical steps. Distributed surfaces sample at their actual world
application points, with angular point velocity relative to the current COM.
Spatial wind is applied once through air-relative force evaluation.

The physical owner applies force and torque for the existing Rapier step. Pump
and Unweight add a bounded effective-gravity correction; they do not change global
gravity or inertial mass. Both together are neutral. Brace, assistance, Boost,
airbrake, flaps and trim act through bounded force parameters. Focus loss, pause,
lease expiry, reset, destruction and teardown revoke transient input.

The models are planar game approximations. They do not represent independent
three-dimensional roll/yaw, sideslip or resolved vortices. Lift and stall curves
are inspectable experimental mechanics, not flight-training aerodynamics.

## Material geometry and exact mass

Native structure stores at most 4,096 cells in a bounded local grid. Occupancy is
decomposed into at most 128 exact rectangle proxies per aircraft. Unsupported
geometry is refused transactionally; an enclosing rectangle is never substituted
and advertised as exact. Geometry revisions cache mass, centre of mass, inertia,
region availability, connectivity and collider rectangles.

Authored regions modify distributed aerodynamic area and force application using
remaining material. Detached connected regions can become independent native
material-backed actors with inherited point velocity and angular velocity.
Extraction is bounded by actor, body and proxy capacity. Unextracted material
retains its owner. Aerogenesis II adds [authored support and control-linkage
topology](pixelflyers-structural-support.md) within that same native material owner;
version-one imports retain their historical occupancy semantics.

Ballast is a real four-by-four material mass at its authored rack. Composition
uses the same local centre and inertia as eventual detachment. Drop Weight must
preserve total mass and linear/angular momentum at the transfer boundary; it
refuses parent overlap, existing physical obstacles, canvas violations or lack
of capacity. Aerodynamic trim and actual ballast redistribution are separate
operations. Inert released ballast uses body drag without an invented wing.

Explicit custom mass/COM/inertia use the narrow pinned-backend synchronization
described in [the mass-property contract](pixelflyers-mass-properties.md).
Creation, accepted cargo changes and thaw restore solver properties before a
nonzero impulse. The strict witnesses measure physical velocity deltas, not only
cached inverse values. No extra timestep, pose correction or artificial impulse
is introduced by synchronization.

## Transfer, reactions and reconstruction

The cellular worker alone transfers payload to or from actual World cells.
Receipts carry session/sample identity. Accepted writes and readback reduce
onboard inventory; occupied destinations retain it. Collection removes only an
eligible whole material cell before crediting inventory. Removed aircraft material
remains in an explicit bounded outbox until acknowledged. Exhaust is a separately
bounded source and is not described as conserved cargo.

Payload changes update actual mass, centre of mass and inertia. The COM change
preserves the existing rigid velocity field. World cells do not carry an
equivalent continuous momentum state, so total rigid-plus-cellular momentum
conservation is not claimed for dispensing.

Environmental structural reactions are opt-in. The worker supplies bounded,
copied contact samples; the native aircraft structure previews existing
source-preserving reaction rules. The acknowledged pause transaction applies
each sampled aircraft cell at most once, reconstructs changed geometry and
publishes a new physical owner. It does not access the mutable World from the
main thread. ICARUS includes a documented GypsumBoard wing region for fictional
Fire-reaction experiments. This is not a continuous aircraft thermal solver.

A breached material compartment can request actual inventory leakage through
the normal bounded transfer owner. No damage health percentage substitutes for
material state. Lab repair, refill, replacement and reset are explicit authoring
sources or sinks and remain separate from normal conservation ledgers.

Force-only retuning uses the accepted pause boundary and preserves the World,
body identity, local geometry and cargo. Mass, structural geometry, base gravity
and incompatible changes use the retained-World reconstruction transaction.
Every reconstruction advances identity and invalidates stale receipts.

## Water and ground interaction

Aircraft collide through actual Rapier bodies with local shape CCD and native
terrain ownership. Existing sweep and collider budgets remain explicit; large
worlds do not excuse missing collision work.

PELICAN opts into bounded native Water buoyancy and resistance computed from
actual fluid occupancy and its exact current material rectangles. The shared
response owner applies the resulting wrench once. Broad material floats form a
stable controlled witness. Conventional seaplane takeoff, articulated landing
wheels, resolved flooding and sloshing remain separate future qualifications.

## Worlds, controls and measurements

Eleven authored environments and eight selectable canvas sizes use actual
Workbench material edits. User-facing dimensions are height by width; native
extent vectors are width by height. Principal worlds are 1,024 high by 8,192 wide
and 2,048 high by 4,096 wide. The 2,048 by 8,192 stretch canvas is not a performance
guarantee. Physics relevance remains independent of camera visibility.

Flight Lab exposes the runtime configuration, material actions and bounded
reproducible experiment presets. Presets are apparatus, not claims that an
experiment succeeded. Measured observations include kinematics, forces, geometry,
mass, payload, accepted Water components, existing bridge/native durations,
collider counts and material block activity when available. Raw native Water
components and response scaling are labeled separately. Godot allocator bytes
are not process RSS. Render FPS is not semantic simulation throughput.

Recording is explicit and bounded to 1,024 observations and a four-megabyte export.
Session replacement stops a segment. Missing measurements stay missing; no
invented sample fills a gap. A sparse overlay and velocity-aware camera use the
same accepted physical and material publications as ordinary Workbench.
Compact Flight view keeps ordinary flying controls, instruments and the Lab
available while hiding painting/composition rows. Workbench view restores those
rows. Direct evaluator launchers select substantial expeditions in this same
application. Thermal Frontier's navigation markers derive from its admitted
thermal/downdraft primitives, not unrelated decoration.

## Persistence and lifecycle

Ordinary Workbench save retains authored-start semantics. The Lab's flight
snapshot waits for native pause acknowledgement, captures evolved material IDs,
then persists aircraft configuration, local cells, ledgers, cargo, atmosphere,
rigid motion and relevant resources. Aerogenesis II also preserves authored
support topology, bounded actuator targets, shared semantic weather time and the
supported active cloud/plume region. Retired distant weather state is not saved.
Transient held controls are excluded.
The inherited World file stores material identities, not fractional fluid
quantity, overfill, airborne parcels, cell velocity, pressure, temperature,
reaction timers or solver history. Water IDs restart at the selected policy's
initial quantity on reopen. Aircraft inventory accounting is retained, but this
file format does not conserve the complete World fluid quantity across reopen
and does not provide bit-identical replay.

Reset, replacement, fragmentation and reopening retire the old session and its
bodies, colliders, observations and sample authority. Bounded populations and
outboxes refuse excess work instead of silently discarding material. Diagnostics,
qualification records and exact Windows package identity are linked from the
[programme ledger](../operations/pixelflyers-programme.md) and
[owner guide](../operations/pixelflyers-evaluation.md).
