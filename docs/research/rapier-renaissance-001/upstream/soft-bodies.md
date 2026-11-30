---
title: Deformable body capability and exposure map
status: Current
document-kind: research
scope: Draft/HOLD source assessment of Rapier0.36.1 and addon0.36.1; no material or backend selection
canonical-for:
  - rapier-renaissance-001-soft-body-exposure
last-reviewed: 2026-11-30
related-documents:
  - README.md
  - direct-c-api.md
---

# Deformable bodies: capability and exposure

Rapier 0.36.1 supplies particle-based deformable bodies solved with rigid bodies,
contacts and joints. The Godot addon does **not** expose that implementation as a
working soft-body system. It allocates an empty `SoftBodySet`, passes it through
steps and snapshots, supplies an empty tear-event handler, and retains no-op or
default-returning Godot soft-body server methods. Merely upgrading the addon cannot
create deformable ropes, cloth or membranes in CyberSand.
[Core module](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/dynamics/soft_body/mod.rs#L1-L25),
[addon world](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/rapier_wrapper/physics_world.rs#L120-L340),
[addon soft-body stubs](https://github.com/appsinacup/godot-rapier-physics/blob/7bd25b62de20078419f059e6a157df5ded350902/src/servers/rapier_physics_server_3d.rs#L550-L700).

The addon's existing rope **joint** constrains rigid bodies. A deformable rope has
particles, bending/stretching constraints, contact geometry and topology. Those
are different representations with different ownership and rendering obligations.

## Core constructors and dimensions

| Representation | Core support | Meaning and qualification |
|---|---|---|
| Rope | 2D and 3D | Neighbor structural edges and second-neighbor bending edges. A 2D polyline surface or 3D wire supplies collision geometry. |
| Arbitrary polyline | 2D | Vertices become particles; segments and bending neighbors are retained; shape matching is enabled. Closed contours can support area preservation. |
| Triangle-mesh body | 2D and 3D | Both dimensions have `trimesh`; 2D extracts a directed boundary, including holes, while 3D uses triangle surfaces and dihedral bending. No volumetric cells are added by this constructor. |
| Cloth and anisotropic cloth | 3D | Surface mesh with structural/shear/bending behavior; anisotropic constructor has separate warp, weft and shear softness. Not a 2D cloth constructor. |
| Cloth tube / hollow sphere | 3D | Surface representations; the sphere enables volume preservation. |
| Polygon / disk membrane | 2D | Closed boundary with structural/bending edges and area preservation. This is a useful membrane starting point, not native liquid pressure coupling. |
| Filled grid / cuboid | 2D grid, 3D cuboid | Triangle or tetrahedral cells with a boundary; the selected cell model determines material behavior. |
| Meshed volume / skinned volume | Both dimensions with needed meshing features | 2D filling needs the `std`/Parry triangulation path. Skinned visuals can retain fine features while collision remains limited by the coarse cells. |

The exact constructors and their feature guards are in
[soft_body_builder_shapes.rs](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/dynamics/soft_body/soft_body_builder/soft_body_builder_shapes.rs#L63-L205),
with [volumetric and 2D recipes](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/dynamics/soft_body/soft_body_builder/soft_body_builder_shapes.rs#L419-L602).
The constructor name alone is insufficient to infer dimension or collision fidelity.

## Material model and solver are separate choices

The default cell model preserves signed area/volume. Corotational and stable
Neo-Hookean models add elastic strain behavior parameterized by Young's modulus,
Poisson ratio and damping. A material coefficient matters only to the constraint
family or cell model that consumes it. Changing Young's modulus while selecting
the volume-only model is not a valid elastic-modulus experiment.
[Cell models](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/dynamics/soft_body/soft_body_elements.rs#L252-L269).

The default solver expresses elastic elements as constraints, warm-starts them,
and sweeps them by color with contacts and joints. Finite sweep counts leave
residual compliance and slower transmission of load through long bodies. The
optional `fem` feature supplies an implicit Euler elastic solve over the whole
body, with direct factorization for bounded sizes and conjugate-gradient fallback.
These are different numerical tradeoffs, not interchangeable labels for stiffness.
Upstream descriptions of robustness or relative cost are not CyberSand measurements.
[Solver variants](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/dynamics/soft_body/soft_body_elements.rs#L236-L249),
[FEM limits](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/dynamics/soft_body/soft_body_settings.rs#L51-L79).

The world also has deformable-specific contact stiffening, adaptive extra substeps,
strain resweeps and recovery controls. Default FEM iteration limits do not prove
convergence for a finely meshed stiff body. The cost and accuracy of each selected
combination must be measured with an independently specified physical comparison.
[World settings](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/dynamics/soft_body/soft_body_settings.rs#L15-L47).

## Plasticity, tearing and cutting

Cell plasticity changes the rest shape after yield, with creep rate and accumulated
plastic-deformation limits. Edge plasticity separately changes rest lengths, with
compression/stretch/both modes and a permanent-set bound. Deformation damping
pulls particle velocities toward best-fit rigid motion rather than damping all
translation equally. These mechanisms still need material calibration; their
parameters are not equivalent to CyberSand's cellular damage or fracture law.
[Material definitions](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/dynamics/soft_body/soft_body_material.rs#L9-L64).

Edges can tear on tensile strain or tensile force; supported elastic cells tear
on tensile strain. Volume-only cells do not use that cell tear criterion. Load
smoothing, interior-strength multipliers, per-edge resistance and minimum-piece
rules shape fracture propagation. The default material has no automatic tearing
or plastic yield. Elastic bending is not evidence of plasticity or tearing unless
those controls are enabled and their distinct outcomes observed.
[Tear controls and defaults](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/dynamics/soft_body/soft_body_material.rs#L65-L148).

Two bounds deserve careful interpretation. `max_tears_per_step` paces ordinary
edge tears, but edges above twice their threshold can tear regardless, so it is
not a hard total-work limit. `min_piece` counts mesh elements, not fixed physical
mass or area, and cuts are exempt. Both can change meaning with resolution. Core
support does not establish the engine's bounded-work and capacity contract.
[Limit semantics](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/dynamics/soft_body/soft_body_material.rs#L81-L101).

World-level cutting uses a segment in 2D or triangle in 3D and is documented as
splitting without removing material. Tearing/cutting returns topology-remapping
events. That intent is not a measured guarantee of every desired mass, momentum,
energy or pixel-authority invariant. Engine mapping, accounting and rendering must
consume the events explicitly.
[World tear/cut entry points](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/pipeline/physics_world.rs#L438-L534).

## Mass, force and impulse units

The builder's default particle mass is one. `mass(total)` distributes a chosen
total uniformly; `masses` supplies per-particle values. Rope thickness defaults to
half the segment spacing. Increasing resolution without overriding those defaults
can change both total mass and collision thickness, so it is not a clean solver
convergence comparison.
[Mass setters](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/dynamics/soft_body/soft_body_builder/soft_body_builder_settings.rs#L30-L56),
[rope thickness](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/dynamics/soft_body/soft_body_builder/soft_body_builder_shapes.rs#L179-L198).

Several names resemble rigid-body methods but have distinct documented units:

| Soft-body method | Source-defined operation | Consequence for an adapter |
|---|---|---|
| `add_force(F)` | Adds F to every particle's persistent force. | Aggregate applied force scales with the free-particle count. |
| `apply_impulse(v)` | Adds v directly to every free particle's velocity. | v is a velocity change, not a total physical impulse. |
| `apply_particle_impulse(i, I)` | Adds I divided by that particle's mass to velocity. | Physical impulse applied to one particle. |
| `apply_impulse_at_point(I, p, r)` | Applies weighted I separately to each selected free particle. | Total impulse is I times the sum of weights; it is not normalized. |
| `apply_radial_impulse` | Applies a radial physical impulse separately to each selected particle. | Resolution and weighting affect aggregate momentum. |

These are explicit API semantics, not an assertion that the methods are defective.
For a target total impulse, an adapter can distribute normalized per-particle
impulses under its own weighting rule; for a prescribed velocity kick, it can use
the velocity-change method. Keep that choice in the engine contract.
[Exact implementations](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/dynamics/soft_body/soft_body_motion.rs#L87-L198).

## Collision surfaces, membranes and attachments

The builder distinguishes solid oriented boundaries from shells that can contain
other bodies. Closed surfaces default to oriented behavior; `oriented(false)`
selects shell semantics. Skinning can improve a visual boundary without improving
the coarse collision cells. Self contacts are separately configurable and off in
the basic builder. A membrane around native cellular liquid additionally needs
bidirectional pressure/impulse transfer and material accounting; volume
preservation supplies neither a liquid solver nor an equation of state for native
contents.
[Surface settings](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/dynamics/soft_body/soft_body_builder/soft_body_builder_settings.rs#L310-L370).

Particles can be pinned or attached to rigid bodies. Clusters expose rigid proxies
for joints and colliders; the hidden root body is not a general-purpose rigid body
to move, remove or joint arbitrarily. Topology-changing bodies need persistent
engine identities above solver handles and particle indices.
[Insertion and cluster contracts](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/pipeline/physics_world.rs#L438-L534).

## Exposure and work estimate

Core and the optional C API provide the numerical substrate. The addon compiles
the core type but does not create bodies or forward tear events to Godot. A custom
addon deformable API needs construction, topology events, bulk particle
publication, rendering, controls and persistence. A direct native adapter can use
the [official C API](direct-c-api.md), but needs the same engine contracts plus its
own scheduling and platform build. Both are substantial work.

Useful experiments hold dimensions, total mass, collision thickness, material model
and timestep fixed while varying resolution and iterations. Separate elastic
recovery, permanent set, tensile tear, explicit cut, contact, sleep and snapshot
restoration. Record topology/mass outcomes and failed capacity conditions. A
visually plausible rope or membrane is a feasibility observation, not qualification
of material behavior or a production integration.
