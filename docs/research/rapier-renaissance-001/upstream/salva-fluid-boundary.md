---
title: Salva source comparison and fluid integration boundary
status: Current
document-kind: research
scope: Draft/HOLD source assessment of Salva 0.10.0 to 0.11.0 and addon 0.36.1
canonical-for:
  - rapier-renaissance-001-salva
last-reviewed: 2026-11-30
related-documents:
  - README.md
  - soft-bodies.md
---

# Salva and the fluid integration boundary

Salva 0.11.0 is a dependency compatibility update over 0.10.0, with **identical
simulation source**. Both tags have `src` tree
`bf4b8723b31c9477442358bd9ce34d233074d66c`. The complete change comprises the
changelog, four dimensional/precision package manifests and two example manifests.
This does not imply identical execution: the Rapier/Parry/glam dependencies and
Godot wrapper changed. It means that solver improvements should not be credited
to a Salva source rewrite in this interval.
[Retained Git comparison](../../../audits/2026-11-30-rapier-renaissance-001/upstream/salva-source-comparison.json),
[0.11.0 package dependencies](https://github.com/dimforge/salva/blob/3a99a932ffee3db15de8f0b8d326fe295721fcaf/build/salva2d/Cargo.toml#L24-L57).

## What is available, and where

| Capability | Salva core | Godot addon 0.36.1 | CyberSand disposition |
|---|---|---|---|
| Particle fluids in 2D/3D and f32/f64 | Separate package/feature variants. | Four dependency combinations; release targets have their own narrower matrix. | Available technology, not a replacement for native cell authority. |
| Pressure solve | DFSPH and IISPH implementations; custom `PressureSolver` through construction. | Creates the default DFSPH pipeline. No corresponding IISPH selection or DFSPH iteration-setting Godot method was found in the inspected public wrapper. | Solver choice/settings are plausible modest wrapper extensions, followed by validation. |
| Particle operations | Fluid/boundary sets, positions, velocities, accelerations, density and interactions. | Public `#[func]` methods create fluids, set/add/delete particles, read arrays and query particles in a ball/AABB. | The accepted-main script inventory contains no calls to these Salva fluid APIs. |
| Nonpressure effects | Artificial, XSPH and DFSPH viscosity; Akinci, He and WCSPH surface tension; Becker elasticity. | Resource types dispatch to those effects. | Existing addon capability; no evidence that CyberSand invokes it. |
| Rigid coupling | Samples collider boundaries, reads parent rigid velocity, transfers particle forces as rigid impulses. | Registers solid colliders with dynamic contact sampling. | A distinct path from CyberSand's native particle/cell-to-rigid coupling. |
| New Rapier soft bodies | No `SoftBodySet` argument or particle-attachment transfer in the Rapier coupling implementation. | The addon initializes an empty Rapier soft-body set and supplies no public creation surface. | New two-way soft-body/fluid coupling requires design and substantial work. |
| Save/replay | No serde implementation for the Salva world/solver graph in these tags. | Rigid `PhysicsObjects` serialization is separate from `FluidsPipeline`. | Do not interpret addon space export as complete fluid persistence. |

Primary implementation anchors:
[solver construction](https://github.com/dimforge/salva/blob/3a99a932ffee3db15de8f0b8d326fe295721fcaf/src/integrations/rapier/fluids_pipeline.rs#L46-L151),
[effect dispatch](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/fluids/rapier_fluid.rs#L168-L229),
[Godot fluid methods](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/servers/rapier_physics_server_extra.rs#L617-L837),
[accepted-main lexical inventory](../../../audits/2026-11-30-rapier-renaissance-001/physics-api-main.json).
The inventory covers 17 scripts including diagnostics; it is not a runtime profile.

## Solver controls and timestep meaning

The default DFSPH settings have minimum/maximum pressure iterations 1/50, density
error 0.05, minimum/maximum divergence iterations 1/50 and divergence error 0.1.
These values are solver-specific tolerances, not global guarantees about visible
fluid compressibility or conservation. `dfsph_parameters` and
`set_dfsph_parameters` already exist in the core pipeline and return absence/false
when the selected pressure solver is not DFSPH. DFSPH **pressure** and the separately
selectable DFSPH **viscosity effect** must not be conflated.
[Parameters](https://github.com/dimforge/salva/blob/3a99a932ffee3db15de8f0b8d326fe295721fcaf/src/solver/pressure/dfsph_solver.rs#L16-L43),
[parameter access](https://github.com/dimforge/salva/blob/3a99a932ffee3db15de8f0b8d326fe295721fcaf/src/integrations/rapier/fluids_pipeline.rs#L123-L131).

The timestep manager contains CFL-related fields and a velocity-based formula,
but its effective `compute_substep` returns the **entire requested step**. The
adaptive calculation is commented out. The outer fluid loop therefore must not be
presented as evidence of working adaptive CFL substepping. An application wanting
smaller fluid steps must explicitly define and validate that schedule; copying the
names of dormant controls does not enable it.
[Effective timestep implementation](https://github.com/dimforge/salva/blob/3a99a932ffee3db15de8f0b8d326fe295721fcaf/src/timestep_manager.rs#L74-L94),
[world loop](https://github.com/dimforge/salva/blob/3a99a932ffee3db15de8f0b8d326fe295721fcaf/src/liquid_world.rs#L84-L170).

Particle radius and smoothing factor set the kernel radius as twice their product.
The addon exposes radius, smoothing factor and boundary-force coefficient as
project settings; radius and smoothing are clamped above machine epsilon. These
parameters affect particle support and boundary coupling, so changing them is a
physical-resolution change as well as a performance choice.
[World construction](https://github.com/dimforge/salva/blob/3a99a932ffee3db15de8f0b8d326fe295721fcaf/src/liquid_world.rs#L35-L64),
[addon settings](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/servers/rapier_project_settings.rs#L425-L437).

## Boundary coupling and the new deformable solver

Salva's Rapier interface accepts `ColliderSet` and mutable `RigidBodySet`. Boundary
positions follow collider geometry, and their velocities come from the collider's
parent rigid body. Force transmission applies `force × fluid_dt × coefficient`
as an impulse at each sampled world position on that parent. Dynamic parents
receive reaction impulses; fixed or kinematic parents do not become freely moving
because a fluid pushes on them.
[Boundary motion](https://github.com/dimforge/salva/blob/3a99a932ffee3db15de8f0b8d326fe295721fcaf/src/integrations/rapier/fluids_pipeline.rs#L241-L369),
[force transmission](https://github.com/dimforge/salva/blob/3a99a932ffee3db15de8f0b8d326fe295721fcaf/src/integrations/rapier/fluids_pipeline.rs#L373-L408).

There are two sampling policies: a supplied set of collider-local points and
contact-driven sampling near fluid particles. The addon selects contact-driven
sampling when registering each solid collider. Its modern compound changes must
therefore preserve **fluid boundary registrations** as well as rigid collision and
query geometry. The all-33-commit atlas records the explicit compound-boundary fix;
it is not evidence that every future compound mutation is qualified.
[Sampling contract](https://github.com/dimforge/salva/blob/3a99a932ffee3db15de8f0b8d326fe295721fcaf/src/integrations/rapier/fluids_pipeline.rs#L154-L163),
[addon registration](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/rapier_wrapper/collider.rs#L251-L273),
[commit atlas](addon-commit-atlas.md).

The README's broad coupling language is insufficient to establish integration
with Rapier 0.36's new deformable bodies. This source path neither obtains soft
particle velocities nor distributes reaction forces to them. A deformable
collider can provide changing geometry, but that alone does not create a
momentum-conserving deformable coupling. A future adapter would need point-to-soft
particle interpolation, its force transpose, consistent units and timing, and
remapping after tearing/cutting. This is an inference about the missing integration
contract, grounded in the actual rigid-only arguments and force destination.

Salva's Becker elasticity effect is another existing form of particle elasticity.
It stores rest positions/neighbors, rotations, deformation gradients and stress,
with Young's modulus, Poisson ratio and optional nonlinear strain. Those fields
should not be relabeled as the new Rapier rope/cloth/FEM/tearing system. The source
also rebuilds its rest data when particle count changes; inserting/deleting fluid
particles is therefore not automatically a material-preserving cutting operation.
[Elasticity state and initialization](https://github.com/dimforge/salva/blob/3a99a932ffee3db15de8f0b8d326fe295721fcaf/src/solver/elasticity/becker2009_elasticity.rs#L39-L100),
[Rapier deformable assessment](soft-bodies.md).

## Stage order, worker pools and persistence

The addon completes the rigid physics step first, then advances Salva using the
same external `dt`. Salva's reaction impulses consequently update rigid velocities
after that rigid integration. A tightly coupled combined solve or same-step rigid
position correction should not be assumed. Any proposed multi-rate/native
integration must state when geometry, velocities, fluid impulses and published
snapshots refer to the same simulation epoch.
[Addon step ordering](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/rapier_wrapper/physics_world.rs#L304-L353).

The addon's shared Rayon pool `install` encloses the rigid pipeline call, while
the subsequent Salva step lies outside that closure. When Salva's `parallel`
feature is active, its work uses the surrounding Rayon context, which may be the
global pool if the caller did not establish another one. Setting the addon's rigid
worker count therefore does not by itself constrain every fluid worker. In
addition, the `parallel` feature forwards to the f32 Salva packages but omits the
f64 packages. The f64 Rapier branches still receive their parallel feature. This
is an exact feature-graph distinction, not a measured performance result.
[Pool scope](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/rapier_wrapper/physics_world.rs#L306-L352),
[feature forwarding](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/Cargo.toml#L28-L36).

The addon serializes its `PhysicsObjects`, while `FluidsPipeline` is a separate
field on `PhysicsWorld`. Salva has no equivalent serde world snapshot in this
source interval. The addon's `world_reset_if_empty` also checks rigid bodies,
colliders and joints, then replaces the fluid pipeline with a newly constructed
one. It does not include fluid emptiness in that predicate. These facts justify
treating particle state, effects, couplings and solver history as a separate
persistence requirement; the retained fluid-import issue is an additional report,
not the proof of this source coverage.
[World fields](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/rapier_wrapper/physics_world.rs#L121-L159),
[separate pipeline](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/rapier_wrapper/physics_world.rs#L230-L235),
[reset predicate](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/rapier_wrapper/physics_world.rs#L840-L867).

## CyberSand use and research disposition

CyberSand's accepted bridge applies native coupling results through rigid-body
state changes and central impulses, including age attenuation and wake-up policy.
That code's word "fluid" describes native material coupling, not use of Salva's
public particle API. Introducing Salva would add another simulated representation
whose material authority, transfer rules and lifecycle must be explicit.
[Accepted bridge](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/rapier_physics_bridge.gd#L221-L270).

A modest extension could expose already-existing pressure parameters or bulk
fluid diagnostics with documented units and bounded copies. Selecting Salva as a
new material solver, coupling it to topology-changing deformables, or treating its
particles as a durable authoritative save format is substantial architecture work.
A fair future comparison should hold total mass, support radius, external step,
forcing, boundary motion, phase order and worker policy fixed; report density and
momentum errors alongside elapsed time; and include state restoration separately.
No retained comparative fluid runtime series in this dossier qualifies such an
integration or establishes that version 0.11 is faster or more accurate.
