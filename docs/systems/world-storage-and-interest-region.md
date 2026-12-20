---
title: World storage and interest region
document-kind: contract
canonical-for: [world-storage, camera-interest-region]
status: Current
scope: Sparse native storage, finite adapters, interest pause/resume and fresh generated-chunk admission; general persistence/reconfiguration/streaming remain separate
last-reviewed: 2026-11-30
related-documents: [activity-dirty-regions-and-waking.md, ../architecture/chunk-tile-and-buffer-model.md, ../reference/configuration-reference.md, ../reference/level-saves-and-replay.md, ../decisions/ADR-004-interest-region-and-reconfiguration.md]
---

# World storage and interest region

**Current:** native World supports sparse signed-coordinate storage and explicit
capacity limits. Desktop and Web use finite 1024×1024 adapters. Camera-interest
filtering in the phased backend pauses excluded work and wakes newly included
resident activity blocks once at tick entry, without elapsed-time catch-up. Safe live capacity expansion is
**Planned**; broad world streaming is **Deferred** until the local foundation is mature.
General sparse-world persistence is also **Planned**; the existing CYSD1 format
reconstructs only a finite demo level.

**Current GEN-001/GEN-002 source:** opt-in native procedural generators can prepare
complete deterministic chunks on demand, and `World::install_generated_chunk`
can admit one absent chunk through the exclusive owner. The workbench generates
copied previews in its own bounded cache. These additions do not supply the
Deferred manager for loading/evicting simulation residents or the Planned
serializer for modified sparse worlds. See
[procedural generation](procedural-world-generation.md) for that implemented
candidate scope, [field/mask controls](procedural-generation-fields-and-modifiers.md)
for the extension, and the dated
[GEN-001](../audits/2026-10-18-gen001-procedural-generation.md)/[GEN-002](../audits/2026-10-18-gen002-fields-and-aggregates.md)
evidence for validation limits.

A “2×” workload is a validation target whose dimensions must be stated; it is
not a maximum world size or proof that storage streaming exists. Current finite
demo dimensions and reserved capacities do not define the future stored-world limit.

Source identity is recorded in the [checkpoint](../operations/source-checkpoint-and-recovery.md);
dated execution and artifact limits are in the [evidence ledger](../reference/validation-evidence.md).

## Storage and region vocabulary

[World](../../native/include/cybersand/world.hpp) and
[world.cpp](../../native/src/world.cpp) use signed 64-bit chunk coordinates,
floor division/positive modulo for negative coordinates, sparse chunk lookup,
compact cells, activity metadata, and an optional per-chunk temperature array.

| Term | Current meaning or future scope |
|---|---|
| Stored world | **Approved** concept: all persistent world content; no general sparse serializer exists |
| Resident/loaded chunks | Native chunks currently allocated in World |
| Interest region | Optional rectangle or experimental union of aligned source rectangles |
| Active blocks/chunks | Resident work whose activity metadata requests scheduling |
| Rendered region | Camera-selected portion of a published finite texture |
| Reserved capacity | Explicit storage/work/field/snapshot limits; not the stored world's dimensions |

`reserve_region` prepares resident chunks and optionally temperature storage.
Lazy preparation can allocate during a tick; preallocation and allocation
observations are therefore meaningful. Reservation is not a streaming manager.
The [configuration reference](../reference/configuration-reference.md) owns
construction defaults and the [capacity guide](../operations/configuration-and-capacity-budgets.md)
owns failure/preparation procedures.

### Resident traversal and synchronous retirement

**Current candidate source, 2026-11-30:** the three per-resident owner passes use a
dense `(ChunkCoord, Chunk*)` view in exactly the owning hash map's iteration order.
The map remains the owner and lookup authority. Successful insertion, reservation
that may rehash, and clear invalidate the view. Tick-boundary events and Wave growth
can insert chunks between passes, so active collection and finish refresh the view
again when needed. The view travels with default World move ownership and never
owns or extends a chunk's lifetime.

View capacity is reserved with initial storage, bulk reservation, or individual
chunk admission. Rebuilding the view does not allocate after a World is reserved.
Direct chunk admission grows its capacity geometrically within the configured
maximum. Native residency estimates include retained view capacity and its growth
reservation, plus the per-chunk derived wake summary. These are allocation
estimates, separate from measured process memory and physical-state identity.
`CYBERSAND_VERIFY_RESIDENT_ORDER` compares the view's coordinates and pointers
against the map at each use and checks the capacity invariant.

World destruction releases chunks in descending address order to avoid the
observed large-World Windows heap pathology, then destroys all remaining members
synchronously. Chunk destructors release their owned arrays without calling back
into World; other member destructors do not dereference their borrowed chunk
pointers. If release-order preparation cannot allocate, ordinary member
destruction remains the complete fallback. No storage is deferred beyond the World
lifetime. Immutable renderer leases retain their separate copied-byte ownership.

## What does fresh generated-chunk admission protect?

**Current:** [`World::install_generated_chunk`](../../native/src/world.cpp)
accepts exactly one row-major material span whose dimensions match the native
storage chunk. It checks the whole payload, coordinate arithmetic, capacity,
transient occupancy and current World/tick state before mutation. Every resident
chunk is refused, including empty reservations and chunks whose edits were later
cleared. Accepted cells use ordinary native initialization, activity and dirty
tracking; generation is not an alternate material simulation.

The caller owns recipe/receipt validation and the destination World/reset-session
check. The material-only admission method is not proof that a stale job still
belongs to a newly reset World. Use the
[ownership contract](../architecture/data-ownership-and-lifetimes.md) before
connecting it to a future streaming controller. The current generation workbench
has no live sandbox installer and its preview cache evicts only copied previews.
Context-aware sculpting reads immutable initial generator context; aggregate
recipes produce existing material IDs. Neither observes resident player changes,
changes the installer guard nor adds optional simulation field storage.

## Interest filtering and re-entry

**Current local desktop Workbench candidate, 20 December 2026.**
[Simulation controls and measurements](../architecture/workbench-interoperability.md)
describe opt-in camera filtering, buffered tiles, the actor safety envelope
and the separate Ridgeline content producer. The finite native canvas stays
allocated. This changes no registered scientific fixture or kernel.


**Experimental desktop Wideworld.** The owner may supply up to 16 nonempty
64-aligned rectangles to `World::set_simulation_regions`. The native limit is
the nonnegative 8192 square, 128-cell chunks, 64-cell cores, activity blocks
dividing 64, phased WaveFlow without pressure pockets or settled discovery.
The Workbench adapter additionally confines the request to 8192 × 512.
Validation precedes selection. Two bounded bitmaps retain selected and
last-applied membership independently. Overlap counts once. A filled rectangle
reduces to the old representation. Under a split mask `simulation_region()`
and core ranges report only the envelope. Inspect `simulation_includes_cell`
for coverage. Transitions compare membership even at equal outer bounds.
Activity, WaveFlow strips, release and marine observers use actual coverage.
Neighbour writes still have their ordinary reach. This is source filtering
with retained cells, no catch-up and no independent physics clocks.

The physical hash distinguishes holes. A physical state export refuses
disjoint pending or applied coverage because CYPS represents rectangles.
Switch to Whole and complete a tick before physical capture. Authored
starts do not save transient area controls. GEN006 time debt applies to
absent areas, never to this active World. See
[Wideworld controls](../architecture/workbench-interoperability.md#signal-reach-independent-interest).

**Current, single rectangle, phased native backend:** `gather_active_cores` includes a 64×64 core
when it intersects `simulation_region_`. It scans the selected core, with the
scheduler's declared write reach; exact per-cell clipping to the interest
rectangle is not implemented. Leaving the region retains cell contents.

**Current, serial native backend:** `tick_serial` does not consult
`simulation_region_`. It is not an interest-filtering reference equivalent to
the phased path.

**Current, issue #2:** `set_simulation_region` validates positive dimensions and
non-overflowing inclusive endpoints, and latches the requested rectangle in O(1).
It converts it to inclusive core coverage. At the next tick's existing activity
metadata reset pass, `begin_tick` compares requested coverage with the last applied
coverage. Resident blocks touching newly included cores become active with zero
quiet time, including previously sleeping blocks. Overlap that was already
included is not woken. Clearing the filter includes all resident cores.

Excluded active blocks retain pending activity and quiet time. Changed blocks
still reset quiet time; unchanged blocks age only when their entire core coverage
is selected. This is conservative for custom single-worker geometry where one
activity block spans multiple cores. Default aligned geometry has one containing
core per block. Existing active-chunk counts include retained offscreen work;
selected-core counts measure actually scheduled work.

### Unchanged regions and bounded work

Equivalent core coverage, unchanged requests and A-to-B-to-A requests coalesced
before a tick do not wake work repeatedly. Region handling adds no sparse-world
lookup pass, cell scan, transition queue or per-tick allocation: it reuses existing
resident activity metadata passes. Unchanged sleeping chunks may skip their block
work only under the conservative [activity/deadline summary](activity-dirty-regions-and-waking.md#derived-resident-bookkeeping).
Region transitions still inspect every resident block, and epoch wrap retains
the exact clear contract. Work remains bounded by resident and candidate capacities;
core candidates count distinct cores per chunk (several blocks touching one core
count once since the 2026-11-06 #406
[stress-canvas correction](../audits/2026-11-06-stress-canvas.md)), so re-entry can
explicitly fail capacity when it wakes more distinct cores than the budget.

### Excluded rules and failed-world recovery

**Approved choice, Current:** the owner delegated activation policy to engineering
judgement on 2026-09-08. Exclusion pauses ordinary rules, not explicit external
writes/events or the bounded reach of selected neighbors. Contents, temperature,
compact material state and pending activity survive. Re-entry rechecks eligibility
once and resumes ordinary selected ticks, without advancing lifetimes or moving
material to compensate for wall time. This does not fix every material-specific
cadence/sleep interaction (roadmap F04). Serial deliberately retains whole-active-
chunk stepping and ignores the region; cross-mode equality is not promised.

**Current combined boundary:** failed Worlds latch region requests but reject tick
entry, so neither activity transition nor re-entry can revive partial state.
Clear/reset or validated replacement establishes fresh activity under the latest
request. A later expansion can fail again if its selected work exceeds capacity;
there is no automatic retry, live resize or event replay. See
[ADR-004](../decisions/ADR-004-interest-region-and-reconfiguration.md) and
[failed ticks](../architecture/simulation-tick-and-threading.md).

**Historical evidence:** the preserved F02 diagnostic showed excluded Sand at
(400,32) sleeping, remaining frozen on return, and waking after a neighboring write.
It reproduced against intake `bfac0bc`; serial advanced throughout exclusion.
The [foundation audit](../audits/2026-09-08-foundation-diagnostics.md) remains intact.
The [issue #2 acceptance record](../audits/2026-09-08-issue-2-interest-regions.md)
identifies new regressions, artifacts and remaining platform gaps separately.

## Finite Godot adapters

[CyberNativeCellWorld::set_simulation_window](../../godot/native_extension/cyber_native_cell_world.cpp)
clamps camera bounds/margins to the 1024² adapter and forwards the rectangle.
Disabling the window selects the entire finite area; it does not add streaming.

Desktop [main.gd](../../godot/scripts/main.gd) selects view and per-side pixel
margins independently. Web [web_demo_controller.gd](../../godot/scripts/web_demo_controller.gd)
pairs quality with view, margin, and publication choices. Exact presets belong
to [configuration](../reference/configuration-reference.md); controls belong to
[Material Lab](../MATERIAL_LAB.md). The GDScript fallback has separate activity,
frozen-wake retention, and optional sparse-flight sampling.

## Persistence boundary

**Current:** CYSD1 reconstructs a fixed demo level. It is neither a general
WorldStorage format nor exact continuation. Its cell layout, validation,
exclusive export ownership, state omissions, and body tolerance belong to the
[level-save contract](../reference/level-saves-and-replay.md).

**Planned:** sparse persistence, schema migration, general serialized
configuration, replay capture and I/O backpressure. **Deferred implementation:**
broad streamed loading/eviction until local material behavior is mature.

## Approved expansion and unresolved policy

**Current granular interaction state:** a source block's pending Mercury deadline
is retained while excluded. Due included blocks wake in the existing metadata
pass; re-entry evaluates the current global lane without accumulated motion.
Failed-world quarantine still blocks tick entry, and recovery discards old
deadlines. See [activity](activity-dirty-regions-and-waking.md) and the
[pair policy](granular-interaction-policy.md) for ownership and bounds.

[ADR-004](../decisions/ADR-004-interest-region-and-reconfiguration.md) approves
explicit serializable interest/capacity policy and a safe boundary for expansion.
The proposed 10% horizontal/20% vertical margins have no frozen per-side-versus-total
interpretation; current pixel presets do not implement a universal formula.

**Planned:** diagnose capacity need, pause at a safe boundary, drain workers and
leased views, reserve replacement resources, publish a complete valid state, and
resume. No live drain/resize/publish protocol exists.

Open decisions for future fields/streaming include field catch-up, prefetch/loading ownership, rapid camera
movement under insufficient capacity, multiple interest sources, and separate
render margins. **Rejected:** silently clipping a requested production region
to hide capacity failure, hidden hot allocation as expansion policy, or treating
the finite demo dimensions as the permanent world limit.

## Issue17 experimental carrier

The [precision experiment](../operations/state-precision-experiment.md) reuses
validated uint64 mask/shift storage with fixed size/stride/alignment8/8/8 and epoch8
for every arm. Its dedicated branch uses spare40-bit state capacity for mass10;
that dated experiment did not change its 4-byte production control. Later Current
source `de332ea` uses physical 8-byte `PrecisionStorage`; the
[source-qualified storage contract](../architecture/chunk-tile-and-buffer-model.md#what-is-stored-per-cell-and-per-chunk)
governs that accounting without selecting G-final or changing historical controls.
[G-P evidence](../audits/2026-09-11-issue-17-state-precision.md) selects no permanent
Cell layout, sidecar, larger ID catalogue or storage/scheduler geometry.
