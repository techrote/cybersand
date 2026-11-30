---
title: Official Rapier C API as a future native integration route
status: Current
document-kind: research
scope: Draft/HOLD source assessment of exact Rapier 0.36.1; no native backend implementation
canonical-for:
  - rapier-renaissance-001-direct-c-api
last-reviewed: 2026-11-30
related-documents:
  - README.md
---

# Official C API and native integration

Rapier 0.36.1 contains official **C11 bindings with optional C++17 ownership
helpers**. A future C++ CyberSand adapter therefore need not begin by inventing a
complete foreign-function interface or rewriting native simulation in Rust. The
binding is a substantial available foundation; adopting it still requires a new
physics owner, engine-owned identifiers and snapshots, coupling, rendering,
failure handling and platform validation. No direct backend is selected here.
[Pinned binding README](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/bindings/c/README.md).

## Build identity and ABI limits

The independently versioned binding is `0.36.1+c.0`, with binary ABI revision 1.
The core Rapier package's compiler minimum does not describe the binding: each FFI
crate requires **Rust 1.99**, while this research's shared Rust 1.98 toolchain can
build the addon/core graph. The bindings use `AtomicUsize::try_update` in their
world borrow gate. Do not label an unchanged official C binding build possible
under the 1.98 research compiler.
[Version](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/bindings/c/VERSION),
[2D FFI manifest](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/bindings/c/rapier2d-ffi/Cargo.toml#L1-L37),
[borrow gate](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/bindings/c/src/world.rs#L1-L65).

Dimension, scalar precision and selected features change the concrete ABI. CMake
supplies matching definitions; manual integration must do the same. Startup
`r2CheckAbi`/`r3CheckAbi` compares ABI revision, dimension, fundamental layouts and
layout-changing feature flags. `BuildInfo`, `BuildFeatures` and `PodLayout` provide
further identity/layout information. The release string is separate from ABI
revision. These mechanisms detect defined mismatches; they do not promise stable
serialized worlds or arbitrary compatibility between future releases.
[ABI declarations](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/bindings/c/include/rapier.h#L6530-L6674).

CMake defaults to 3D, f32, shared linking and four SIMD lanes. Parallel execution
defaults on for the testbed and off otherwise; enhanced determinism is an
additional feature, not the addon's always-enabled default. Eight-lane SIMD
requires f32 and rejects enhanced determinism. Configure separate directories and
record effective features for each binary. The README asks for CMake 3.25+, while
the top-level source minimum is 3.20; use the documented toolchain until that
minor documentation discrepancy is resolved.
[Effective build configuration](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/bindings/c/CMakeLists.txt#L1-L104).

## Ownership and concurrency contract

One opaque world owns bodies, colliders, joints and soft bodies. Entity handles
contain a borrowed world pointer plus index and generation. Generations reject
stale entities only while that world remains alive; copying a handle does not
retain its world. Description/configuration values are copied PODs, input views
borrow arrays until insertion, and separately owned shapes, event collectors,
controllers and snapshot buffers have matching release functions.
[Ownership reference](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/bindings/c/doxygen/reference.dox#L35-L75).

An atomic shared/exclusive gate allows overlapping and nested ordinary reads. It
rejects conflicts with exclusive access, including ordinary world access reentered
during a step, with `WORLD_BUSY`; it does not wait or schedule a mutation.
Destruction must be externally synchronized with all
users. Independently owned collectors/controllers also require synchronization.
This is compatible with an exclusive native owner publishing copied immutable
values, but it does not establish that Godot APIs can be called by native workers.
[World implementation](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/bindings/c/src/world.rs#L8-L99).

Parallel callbacks may execute on solver workers. They must use the callback's
borrowed read context, avoid world mutation and retain no borrowed argument after
return. C++ exceptions and `longjmp` must not cross Rust frames. A native adapter
must queue engine-owned event values for later consumption rather than touch live
Godot objects in these callbacks.
[Callback contract](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/bindings/c/doxygen/reference.dox#L60-L75).

## Exposed state and deformable operations

The binding exposes much more than body creation and transforms. The table is a
source capability assessment, not a claim that every operation has been tested in
CyberSand or that every declaration is enabled in both dimensions. Generated
headers contain conditional declarations; respect their dimension/feature guards.

| Family | Available binding surface | Remaining CyberSand work |
|---|---|---|
| Rigid world | World creation/step, integration parameters, body/collider/joint descriptions, handle enumeration, copied state and material access, forces and impulses. | Stable engine identifiers, exclusive ownership, scheduling, batch publication and geometry replacement contracts. |
| Queries and contacts | Ray/shape/point queries, filters, contact read access, hooks, event collectors and debug geometry. | Query freshness, source-shape provenance, bounded buffers, event epochs and cell coupling. |
| Deformable creation | Particle recipes, ropes, 2D grids/polygons/disks, 3D cloth/tubes/cuboids/spheres, surface/volume meshing and deformable collider binding. | Asset-to-particle mapping, dimensions, rendering, collision fidelity and explicit capacity. |
| Deformable state | Bulk particle positions/velocities, edges/cells/boundaries, mass/volume/center, enabled/sleeping state and topology versions. | Immutable rendering snapshots and stable identity through topology changes. |
| Deformable control | Pinning, kinematic targets, forces, impulses, rigid attachments, clusters/proxies, stiffness, material/plasticity controls and solver selection. | Units and resolution-independent force policy, user-facing material laws, ownership and validation. |
| Tearing and cutting | Immediate tear/cut, queued edge/cell tears, owned tear-event copies, resulting bodies, particle destinations, split/inserted particles, cluster and joint remaps. | Transactional material accounting, remapping visuals/gameplay, allocation bounds and recovery. |
| Pixel geometry | Voxel shape operations and collider voxel editing. | Native occupancy authority, edit invalidation, chunk lifetime and independent correctness tests. |

Source entry points:
[world creation and insertion](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/bindings/c/include/rapier.h#L4660-L4830),
[deformable recipes and copied previews](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/bindings/c/src/soft_recipes.rs),
[bulk deformable state and topology](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/bindings/c/include/rapier.h#L8530-L8935),
[tear remapping and cutting](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/bindings/c/include/rapier.h#L6340-L6526),
[voxel editing](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/bindings/c/include/rapier.h#L8976-L9010).

The bulk output protocol accepts a null pointer and zero capacity to obtain a
required count, then copies into caller storage. Too-small buffers report the
required count and perform no partial writes. The application must bound both
allocation and retry behavior, since counts can change if it mutates the source
between calls. This useful ABI protocol does not itself guarantee allocation-free
upstream execution or a bounded simulation step.
[Buffer contract](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/bindings/c/doxygen/reference.dox#L97-L115).

Tearing changes particle/mesh indices. The available topology versions and
remapping events are necessary integration inputs, not a finished persistent
identity system. A visual membrane, cellular structural body and solver particle
mesh need explicit mappings rather than treating a particle index as an enduring
engine-owned material identifier.
[Deformable reference](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/bindings/c/doxygen/reference.dox#L170-L174).

## Persistence is an exact-build snapshot facility

`SerializeWorld` returns an owned byte buffer; `DeserializeWorld` creates a new
owned world. The documented contract permits **trusted snapshots from the
identical Rapier build** and explicitly denies a durable interchange format.
Restored entities must be re-enumerated because old C handles still refer to the
original world's pointer. External callbacks, application data and thread-pool
configuration must be re-established.
[Snapshot contract](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/bindings/c/doxygen/reference.dox#L117-L128).

The snapshot envelope contains a 16-byte magic/ABI/dimension/scalar-size header,
then fixed-integer bincode data with a 256 MiB limit and rejection of trailing
bytes. It does not encode a full source SHA, dependency lockfile, feature graph or
binary checksum. Consequently, passing its header check is weaker than satisfying
the identical-build contract. CyberSand would need an external version and build
identity envelope and a deliberate durable-save representation.
[Serialization implementation](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/bindings/c/src/pipeline.rs#L1315-L1385).

Core `PhysicsWorld` serializes gravity, integration settings, islands, broad/narrow
phase, rigid bodies, colliders, joints and soft bodies. It skips the physics
pipeline, collision pipeline and CCD solver workspaces. This is source-defined
state coverage, not proof of bit-identical post-restore trajectories, particularly
for new deformables and custom query workspaces. The retained issue reports include
soft-body snapshot divergence; those reports require their own reproductions.
[Core fields and serde exclusions](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/src/pipeline/physics_world.rs#L63-L95).

## Failure handling and scheduling

Fallible value-returning calls may return a default value on error. The adapter
must inspect thread-local `LastStatus` immediately, rather than interpret zero or
an invalid handle as an ordinary successful result. Null/alignment validation
cannot prove allocation validity or lifetime. The binding catches Rust unwinding
that reaches its FFI boundary and returns `PANIC`, but its own contract requires
discarding objects mutated by that call; it does not promise transaction rollback.
Aborts, including an unhandled panic in detached Rayon work, cannot be converted
into a returned status. A failed-world quarantine is therefore a policy for
recoverable call failures, not universal process recovery.
[Error contract and implementation](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/bindings/c/src/error.rs#L10-L195).

`SetNumThreads` configures a dedicated world pool; zero requests Rayon's default
thread count. `ClearThreadPool` restores use of the caller's Rayon context or
global pool, not single-threaded execution. With `parallel`, `NumThreads` returns
zero when no dedicated pool is configured: this is an unset-pool sentinel, not an
effective worker count for the caller or global pool. In a build without `parallel`, these
configuration operations report unsupported and `NumThreads` reports one.
Reconfiguration must not race a step or callback. These controls are useful for
an explicit engine scheduling policy, but do not repair known core deferred-work
coordination issues or prove efficient nesting with native worker pools.
[Pool control](https://github.com/dimforge/rapier/blob/3406750a38286a0d3c7d0f4be2f9d53153e81d90/bindings/c/src/pipeline.rs#L2176-L2265).

The detached-work panic behavior follows Rayon's default handler; a foreign ABI
catch boundary does not surround independent worker tasks.
[Rayon registry panic handling](https://github.com/rayon-rs/rayon/blob/c9ced185ae3508246a9eb70c8407a1199bb1b77f/rayon-core/src/registry.rs#L375-L383),
[spawn contract](https://github.com/rayon-rs/rayon/blob/c9ced185ae3508246a9eb70c8407a1199bb1b77f/rayon-core/src/spawn/mod.rs#L90-L99).

## Architecture disposition

The direct route is **substantial integration work with a supplied ABI**, not a
missing-core-capability project. A focused feasibility spike would first wrap one
isolated 2D world behind CyberSand-owned handles, publish copied body and particle
arrays, and compare ordinary rigid/deformable behavior with the addon. It should
record dimension, precision, source and dependency hashes, compiler, features,
ABI/layout identity and numerical tolerances. It should also prove shutdown,
handle invalidation, bounded event transfer and snapshot restoration under a
defined engine envelope before integrating native material coupling.

Keeping the Godot addon avoids creating that owner boundary now, but its current
public APIs do not expose these deformable operations. Adding a handful of
settings or bulk state methods is plausibly modest wrapper work; supporting
topology-changing deformables, material identity, remapping and persistence through
the addon remains substantial even though Rapier supplies the underlying solver.
This assessment estimates the interfaces to design. It is not approval to replace
the current backend, move live Godot objects to workers or change cell authority.
