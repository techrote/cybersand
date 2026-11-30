---
title: RR002 native and mechanical world resource ownership
status: Current
document-kind: reference
canonical-for: [rr002-computational-resource-ownership]
scope: Accepted-source ownership and resource-accounting distinctions; research Draft/HOLD
related-documents: [README.md, advanced-results.md, bottleneck-attribution.md, opportunities.md, ../backend-requirements.md]
last-reviewed: 2026-11-30
---

# Native worlds, mechanical spaces and retained resources

**A native `World` and a Rapier world are different owners with different
lifetimes.** Both can retain worker resources while they are not being stepped.
The matched multiple-space measurements establish one Rapier pool per measured
space on this host; they do not measure all native candidate or persistence
pools. Accepted source supplies a reason to count both classes explicitly.
This source review adds no runtime experiment and changes no ownership policy.

The application identity is accepted main
`2e8d81dd9510657e537e52a6e9e493e9576bf89c`; the addon base is
`172c66f5a88bf1164c2b8cf2d775ed889edefd75`. See the
[executed resource controls](advanced-results.md) for runtime identity, hardware,
actual counts and the distinction between resident and runnable threads.

## Ownership map

| Resource | Exclusive owner and lifetime | Source-supported resource behavior | Limit on interpretation |
|---|---|---|---|
| Active native cellular `World` | Native adapter, accessed by its serialized owner | Phased `ParallelState` constructs a `PersistentWorkerPool` when `worker_threads > 1`; that pool creates the requested number of worker threads | One-worker mode executes inline. A configured count is not the number doing useful work in each phase |
| Prepared native replacement | `pending_liquid_world_` in the same adapter | Candidate construction takes a distinct `World`; current and candidate coexist until acceptance or refusal | Creating this native candidate does not itself construct a Godot `World2D` or Rapier space |
| Prepared physical owner | Main-thread `PreparedPhysical` / reference / trial session | Creates a private `SubViewport` and `World2D`, freezes its bodies, disables automatic integration, and validates the graph before adoption | This is a real second mechanical graph, distinct from the native replacement; a frozen graph still has allocated resources |
| Accepted physical owner after preparation | The same staged physical session | Adoption unfreezes the existing bodies; it does not rebind the graph into the previous space | Main retires the previous physical owner only after the native/worker acceptance fence; removing this overlap would change failure and ownership semantics |
| Inactive resident native area | Adapter's `ResidentArea.payload` | Departure moves the original `World`, render exchange and Workbench state into a retained payload; it does not reconstruct or destroy that World | Retained native pool lifetime follows that payload, but an inactive native area is not an inactive Rapier world |
| Godot mechanical space | `RapierSpaceState` / wrapper `PhysicsEngine` | Space construction calls `world_create`; each parallel `PhysicsWorld` constructs its own Rayon pool | Several terrain chunk bodies in one space share that world's pool; they are not several spaces |

Primary source anchors: [native World construction and parallel state](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/native/src/world.cpp),
[native pool construction and destruction](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/native/src/persistent_worker_pool.hpp),
[prepared native construction/commit](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/native_extension/cyber_prepared_liquid_world.hpp),
[prepared physical graph](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/prepared_physical_session.gd),
[Main adoption and retirement](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/main.gd#L6265-L6398),
[resident native transfer](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/native_extension/cyber_persistent_area_residency.hpp),
[Rapier space constructor](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/spaces/rapier_space_state.rs#L76-L87),
and [per-world pool](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/rapier_wrapper/physics_world.rs).

## Persistence is a bounded native continuation contract

The accepted persistent-area route admits actor-free 512-by-512 Workbench
Worlds with full simulation and disabled cadence. Its dependency guard refuses
current or previous live body samples, live Workbench owners, retained transient
body masks and active Water spray. It therefore cannot be treated as an existing
checkpoint system for arbitrary long-lived mechanical assemblies. This is a
current compatibility boundary, not evidence that such assemblies cannot be
supported later. [Continuation domain and dependency guard](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/native_extension/cyber_persistent_area_continuation.hpp#L116-L138).

An inactive retained area can be advanced through a bounded native slice by the
exclusive owner. The native API permits one to 32 ticks and one to 100,000
microseconds per request. These are admission bounds, not a guarantee that an
individual tick can be interrupted at the microsecond deadline. The source's
resident record ceiling is 64, while the accepted application clock names only
three areas (`a`, `b`, `c`); the API ceiling is not the actual application workload.
[Resident advance/admission](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/native_extension/cyber_persistent_area_residency.hpp),
[accepted area clock](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/persistent_area_clock.gd).

The cache ledger defaults to a 512 MiB retained/reserved budget and explicitly
separates that budget from whole-process RSS, allocator and renderer overhead.
Native accounting includes its pool object and allocated `std::jthread`
handles, but explicitly excludes thread stacks. Its additional reservation
headroom is an estimate of admitted native storage, not an operating-system
memory measurement. The existing names and comments already make this
distinction; a future telemetry view should preserve it.
[Cache contract](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/persistent_area_cache.gd),
[native storage estimates](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/native/src/world.cpp#L5197-L5255),
[pool storage estimate](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/native/src/persistent_worker_pool.hpp#L113-L117).

## What the measured space experiment establishes

The isolated matched control has eight free bodies distributed across one, two,
four and eight explicitly created mechanical spaces. On the hosted nine-CPU
environment it observes 22, 31, 49 and 85 resident process threads, respectively,
with 13 before and after all spaces retire. It steps those spaces sequentially.
Its large Linux virtual-memory reservation is separately affected by the
allocator diagnostic; it is not equivalent to resident RAM consumption.
[Raw evidence and reduction](advanced-results.md#multiple-physics-worlds-threads-fixed-work-and-virtual-memory).

These facts motivate a resource census for real admission, Reset, area switching
and long-lived editor use. They do not establish that the application normally
has eight physics worlds, that all retained pools run concurrently, that native
area caching leaks workers, or that the owner machine is oversubscribed. They
also do not justify dismantling prepared adoption or changing the existing
native continuation contract.

## Next informative observation

For each existing adoption or area switch, record native active/candidate/resident
owner identities separately from mechanical space/session/epoch identities.
Sample process threads, RSS and virtual reservation at baseline, candidate
prepared, accepted, old owner retired and a declared quiet boundary. Retain
requested pool capacities and actual participating-worker counters separately.
Use the same phase receipts across repeated cycles; process exit alone cannot
prove timely retirement within the application.

If resource construction proves consequential, a later experiment can compare
pool lifetime strategies while preserving World state, task-context lifetime,
phase joins, failures and deterministic continuation. Reusing a pool across
Worlds would change ownership and scheduling assumptions, so it needs explicit
qualification rather than being inferred from the isolated eight-space result.
Future persistent mechanical worlds additionally need complete body/joint state,
owner/sample generations and a declared policy for rebuilding ephemeral contact
caches. Current native retention and authored-level reload answer different
questions.
