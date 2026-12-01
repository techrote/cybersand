---
title: Cellular airframe structure and material custody
status: Current
document-kind: contract
scope: Opt-in native airframe-local structure, connectivity, damage, mass and material-return candidates; research branch only
canonical-for: [airframe-local-material-authority, airframe-local-connectivity, airframe-material-return]
last-reviewed: 2026-12-01
related-documents: [materials-and-rule-kernels.md, world-storage-and-interest-region.md, ../reference/interfaces-and-message-contracts.md, ../reference/invariants.md, ../operations/local-build-and-validation.md]
---

# Cellular airframe structure and material custody

## Current source and admission boundary

**Current research source / Draft-HOLD:** AIRFRAME-DESTRUCTION-LAB-001 provides
a bounded native material owner for a coherent aircraft and its detached matter.
The [native model](../../native/include/cybersand/airframe_lab.hpp) defines
structure, local damage, separate material and load-path connectivity, regional
observations, exact collider rectangles, mass properties and material custody.
It contains no Rapier objects, Godot types, World traversal or final flight law.

This page owns the native structural and material-return contracts. The
[aerodynamic consumer](../../native/include/cybersand/airframe_aerodynamics.hpp)
and [breakup consumer](../../native/include/cybersand/airframe_breakup.hpp) consume
copied values through narrow interfaces. Rapier remains the coherent-motion
owner. PIXELFLYERS-AEROGENESIS-001 or its accepted successor owns game integration;
RAPIER-RENAISSANCE-SYNTHESIS-001 or its accepted successor owns the physics
architecture. [Draft PR #833](https://github.com/techrote/cybersand/pull/833)
retains the research source. A candidate classification here grants no merge,
Ready action, default activation or physical flight-feel acceptance.

The model's purpose is to let damage change the surviving aircraft: a skin hole,
a failed spar and a severed control linkage have different observable effects.
It does not assign one aircraft-wide health value. Structural strength belongs
to individual authored cells, while connectivity and support determine whether
surviving matter can contribute to a surface.

## Native representation and fixed bounds

`State` contains a rectangular aircraft-local roster, authored cell definitions,
current cell state, regions and anchor cells. Cell identity is the stable
row-major index `y * width + x`. Local cell centres are measured from the middle
of that roster; the neutral fixtures use x across the wings and y along the
fuselage. These are planar laboratory coordinates, with no claim of a 3D
aircraft model.

| Representation | Current contract |
|---|---|
| `CellSpec` | Material byte, structural role, initial strength, region bit mask and authored support-cell identity |
| `CellState` | Remaining strength, exclusive custody, fragment identity and parcel serial |
| `Region` | Stable name, kind, side, bounded geometry, structural root and optional control linkage |
| `Component` | One four-neighbour component of current aircraft-owned matter, identified by its lowest cell index |
| `Fragment` | Cells already transferred to one detached owner, with a stable fragment ID, mass properties and collider rectangles |
| `Parcel` | Pending native material transfer, identified by serial and original cell index, with material, mass and source-fragment provenance |
| `Snapshot` | Derived cell/region observations, components, fragments, pending parcels, parent geometry, mass properties, ledger and work counters |

The constants and validation live in
[`Model::validate`, `configure` and `restore`](../../native/include/cybersand/airframe_lab.hpp).

| Capacity | Limit |
|---|---:|
| Roster width and height | 64 each |
| Roster cells, including empty slots | 4,096 |
| Authored regions | 16 |
| Authored anchors | 16 |
| Live fragment IDs | 8 |
| Exact collider rectangles, parent and all fragments combined | 128 |
| Safe nonzero revision/identity range | Up to 9,007,199,254,740,991 |
| Actual World-return batch | 64 parcels |
| Actual World-return permitted rectangle | At most 128 × 128 cells |

Configured matter must use valid solid material definitions and positive initial
strength. Empty authored cells have no live state. Regions must be inside the
roster, have unique nonempty bounded names and valid attachment indices.
A control region must name a linkage. Support references must resolve to
authored load-bearing or linkage cells and cannot form a linkage cycle.
Nonempty authored matter requires at least one authored anchor.

`snapshot()` and `state()` expose const references owned by the Model. A later
mutation can replace their storage. A consumer crossing a mutation or thread
boundary must retain its own copied value; a const reference is not an
asynchronous lifetime lease. The Godot bridge serializes values for consumers
rather than exposing mutable native storage.

## Material connectivity and structural support

**Current:** two different local questions are answered by
[`Model::rebuild`](../../native/include/cybersand/airframe_lab.hpp).

Material connectivity traverses the four neighbours of each cell in
`Custody::Airframe`. Skin, ribs, spars, engines and other solid roles can all
connect material. The selected primary component contains an anchor whenever
one survives. If several components contain anchors, the component with the
most cells wins; equal-size choices retain the lowest-index component.
If every anchor has been removed, the largest remaining component still has
a deterministic primary identity, but no structural support can reach a lost
anchor. Only cells in the primary component receive `attached = true`.

Structural connectivity starts at surviving anchors in that primary component.
It traverses load-bearing roles: Core, Spar, Rib, Engine, Payload and Gear.
Skin and Linkage do not become load-bearing bridges. Skin and linkage support
are then resolved through their authored support references. A cell can remain
materially attached while its `supported` observation is false.

The neutral fixtures author two wing spars and ribs, a tail spar, a fuselage
skeleton and distinct control linkages. Fixture construction assigns
deterministic nearest-skeleton support references once. Damage preserves those
references. It does not let unsupported skin choose a convenient new spar after
the original path has failed. This yields a useful negative control: cutting
both spars at the wing root can leave a skin bridge and substantial visible
wing area, while the supported aerodynamic area falls to zero.
The [structure tests](../../native/tests/airframe_lab/test_structure.cpp) and
[aerodynamic tests](../../native/tests/airframe_lab/test_aerodynamics.cpp)
exercise that distinction.

These support references are authored abstractions. They do not model bending
directions, joint compliance, glue chemistry, deformation or finite-element
stress. Four-neighbour material connectivity is a local geometric witness, not
a general material-cohesion certificate. Downstream material/thermal systems
must supply their own laws before a temperature or fire state can change
structural strength.

A region reports initial, current, attached and supported cell counts separately,
alongside structural-cell counts, strength fraction, root connectivity, linkage
connectivity and current centroid. `Custody::Airframe` expresses authority;
it does not guarantee that every owned component remains attached to the primary
aircraft. Detached components remain accounted in that custody until the
breakup transaction can transfer them. Consumers must use attached/support
observations when deciding flight contribution.

## Damage batches, local loads and geometry publication

`Model::damage` accepts a bounded set of stable cell IDs and nonnegative
integer strength reductions. Duplicate IDs refuse the whole batch. The
implementation sorts edits by cell index, so equivalent caller orderings
produce the same parcel identities. A partial-strength edit keeps the cell
and its mass. An exhausted cell enters pending debris with zero strength and
a new serial. Edits to already absent Debris/Returned cells consume nothing.
The source is staged privately and committed only after validation, exact
geometry construction and accounting succeed.

`remove_rect` and `remove_disc` operate only on current aircraft-owned cells.
The [named scenario layer](../../native/include/cybersand/airframe_scenarios.hpp)
has the same parent-only scope. A detached body may have moved far from its
authored grid coordinates; a second contact with that body must identify the
actual fragment and route its stable cell IDs through the
[fragment-damage policy](../../native/include/cybersand/airframe_fragment_damage.hpp).

**Current load-routing candidate:** `apply_load(region, load, cause_damage)`
finds a deterministic anchor-to-region-root path through supported load-bearing
cells. It computes a bounded lever proxy from the region centroid and root,
finds the lowest remaining capacity on that path and reports utilization.
An overload can reduce strength at that critical cell. A disconnected root,
invalid load or exhausted transition refuses explicitly.

The current numeric mapping is a laboratory policy:
`lever = 1 + 0.15 * distance(centroid, root)`,
`capacity = minimum_path_strength / lever`. Overload damage is a clamped
integer function of utilization. It does not derive physical force units,
fatigue, bending moments, load sharing across every alternate path or an
aeroelastic solution. The caller supplies aerodynamic, manoeuvre, payload,
landing or collision loads. Merely advancing physics does not invoke this
model or invent a load.

Collider geometry uses exact occupied row runs, merging identical runs in
adjacent rows. Holes remain holes. The 128-rectangle budget covers the parent
and all existing fragments together. A mutation or restore requiring a 129th
rectangle returns `collider_rectangle_budget` without changing the source.
A bounding box or filled hole is never silently substituted.
Both the [scenario](../../native/tests/airframe_lab/test_scenarios.cpp) and
[fragment-damage](../../native/tests/airframe_lab/test_fragment_damage.cpp)
corpora include explicit capacity specimens.

Damage input is sparse and can be batched. The current accepted-mutation path
still rebuilds the bounded aircraft roster, regional observations and relevant
fragment geometry. It does not scan unrelated World cells, and it does not yet
implement incremental subregion reconstruction inside the aircraft.
The snapshot records dirty-cell count, scanned-cell count, connectivity visits,
rebuild count and rebuild time. Ordinary repeated snapshot reads do no new
geometry work or hashing. Debris acknowledgement updates custody/ledger and the
content signature without rebuilding colliders or support.

The aerodynamic cache consumes revision plus the canonical content signature.
A reset, reconstruction or different fixture can reuse a revision number, so a
revision alone does not identify its geometry. The signature covers dimensions,
authored/current cells, material/mass scale, regions, roots/linkages, anchors and
serial state. It is a deterministic change fingerprint, not a security hash.

## Mass, centre of mass and inertia

[`detail::properties`](../../native/include/cybersand/airframe_lab.hpp)
accumulates mass from each cell's existing material density and the configured
mass scale. Each local cell is a unit square. For a component of cells with
masses `m_i` and local centres `p_i`:

```text
mass   = sum(m_i)
COM    = sum(m_i * p_i) / mass
inertia_about_COM = sum(m_i * (distance(p_i, COM)^2 + 1/6))
```

The square's own polar moment is included. The implementation evaluates the
equivalent origin-moment/parallel-axis expression and clamps numerical roundoff
at zero. Parent and fragment properties are derived from their respective
custody sets. Removed skin, an engine or an asymmetric payload therefore
changes mass, centre of mass and inertia; a strength-only crack does not.
Material density and mass scale are laboratory conventions until the flight
and physics owners choose their physical unit mapping.

Recalculation occurs when native state changes, not on every coherent-body
physics substep. A body adapter must apply the resulting mass, centre of mass
and inertia under the existing Rapier owner. The native Model does not move
the body, modify solver state or preserve its momentum by itself. Component
promotion uses the [breakup value contract](../../native/include/cybersand/airframe_breakup.hpp)
to derive point velocities and momentum witnesses. Dropping a large section
without updating the corresponding body properties is an integration error.

The model has no fuel-consumption solver or arbitrary per-cell moving mass.
Its current distributed-mass witnesses are actual material damage and fixture
release. Adding consumable state or retained fuel mass requires an explicit
versioned contract rather than an unaccounted change to the mass ledger.

## Exclusive material custody and component transfer

**Current material-authority invariant:** every authored nonempty cell appears
in exactly one custody category. Its material byte and original identity remain
available throughout damage, separation and return.

| Custody | Meaning | Physics/material consequence |
|---|---|---|
| Airframe | Matter still owned by the native parent roster, including any detached component awaiting a transfer decision | Parent properties include that matter; attached/support observations decide regional contribution |
| Fragment | Matter already assigned to one stable detached-fragment ID | A host may hold one coherent body for that fragment after its reservation succeeds |
| Debris | Matter removed from coherent ownership and awaiting acknowledged deposition | It remains in the native pending outbox; it is not yet a World cell |
| Returned | Matter whose transfer has been acknowledged | It contributes only to returned accounting; it cannot be emitted again |
| Empty | An originally empty roster slot | No matter, parcel or fragment ownership |

The ledger exposes counts and masses for initial, airframe, fragment, pending
debris and returned matter. At every accepted transition:

```text
initial_cells = airframe_cells + fragment_cells + debris_cells + returned_cells
initial_mass  = airframe_mass  + fragment_mass  + debris_mass  + returned_mass
```

Count equality is exact. The floating mass residual is checked against a
relative tolerance of `1e-9 * max(1, initial_mass)`. The test corpus also checks
material identities, so an unchanged aggregate count cannot conceal a changed
material.

`transfer_components` accepts an exact current revision, unique component IDs
and a destination of Fragment or Debris. Promotion allocates a never-reused
fragment ID. Tiny debris receives parcel serials instead of physics bodies.
Transferring the primary component requires an explicit breakup flag. Unknown
components, duplicate transfers, insufficient fragment capacity, serial
exhaustion or excess exact geometry leave the original source intact.
The [breakup planner](../../native/include/cybersand/airframe_breakup.hpp)
separately binds generation, revision and signature and requires body/collider/
debris reservation before committing its selected component transfers.

A pending parcel records `source_fragment_id`: zero for the parent, otherwise
the detached owner that actually lost the cell. `demote_fragment` preserves
that ID on every emitted cell. Existing fragments and already pending/returned
matter are not swept into a later parent-only scenario. Reconstructing the
native State preserves those custody and provenance values.

Source identity is only part of spatial reconstruction. A host must capture
each newly emitted parcel's world position and point velocity using the source
body's pose and centre-of-mass velocity at the actual emission boundary.
The [`place_parcel` helper](../../native/include/cybersand/airframe_breakup.hpp)
performs that local-to-world and angular point-velocity calculation.
A blocked parcel must retain its own captured placement; later motion or a
second impact on the same source body must not overwrite an older parcel's
release pose. The [session codec](../../godot/scripts/airframe_lab/session_codec.gd)
therefore persists placements by parcel serial.

## Actual native World return

The [`return_material_to_world` helper](../../native/include/cybersand/airframe_world_return.hpp)
performs a narrow real transfer to the existing native World. It is separate
from drawing debris or recording an acknowledgement. Its caller supplies the
exact source revision/signature, destination World incarnation, a permitted
rectangle and at most 64 serial-to-integer-cell targets.

**Current owner boundary:** Model and World are exclusive and quiescent during
the call. A failed World or a World with a tick in progress refuses admission.
The permitted rectangle is at most 128 × 128, within the admitted coordinate
range of ±1,048,576. The helper validates every serial and target before
attempting a write. Duplicate serials, unknown/already returned parcels,
out-of-region targets and stale source/World identities refuse the batch.

For each admitted target, the helper checks both stored material and transient
occupancy. An occupied or body-masked destination stays blocked. It reserves
only the one requested native destination and privately prepares the source
acknowledgement before writing. The native material definition supplies the
initial state bytes. Only an observed successful `World::set_cell_state`
followed by matching stored-material readback allows the prebuilt source
acknowledgement to replace the live Model.

A capacity failure, refused write or blocked destination retains the parcel.
Successful targets form an explicitly accounted completed prefix/subset;
later failures do not undo completed World writes or consume unexecuted
targets. Repeating a completed serial refuses as stale instead of duplicating
matter. If a native write throws after the material did reach authority, the
helper acknowledges that observed fact and stops with an exceptional-write
receipt so the host can inspect the World before continuing.

This is an in-process transfer contract under a serialized owner. It is not
a crash-atomic two-store persistence protocol. A complete session save must
bind the Model's Returned ledger to the corresponding native World state and
the host's outstanding placement obligations. The helper does not provide
distributed locking, overwrite policy, nearest-free-cell search or general
ObjectShard deposition.

**Material-state limit:** the present airframe fixture stores material identity,
strength and custody. It does not retain arbitrary native cell state bytes,
temperature, wetness or burning history. Returning an authored solid uses that
material's defined initial bytes. Extending this mechanism to arbitrary
extracted native matter requires a versioned condition-state payload and its
own tests. Material counts and masses are preserved by the current contract;
lossless migration of every material-specific condition is not claimed.

The World-return helper accepts integer destinations, not a ballistic solver.
It does not inject the parcel's optional point velocity into unrelated native
material laws. The integration owner decides the admitted spatial/velocity
policy while retaining blocked matter. The
[actual World-return corpus](../../native/tests/airframe_lab/test_world_return.cpp)
covers mixed materials and default bytes, occupancy/body masks, partial chunk
capacity failure, stale/repeated delivery, native World reconstruction,
fragment-origin transformed targets and repeated owner replacement.

## Secondary damage to an existing fragment

**Current candidate source; later source-specific qualification is recorded below:**
[`airframe_fragment_damage.hpp`](../../native/include/cybersand/airframe_fragment_damage.hpp)
adds a conservative bounded policy around the raw native edit primitive.
The core Model preserves exact fragment custody after raw edits, including
a state whose remaining cells are disconnected. It does not independently
decide how many physics bodies should replace that fragment.

`inspect_fragment_integrity(model, id)` traverses only that fragment's cells
within the 4,096-cell roster and reports its connected-component count.
`apply_fragment_damage` requires the current host generation, exact
revision/signature, one existing fragment ID and edits belonging only to that
owner. It stages all edits and any ensuing demotion privately.

| Post-edit fragment state | Accepted policy result |
|---|---|
| One connected remainder | Retain the fragment ID; the updated snapshot supplies shape and mass properties |
| More than one connected remainder | Demote every remaining cell of that fragment to accounted pending debris and request retirement of its one body |
| No remaining cells | Retire the empty body; the damage parcels already account for all its matter |
| Identity, ownership, geometry, serial or debris-capacity failure | Refuse the entire event with zero committed changes and no body-retirement action |

The policy creates no child rigid bodies. It deliberately uses a conservative
cellular return when an existing fragment becomes incoherent; recursively
promoting large daughter fragments would require separate general fragmentation
ownership. The earlier impact parcels and the demoted remainder retain the
same source-fragment provenance.

Available pending-debris capacity is supplied by the caller. If the complete
staged event cannot fit, both the initial cut and the demotion roll back.
A failure on the second internal transition reports the original live revision,
not a revision reached only in private scratch. The 128 exact-rectangle limit
still applies while validating the initial cut; the helper does not bypass it
because a possible later demotion would reduce geometry.

A raw damaged-state restore can therefore require admission repair before
creating its body. Calling the helper with no new edits demotes an already
incoherent restored fragment through the same accounting contract. After an
accepted result with `retire_body = true`, the host must remove or stop
publishing that body before another simulation step and retain each parcel's
captured release placement. A coherent result still requires a shape/mass
refresh under the established physics owner.

The [focused policy corpus](../../native/tests/airframe_lab/test_fragment_damage.cpp)
covers a connected crack/corner loss, a severed dumbbell, atomic capacity
refusal and retry, raw-state reconstruction repair, complete loss, wrong-owner
edits, replay, revision exhaustion during staged demotion, exact collider
capacity and repeated replacement/contact cycles. These tests are separate
from the earlier raw fragment-damage provenance witnesses.

## Refusal and reconstruction invariants

`Model::restore` consumes application-owned `State` values. It revalidates the
authored/current roster, material and strength definitions, custody,
region/anchor/support references, serial uniqueness and capacity. It then
derives connectivity, observations, geometry, mass and ledger again. It does
not deserialize a cached component result, collider handle, Rapier body,
contact manifold or opaque solver memory.

The validation and mutation contracts preserve the following invariants:

- Every originally empty slot remains empty, and every authored material cell
  has a valid exclusive custody category.
- Airframe and Fragment cells have positive remaining strength and no parcel
  serial; Fragment cells have a nonzero admitted fragment ID.
- Debris and Returned cells have zero remaining strength and a unique nonzero
  parcel serial below the next serial. Their fragment ID may remain as source
  provenance after its live body has disappeared.
- Current strength never exceeds authored strength. Invalid support targets,
  support cycles, duplicate anchors/regions, invalid attachments and malformed
  bounds refuse reconstruction.
- Revisions and generated IDs do not wrap. Capacity or exhaustion refusal
  preserves the previously accepted State and snapshot.
- Derived exact geometry and count/mass accounting must pass before a candidate
  State becomes visible.
- A component ID is meaningful only in its source snapshot. Body reservations
  additionally bind the host generation, revision and signature.
- Reset, restore and World replacement require the host's normal generation and
  ownership reset. Native cell IDs alone cannot identify a lease from an
  abandoned physics session.

The [structure corpus](../../native/tests/airframe_lab/test_structure.cpp)
tests strict restore, damaged-state reconstruction, deterministic edit order,
invalid input, refusal atomicity, analytic mass/inertia and custody transitions.
The [scenario corpus](../../native/tests/airframe_lab/test_scenarios.cpp) runs
the monoplane, unpowered glider, twin-engine proxy and heavy proxy through
named damage specimens and repeats damage with existing fragment custody.

Engine/payload release specimens cut the bounded exterior attachment seam,
preserving the attachment's matter for a later transfer. Tail loss cuts the
local row ahead of the tail, preserving a detached tail component. This avoids
treating a removed marker cell as proof that every material path was severed.
The unpowered glider explicitly refuses engine loss. The small monoplane nose
engine may remain below promotion size; twin/heavy pods and the 12-cell payload
fixtures provide coherent detachable candidates. These are specimen
expectations, not general promotion laws.

A native structural save is not sufficient to reconstruct a moving session.
The host must also persist admitted application values for coherent body
poses/velocities, outstanding parcel placements and attachment states, and
reconstruct them through its normal physics owner. The
[session codec](../../godot/scripts/airframe_lab/session_codec.gd) is the narrow
value-validation seam. Actual World reconstruction remains a distinct
material-state operation. Claims of exact whole-solver replay or durable
cross-owner atomicity are outside this contract.

## Reuse disposition and remaining limits

These dispositions identify donor primitives for selective downstream adoption.
They do not change branch disposition or substitute for integration acceptance.

| Primitive | Disposition | Evidence and precise limit |
|---|---|---|
| Bounded native material roster, deterministic batch damage and explicit custody ledger | **PRODUCTION CANDIDATE** | Reconstructed-source Linux/MSVC corpus and Linux sanitizers at the checkpoint below; applies to authored solid cells within fixed bounds |
| Exact collider cover with atomic capacity refusal | **PRODUCTION CANDIDATE** | Raster-cover and saturation tests; maximum 128 aggregate rectangles; no approximate collider fallback |
| Cached mass, centre of mass and unit-square inertia | **PRODUCTION CANDIDATE** | Analytic and fixture reconstruction witnesses; unit mapping, body momentum and solver update remain downstream |
| Separate material connectivity and authored structural support | **CANDIDATE** | Skin/spar/control topology has distinct observable outcomes; four-neighbour planar model, authored support abstraction and full bounded roster rebuild |
| Local load-path routing | **CANDIDATE** | Deterministic path, critical-cell and overload witnesses; the numeric lever/strength mapping remains a laboratory proxy without calibrated structural units |
| Reserved component transfer and parcel provenance | **PRODUCTION CANDIDATE** for the native custody transition | Exact source/identity/capacity tests; body allocation and lifetime stay with the existing physics owner |
| Acknowledged actual World return | **PRODUCTION CANDIDATE** within the stated owner boundary | Real native writes/readback, blocked targets, failure accounting and reconstruction tests; default material state bytes, 64-parcel batch, 128 × 128 tray, no crash-atomic durable protocol |
| Incoherent existing-fragment demotion | **CANDIDATE** | Fresh Linux/MSVC and Linux sanitizer corpus at 1e6f3ade below; actual host retirement and parcel-placement integration retain separate runtime gates |

The current work envelope depends on the aircraft roster and the fixed region/
fragment caps. Connectivity does not flood-fill the large World. Rebuild and
load routing use bounded temporary vectors, so this research implementation is
not an allocation-free hot damage path. Exact rectangle construction and
content hashing have bounded local cost. The sparse input batch can amortize
multiple edits into one publication; further incremental rebuild work should
be justified by measured damage cadence.

A consumer should keep separate measurements for damage preparation,
connectivity/geometry rebuilding, regional aerodynamic update, physics stepping,
body/collider churn and actual material deposition. A small native rebuild
time is not evidence that a many-aircraft scene, high-speed contact sequence
or renderer meets a target frame budget. The lab has no acceptance result for
an owner-operated physical Windows flight/destruction session.

## Source-bound native qualification

**Measured 2026-12-01:** recovered source
[`ce41bddc4503c0770cbb86840f9d231a23353d02`](https://github.com/techrote/cybersand/commit/ce41bddc4503c0770cbb86840f9d231a23353d02)
passed the focused native corpus on GitHub-hosted Linux and Windows/MSVC in
[run 46557240306](https://github.com/techrote/cybersand/actions/runs/46557240306).
The source-bound receipts report unchanged source for the executed campaign.
The structural, aerodynamic, breakup and scenario suites additionally passed
Linux ASan/UBSan with leak checking enabled. The actual World-return suite
passed ordinary native compilation/execution on both platforms; that run does
not supply a sanitized World-return result.

| Focused structural/material witness | Recorded result at that source |
|---|---|
| Structure | 249,984 assertions across 15 cases; 4,096 stress operations and 512 damaged reconstructions |
| Named scenarios | 403,487 assertions across 63 cases; four fixtures, 15 scenario names, 59 accepted fixture/scenario combinations and one explicit unpowered-engine refusal |
| Actual native World return | 12,695 assertions across six cases; 297 observed native placements and 32 owner-replacement cycles |

The full campaign also includes the independently owned aerodynamic and
breakup suites. The
[native runner](../../tools/airframe_lab/run_native.py) retains source hashes,
compiler commands, executable identities and structured results. Its workflow
is [`airframe-destruction-native.yml`](../../.github/workflows/airframe-destruction-native.yml).
Published earlier local observations do not qualify different recovered bytes.

The secondary fragment-integrity/demotion helper and its focused test were
added after ce41bddc. Fresh
[run 46558016315](https://github.com/techrote/cybersand/actions/runs/46558016315)
at source
[1e6f3adef6236ee652f8e1610834f79aebf134e0](https://github.com/techrote/cybersand/commit/1e6f3adef6236ee652f8e1610834f79aebf134e0)
passed all six native suites on Linux and Windows/MSVC. Five focused Linux
ASan/UBSan suites passed with leak checking enabled, including fragment damage.
That new suite records 6,292 assertions, 129 retained-coherent events,
66 incoherent demotions, one empty retirement, 64 replacement cycles and zero
recursive child bodies.

The [mission handoff](../research/pixelflyers-airframe-destruction-lab.md)
owns runtime/evaluator qualification, CCD limits, comparative coefficients,
performance interpretation and integration disposition. Actual Rapier execution,
graphical evaluation and complete mission handoff retain separate qualification
custody. Native success and hosted Windows execution do not establish physical
owner flight-feel acceptance.
