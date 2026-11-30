---
title: PixelFlyers runtime and authoring
status: Planned
document-kind: contract
scope: Additive aircraft architecture, material and force ownership, admission and persistence contracts
canonical-for: [pixelflyers-runtime]
last-reviewed: 2026-11-30
related-documents: [../operations/pixelflyers-programme.md, workbench-actor-composition.md, ../architecture/rigid-body-and-cellular-coupling.md]
---

# PixelFlyers runtime and authoring

This page records the active implementation contract. Runtime-qualified portions
are promoted individually as evidence is produced; this initial registration does
not claim implementation completion.

## Shared owners

Workbench owns the cellular World, native worker, camera and immutable presentation.
The physical session owns Rapier bodies. An additive aircraft rig supplies bounded
forces to that session and uses the same body mask publication. The old flyer fleet
and 4LY controllers retain their control schemas and implementation.

Aircraft configuration, persistent material/mechanical state, held controls and
telemetry are separate. Native aircraft structure owns material IDs. GDScript
receives copied occupancy, mass, centre of mass, inertia and collider rectangles.
The structure cache updates on geometry revision, not every physics step.

## Forces and fidelity

Thrust, lumped aerodynamics and distributed surfaces share one force evaluator.
Units are authored game mass, cells and seconds. Atmospheric density is an
effective aerodynamic scalar, independent of inertial mass. Analytic regional wind,
shear, gusts and thermals are bounded and deterministic for seed/position/time.
The model is planar: it does not claim independent roll/yaw or three-dimensional
vortices. Lift/stall approximations are experimental game mechanics.

The physical owner applies constant force and torque for one existing Rapier host
step and clears them afterward. Pump/Unweight change effective loading through a
force correction; they never change global gravity or inertial mass. Input leases,
focus loss, pause, reset and teardown revoke transient controls.

## Geometry and transfer

Exact aircraft occupancy decomposes into a bounded rectangle set. Excess capacity
is an explicit refusal, never an enclosing hull silently used as exact geometry.
Structural editing initially uses the existing retained-World reconstruction
transaction, which changes session/epoch and binds the new shapes and native masks
together. Detached material retains an owner until a transfer is acknowledged.

The cellular worker owns payload transfer into the World. Accepted sample identity
and copied receipts prevent duplicate releases; occupied destinations retain cargo.
Main-thread aircraft mass changes only from acknowledged inventory. The final
implementation ledger must state any unsupported transfer or reaction explicitly.

## Persistence and evaluation

Ordinary Workbench save is an authored-start contract, not exact simulation replay.
Aircraft configuration/material state and resources require explicit versioned
fields; held controls are never saved. A separate live-environment capture must
reuse the native storage transaction rather than reconstructing evolved materials
from initial paint. The owner guide will distinguish these routes.

