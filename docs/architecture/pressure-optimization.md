---
title: Bounded pressure cache and Water motion certificates
status: Current
document-kind: design
scope: Accepted-main LCB-002 cached and cached_dormant implementation — derived head and sealed-component caches, conservative motion certificates, execution identity, source-qualified cost and remaining product/platform boundaries
canonical-for: [pressure-optimization, pressure-motion-certificates]
last-reviewed: 2026-12-04
related-documents: [pressure-flow-v1.md, liquid-solver-family-policy.md, liquid-state-transition-matrix.md, liquid-prepared-setup-and-receipts.md, ../reference/configuration-reference.md, ../reference/invariants.md, ../audits/2026-10-25-lcb002-pressure-variants.md, ../audits/2026-11-04-lcb201-pressure-idle-cost.md]
---

# Bounded pressure cache and Water motion certificates

## Source and admission boundary

**Accepted on main through [PR #253](https://github.com/techrote/cybersand/pull/253)**
at merge66051129, with the moving-mask gas correction, source-matched runtimes,
full exact-head gates and independent review. Accepted Brine union #250 later
merges as dc915f2b with the same pressure law. The branch checkpoints below
retain their historical source, cost/failure and then-pending acceptance scope;
they do not constitute new full-host/Web or universal speedup evidence.

**Historical checkpoint on `codex/lcb002-pressure-variants`; Windows/Linux
scoped publication passed, while full ready-PR acceptance was then pending.**
[Publication run `40152121412`](https://github.com/techrote/cybersand/actions/runs/40152121412)
executed import plus all13 required cases on each target OS; the
[dated publication record](../audits/2026-10-25-lcb002-pressure-variants.md#source-matched-windowslinux-publication--2026-10-25)
binds source `8354e3a6`, bot append `d726bf34`, exact payloads and strict coverage.
This branch extends the accepted #246 native
contract. Water admits `pressure_flow_v1` variants `reference` (0), `cached` (1)
and `cached_dormant` (2), with the same physical parameters, material stages,
gas identity and Water quantity law. Other material/family compatibility remains
source-derived; unsupported requests refuse before session replacement.

The ordinary native `WorldConfig` Water policy remains `freemass_v1`. Desktop
gameplay selects its Wave profile separately; the explicit `--workbench` launch
configuration is described in the PF renaissance section below. A cache miss or
incomplete derived result executes the complete admitted pressure reference operator.
Reference capacity failure retains the failed-World quarantine contract. These
variants never substitute FreeMass, a default material kernel or GDScript.
The [pressure reference](pressure-flow-v1.md) owns the physical law; this page
owns the additional derived execution mechanisms and observations.

| Piece | Source owner |
|---|---|
| Requested budgets, execution version, counters and copied status | [`pressure_optimization.hpp`](../../native/include/cybersand/pressure_optimization.hpp) |
| Sparse index, dirty closure, certificate invalidation/proof, extension identity | [`world_pressure_cache.inc`](../../native/src/world_pressure_cache.inc) |
| Preallocated index/component state | [`world_pressure_cache_state.inc`](../../native/src/world_pressure_cache_state.inc) |
| Sealed-component discovery reuse | [`world_pressure_gas_cache.inc`](../../native/src/world_pressure_gas_cache.inc) |
| Reference preparation and shared authority reducer | [`world_pressure.inc`](../../native/src/world_pressure.inc) |
| Native acceptance | [`test_pressure_optimization.inc`](../../native/tests/test_pressure_optimization.inc), [`test_pressure_gas_cache.inc`](../../native/tests/test_pressure_gas_cache.inc), [`test_pressure_variants_acceptance.inc`](../../native/tests/test_pressure_variants_acceptance.inc) |
| Copied Godot observations | [`pressure_optimization_inspection.inc`](../../godot/native_extension/pressure_optimization_inspection.inc) |
| Total-cost apparatus | [`lcb_pressure_optimization.cpp`](../../native/bench/lcb_pressure_optimization.cpp), [`pressure_optimization_cost.py`](../../tools/lcb/pressure_optimization_cost.py) |

## Derived heads and conservative fallback

The owner indexes resident chunk coordinates into sparse column and row groups.
It marks affected columns and repairs their complete vertical closure, including
foreign-liquid boundary loads. A changed base head dirties the corresponding row
closure. Final heads use the reference interpolation and feed the same motion
kernel. Required wake scans still run every tick, including cache reuse ticks.

Dirty group queues and bitmaps have admitted capacities. An incomplete index or
insufficient repair budget selects a complete reference preparation before
publishing a partial head answer. The snapshot distinguishes cold, pending,
ready, reference-capacity fallback and reference-budget fallback. Those statuses
describe derived execution, not a different physical solver.

## Sealed gas discovery reuse

The cache reuses only the BFS discovery of a proven unchanged, sealed positive-ID
component at its actual first reference seed. Global resident seed census/order,
union/identity reduction, ancestry/history and final relabelling remain the
reference operations. This implementation therefore retains global work; it is
not an O(affected-region) claim for the complete gas operator.

Each cached member is an 8-byte chunk-slot/cell-index pair. Component bounds plus
one chunk and a preallocated dirty-chunk queue conservatively revoke membership
when labels are erased, components join or paused resident chunks change. The
component/dirty-chunk proof has its own pair budget. Missing or stale members,
or a dirty BFS reaching an assumed clean component, request one complete
uncached restart **before** authoritative gas reduction. Successful fallback
uses an explicit flag rather than an exception as control flow.

A whole-operator fixed point requires both table/topology and final gas labels
to be unchanged, with no discovery allocations. This includes final sanitation
of unvisited labels whose compartment retired beneath a body mask; reference,
cached and dormant variants share that authority repair. Still-live masked
labels remain intact. The [repair evidence](../audits/2026-10-25-pressure-moving-mask-gas-retirement.md)
retains the six-arm failing control and pending acceptance. Equal compartment amounts alone
do not establish that fixed point. Gas resolution revokes all Water motion
certificates because a remote volume/gauge change can alter a local gradient.

## Motion certificates preserve ordinary obligations

`cached_dormant` can skip only the pressure motion stage of a Water update.
Chemistry, material lifecycle, WaterUpdate events, other liquids and ordinary
scheduler ownership continue. This confers no generic region/chunk skip authority.

A fresh proof requires full Water, zero cohesion, zero flow and zero overfill;
the relevant prepared head; closed down/diagonal/lateral destinations; and a
gradient inside the reference start dead band. Any body mask within the 5×5
stencil declines the certificate. Failed gravity and diagonal probes can report
stationary body contacts and signed impulses even when the Water pixels do not
move. Pixel stability or zero rounded transport is therefore insufficient.

Pending explosion obligations and non-unit Water cadence decline the shortcut.
An actual same-job mutation touching the stencil immediately takes ordinary
motion, rather than proving against a pre-tick head after local writes. Owner
barriers revoke neighbouring certificates for producer edits and head changes.
Reconstruction never restores cached certificates as authority.

**Execution version 3** retains the earlier bounded proof retry law. A cold
or invalidated stencil first takes one eligible ordinary visit. A failed complete
proof defers eight further eligible visits before retrying. Only the exact valid
tag can skip motion; countdown bytes transition directly to cold, never to valid.
Changed inputs restart warmup. These constants control derived work, not physics,
rest tolerance or simulation cadence.

Execution3 also admits the whole certificate layer. Unusable heads/index disable
it without stamping certificate arrays. Cached1 allocates no unused certificate
buffer. While disabled/cold, producer or gas invalidation marks contents cold in
constant time; reactivation performs one bounded, charged cold reset before any
certificate read. Actual Water material calls in a preceding tick are required
before cold activation, so an already sleeping zero-visit World does not pay
periodic full-resident resets.

Each eight-eligible-tick trial charges one work credit per invalidated certificate
cell (including cold reset),40 per complete proof attempt and one per valid reuse;
each actually saved motion call supplies eight credits. A positive-cost zero-saving or
credit-deficit window suspends the layer for32 eligible head ticks. All ordinary
motion, body probes, material/cadence work continues while suspended. Uncertain
arithmetic conservatively declines admission. These are fixed deterministic
**work-budget weights**, not measured nanoseconds or a proof of wall-clock
break-even on every machine. Final total-cost measurements remain required;
slower outcomes stay visible.

## Capacity, storage and identity

| `WorldConfig::pressure_optimization` field | Default | Outcome when incomplete |
|---|---:|---|
| `index_chunk_capacity` | 4096 | Complete reference preparation |
| `head_repair_cell_budget` | 268,435,456 (2^28; 4,194,304 before PF renaissance O1) | Complete reference preparation |
| `gas_member_capacity` | 1,048,576 | Complete gas discovery |
| `gas_invalidation_pair_budget` | 4,194,304 | Complete gas discovery |

Scratch is reserved at admitted construction/preparation boundaries. There are
no per-cell locks or atomics. The seven per-job counters occupy 56 bytes per
admitted job slot in pressure Worlds; 4096 slots use 229,376 bytes. An additional
pointer in each common job record is excluded from that56-byte worker record
and from `common_counter_bytes` (which reports the owner counter object only).
The benchmark does not expose a separate common-job pointer-capacity field;
this overhead is included in process RSS. Derived storage and owner counter
bytes are reported independently. Declared capacities exclude
allocator overhead, shared engine storage and process RSS; they are not a
complete World memory figure. C64-E8 and the default Cell carrier remain intact.

The native optimization identity retains encoding version 1 and its domain,
then hashes six little-endian u64 words: **execution version 4**, variant 1/2,
and the four requested budgets in table order. This distinguishes execution
semantics from the pressure physical parameters. Reference has no optimization
extension identity. Cache contents, timing counters and certificates are derived,
not serialized physical authority; save/restore rebuilds them conservatively.

The full physical hash still distinguishes the applied family/variant policy.
Requested optimization budgets and their execution identity are bound separately
by native receipt/readback, not added to physical authority: changing only a
budget changes the extension digest while leaving the physical hash equal.
Named comparison projections separately support pressure-variant equivalence
at the same tick and static-content observations across ticks. Neither is a
replacement for the complete continuation hash or an authorization to skip work.

## Readback and measurement

`World::prepared_pressure_head(x,y)` copies one existing derived slot, with
`FamilyUnavailable`, `NonResident`, `NoHead`, `Unresolved` or `Prepared` status.
`copy_pressure_head_chunk_coordinates(span)` copies the actual resident roster
without allocation; insufficient output capacity leaves the span untouched and
returns the required count. Consumers can sort the copied values and cover chunks
made resident by gas discovery as well as authored/preallocated regions.
A valid zero head is distinct from no head. Numeric Water mass units are meaningful
only for `Prepared`; unresolved interpolation sentinels retain their explicit
status. The value is from the last pre-kernel preparation and can be stale after
transport or host writes, or unprepared after restore. The getter allocates and
prepares nothing and grants no freshness or skip authority.

The exclusive native adapter owner can call `inspect_pressure_optimization()`
for copied status, actual optimization identity, requested budgets, observed
capacities and53 cumulative work counters. The separate `certificate_admission`
dictionary exposes the actual enabled/cold state, trial/suspension, fixed weights
and current/last window charge/credit. Certificate buffer capacity is explicit;
cached/reference arms report zero. Schema 1 encodes all unsigned budgets,
capacities and counters as **decimal strings**, preserving the entire native u64
range instead of narrowing through Godot's signed integer. Status/version fields
are small integers. Counter differences describe a measured interval; attempts
count complete local proofs, while declines also include warmup/backoff and
mandatory-obligation deferrals.

`get_liquid_comparison_hash(1 or 2)` returns a 16-digit hexadecimal projection.
Unknown IDs or an unavailable World return an empty string. Readback exposes
neither mutable World storage nor certificate authority. The owner must serialize
these calls with simulation as with the existing pressure inspections.

The total-cost apparatus uses one immutable optimized binary for all three arms,
rotates order across five replicates at workers 1/4, and times complete ticks.
Constructor/setup, host edits and verification are separate intervals. It retains
cold initialization, warm repair/validation, disturbed continuation, explicit
capacity/budget fallback, allocation counters, declared memory and process RSS.
Actual task-claiming participants are reported independently of configured workers.

Six registered profiles cover awake stationary Water, ordinary sleeping Water,
two sealed rooms with a local edit, remote gas plus moving native masks, continuous
topology churn and four explicit fallback subcases. Every raw replicate and
slower result is retained. Old execution1 measurements remain tied to their
source and cannot be reattested as execution3 performance. Execution2 correctness and
fixture qualification likewise keep their earlier source identity. Numerical prepared-head
discrepancy and declared-region net Water boundary balance are separate observations;
neither should be inferred merely from equal projections or work counts.

## Current-main cost at host scale

The [4 November #201 idle-cost record](../audits/2026-11-04-lcb201-pressure-idle-cost.md)
measures accepted main `3da7e7be` at the #370 quiet-pool scale (1024² prepared
domain, chunk 128, 100 resident chunks). It finds that Water sleeps in every
variant. Reference cost is then entirely serial `prepare_pressure_tick()` work:
a complete gas operator plus a full column/row rebuild over all resident cells.
Cached and cached_dormant skip both after a gas fixed point. They still run the
sleeping-block wake scan in `compute_pressure_heads()` every tick, which is their
quiet floor. Dormancy adds nothing for sleeping Water.

Any gas-flagged producer edit, including every native body-mask install/clear,
forces a complete gas pass. Every gas pass marks all columns dirty and makes the
certificates cold, so frequent boundary or mask changes return the cache to
roughly reference cost. The numeric results, same-law parity and the
**Planned** P1/P2 proposals (wake-summary elision; narrowed gas-triggered
revocation) are owned by that record. **Execution version 4** (below)
implements P1/P1b; P2 remains Planned.

## Execution version 4: sleeping-segment wake summaries

**Source state:** in this change set (#201 P1, PR #382). It is Current on main
only once merged, and only with that PR's republished runtimes and gates.

Cached and cached_dormant keep one derived **wake-clean bit per indexed cell**
in `PressureCache` (`world_pressure_cache_state.inc`), reserved at construction.
Every index rebuild zero-fills the bits within that reservation, so there is no
tick-time allocation; they are never serialized. In `compute_pressure_heads()`,
the state-only wake loop skips a sleeping row segment whose bits are all set.
It sets bits only after a complete negative scan, and clears them for active
blocks.

Any change to a wake input clears bits:
- producer, host and explosion writes and body-mask edits clear their rows, with
  columns widened by ±2 across horizontal seams;
- a changed final head clears its row at x±2;
- every gas pass clears all bits;
- membership changes, cold state, fallback and restore rebuild the index.

Elision requires `sleep_after_quiet_ticks >= 2`. All bit writes happen on the
serial owner. Wake samples in the scanning cell's own chunk read it directly,
without a chunk-map lookup (P1b, all variants, identical values).

Wake decisions, and therefore physics, equal reference. The certificate law
above is unchanged from execution 3. The
[P1 evidence record](../audits/2026-11-04-lcb201-p1-wake-summaries.md) owns its
controls, mutation checks, cost and the remaining small overhead under
continuous index churn.

**In-app result (2026-11-04).** Before the desktop host fix below, the worker
made the cache cold twice per step, and in-app cached/dormant cost more than
reference. With the committed #390 fix and P1, the in-app cached quiet-pool
step is ≈0.9 ms at the 60 Hz cap (one headless Windows run per variant, in the
[P1 evidence](../audits/2026-11-04-lcb201-p1-wake-summaries.md#full-host-cohort-the-per-step-region-flip)).

**Desktop host interaction (2026-11-04).** The desktop worker used to write the
camera window and then the scenario's fixed interest on every step. Each
`World::set_simulation_region` selected-core change calls `cache->cold()`, so
in-app cached/dormant cost more than reference. The worker now leaves a
fixed-interest scenario's region to the scenario
([region-flip record](../audits/2026-11-04-lcb201-region-flip.md)). A moving
camera window still makes the cache cold whenever its selected cores change.
Narrowing that native invalidation is a separate, unimplemented follow-up.

## Acceptance and remaining application work

The [dated branch evidence](../audits/2026-10-25-lcb002-pressure-variants.md) owns
executed test, campaign and runtime identities, preserved failures and missing
gates. Native tests include remote heads/drains, sparse negative-coordinate
seams and interest changes, narrow/broad communicating basins, incoming momentum,
gas venting into an already certified target, cadence/chemistry/conversion,
pending events, reconstruction and moving/rotating native masks.

Native mask parity does not establish actual Rapier rotation/displacement or
full application constructor support. Those host/platform checks remain #202
and integrated #203 work. The full ready-PR Documentation/provenance, Native,
Windows/Linux Godot and applicable Water apparatus gates remain required before
this branch merges. Current defaults and earlier pressure characterization
retain their original source/artifact qualifications.

## Camera-only derived-cache retention (#201 / PR #405, 2026-11-07)

A selected-core change by itself does not mutate PressureFlow derived-state
inputs. The #405 candidate removes only the selected-camera-core
`pressure_->cache->cold()` call in `World::set_simulation_region`; the settled
discovery inclusion wake and all actual authority-change invalidations remain.
There is **no** new global/thread-local chunk pointer cache, and the accepted
dense directory, chemistry lookup, C1024/C2048 and default FreeMass are unchanged.

On current main `e90abd9d25702a9a92e8a3cfe0aaa5e45a277b9d`, the counterbalanced same-runner B–C–C–B native
comparison [42353922828](https://github.com/techrote/cybersand/actions/runs/42353922828)
measured +89.76% cached and +89.70% cached_dormant median tick improvement at
camera speed 16 cells/tick, with exact normalized PressureFlow and Water outputs.
Static, FreeMass, inertial and no-camera gas-free controls were within about
0.4–2.0% of baseline. These data do not claim Windows/Godot performance,
universal speedup or cross-platform gameplay replay exactness.
See the [current-source transition audit](../audits/2026-11-07-pr405-current-main-reconciliation.md).

## PF renaissance candidate (PRESSUREFLOW-PERFORMANCE-RENAISSANCE-001, 2026-12-03)

**Source state:** owner-authorized admission candidate
[PR #920](https://github.com/techrote/cybersand/pull/920), branch
`claude/pressureflow-performance-renaissance-001`. On 2026-12-04 the owner
accepted the selected Water feel and authorized admission after reconciliation,
source-matched runtime publication and all applicable final-head gates. This
prepublication checkpoint does not claim a completed mainline merge. The
[reconciliation record](../audits/2026-12-04-pf-production-reconciliation-001.md)
binds protected source and admission scope; the
[original evidence and optimization register](../audits/2026-12-03-pf-renaissance-001.md)
retain measurements, rejected experiments, adverse results and earlier gaps.

Exact changes (physical hash streams equal to main for default configuration):

- **O1/O1b head-repair selection (execution version 5).** The default
  `head_repair_cell_budget` is now 2^28 cells. A complete cached repair is
  estimated at about twice the resident cells; with the old 4 Mi default every
  World above 2048×1024 (C128) fell back to the reference operator on its
  warm-up rebuild, went cold and repeated that every tick, even when settled.
  Estimates at or below `kDenseRepairFloorCells` (4 Mi) keep the v4 choice.
  Above it, a dense repair (dirty columns ≥ 3/4 of indexed cells) uses the
  reference operator, except an admitted warm-up after an index rebuild; a
  dense tick right after a warm-up backs further warm-ups off for 8–256 ticks.
  Budget 0 still forces the reference fallback. Identity digests change.
- **O2 inline lookups.** `address`, `find_chunk` and private
  `material_at`/`obstacle_at` are inline in `world.cpp`; the public
  `stored_material`/`transient_obstacle_at` forward to them.
- **P2a warm fixed-point gas.** A gas pass that is a fixed point (no
  compartment, label or chunk-allocation change) no longer marks every column
  dirty, resets every wake bit or colds dormant certificates. Mask and producer
  edits keep their own precise invalidation. This narrows the Planned P2 above
  only for the unchanged-result case.

Approximate gas modes (owner direction 2026-12-03: gas only needs rough
air-pocket preservation). All default off; each non-default value enters the
physical hash domain and is not serialized (restore with the same execution
configuration):

| `WorldConfig` field | Range (default) | Effect |
|---|---|---|
| `pressure_gas_cadence` | 1..16 (1) | Gas topology passes run only when `tick_index % cadence == 0`; labels and gauges persist between passes. |
| `pressure_gas_atmosphere_cells` | 256..16384 (16384) | Empty regions larger than this are open atmosphere (~STP). |
| `pressure_gas_atmosphere_recheck` | 0..64 (0) | With N ≥ 2, a region reaching a cell still labelled atmosphere is atmosphere at once; every N-th pass floods completely. |

The desktop Workbench exposes **Fast PF gas** (cadence 4, recheck 8) as a staged
construction option; the adapter also accepts the three integers individually.

### Experimental alternate solvers (PF renaissance B1/B2, 2026-12-03)

Both are opt-in `WorldConfig` modes in the #920 candidate. Their construction
options are outside the save format and marked in the physical hash domain.
Neither is PressureFlow-exact; B1 remains a separate native-only experiment.

- **B1 `bulk_pressure_pockets`** runs the `wave_flow_v1` strip-parallel engine
  on a gas-enabled PressureFlow Water policy (Wave admits the PF carrier only
  in this mode). PressureFlow's uncached gas topology keeps trapped air; a
  pocket's gauge is added to the head of the Water stack directly below it,
  and cells Wave drains become vacuum. Wave's head response is limited to the
  top `active_rows` of a stack, so deep pressure does not reach pockets.
  Native-only (no Workbench switch).
- **B2 `pressure_bulk_transport`** keeps PressureFlow's prepared head field
  and gas topology and replaces only the per-cell Water kernel with
  `world_pressure_bulk.inc`. Per tick: a read-only covered pass; a row task
  per 16-row band (PF velocity update from an array stencil equal to
  `pressure_lateral_gradient` plus a B2-only overfill stiffness head, one
  momentum or surface-levelling proposal per cell, incompressible-chain
  acceptance where a cell takes its visible room plus its own accepted
  outflow, resting cells may compress and moving cells only 1/16 cell, and a
  refused push hands its momentum to the cell ahead); then a column task per
  chunk column, even chunk columns before odd ones (gravity straight and
  diagonal, downward compaction of touching runs, and a run-level overfill
  relay venting at most one cell per tick into the lowest nearby open
  surface cell, gas-pocket gauge permitting). Mass moves only between owned
  cells (a diagonal fall may write the idle neighbour column's edge), so the
  Water quantity is conserved exactly; the owner applies the population and
  visible/overfill ledger shift, render dirt, activity, perimeter wakes and
  head/gas invalidation. Worker-count deterministic. It omits coherence,
  Water-kernel reactions and flow mixing. Workbench switch: **PF bulk**.
  Water in a falling run keeps its sideways velocity and never compresses or
  compacts; it falls as a unit at a per-cell speed (`PressureChunk::fall`,
  hashed and serialized) that gains gravity each tick up to Ballistic Water's
  cap, and turns into a sideways splash on landing. A covered cell beside an
  open drop at atmospheric pressure spills diagonally so faces over a lip
  draw down; face release skips falling Water. Sideways, B2 weighs head and
  air gauge 4× in the push (half Ballistic Water's gravity; overfill
  stiffness unchanged), and deep Water (≥ 4 rows of head) beside open
  atmospheric Empty or a sheet already falling over a lip leaves at its
  Torricelli speed (capped at one cell per tick), so open faces draw down and
  pours leave a lip as a thrown sheet. Each row band then gives every edge
  zone (cells within 16 of an open face found that tick) six extra
  transport-only sweeps: supported Water there moves up to seven cells per
  tick sideways, never across the zone's ends, never out of a cell with Water
  above it, and falling Water is left alone, so the stretch before a lip
  outruns the body and the surface draws down over the lip. Opt-in
  `pressure_bulk_inertia` (Workbench **PF bulk inertia**) keeps sideways
  velocity up to `kBulkFlowCells` (6) cells per tick — each cell per tick above
  one is a transport sweep over the runs of supported Water that fast —,
  smooths the body's pressure gradient over 8 cells inside Water (column heads
  under a ragged surface are cell-scale noise; within two cells of air, solids
  or gaps the stencil stays), launches open faces as Ballistic Water at their
  Bernoulli speed sqrt(2gd + u²) when Bulk ballistic pour is on (own per-band
  budget, spawning in the face cell) with six gravity-free coyote ticks
  (peeled sheets three; coyote is saved and hashed per parcel in inertia
  Worlds), peels a whole face column off as a blob once its bottom cell
  spills over an open drop, tapers the edge zone (48 cells, four moves fading
  linearly from full at the face to none at the zone end, so no step at the
  zone boundary), and lets a landing splash reach the inertia speed. Face
  launches happen before any proposal in a band's first sweep: over a real
  drop (the open side stays open eight rows down within the band), the face
  cell and up to three cells behind it leave the grid at once as one
  overpacked parcel (`kBulkOverpack`; parcel quantity up to four cells in
  such Worlds), so the body flows into the gap that sweep; each band takes at
  most 4x pour launches and only its share of free parcel slots. A real open
  face needs open air (or a falling run) eight cells out with true air within
  the first four (`kFaceOpenCells`): a thin sheet over a lip counts, a slit in
  the body or a drain's falling column beside a pool does not. Inertia also
  uses up to six cells per tick (`kBulkFlowCells`) and a 16x head push within
  160 cells of a real open face, tapering to 8x beyond (`kPushReach`), and the
  Workbench raises Ballistic capacity to 32,768. A landing parcel's remainder
  that finds no room within the deposit radius joins the full Water it hit as
  overfill (the relay vents it at the lowest nearby surface) instead of
  climbing its Water column. Ballistic Water asks whether Water is falling
  from saved state only (fall speed, or the current cells: Water down to open
  Empty within 96 cells); the covered pass's falling bits answer only while
  the bulk pass runs, and any material change clears a cell's fall speed, so
  a restored World continues identically. Inertia off is otherwise the
  previous B2.
  The owner-approved `--workbench` launch starts PressureFlow Water
  (`cached_dormant`) with PF bulk, Bulk ballistic pour 8, PF bulk inertia and
  Ballistic Water capacity 32,768. Other entry points keep their existing
  selected Water policy and gameplay profile.
  Opt-in `pressure_bulk_ballistic_pour` (Workbench **Bulk
  ballistic pour**) turns sideways-moving falling-stream Water into Ballistic
  Water and lets Ballistic Water pass through falling streams.
  Owner-feedback revision and evidence: the
  [PF renaissance audit](../audits/2026-12-03-pf-renaissance-001.md#b2-owner-feedback-revision-2026-12-04-9d8306e75).

### Configuration, continuation and admission limits

The exact O1/O1b, O2 and P2a changes keep the ordinary PressureFlow law and
matched physical hash stream. The larger default derived repair budget and
execution-version 5 identities are intentional exact execution changes. The
approximate gas options, B1 and B2 are separate physical-law choices; **Fast PF
gas** remains off in the owner launch as well as ordinary construction.

`World::World` in `native/src/world.cpp` refuses B2 without PressureFlow Water,
with Wave/B1, or above 4×4 activity blocks per chunk. B2 bypasses the per-cell
Water kernel and therefore omits its coherence, reactions and flow mixing.
Native pool tasks own disjoint row bands or phased columns and call no Godot
APIs; the serialized native owner applies their quantity and activity changes.
These limits are unchanged by admission. Gas-on B2 is not a claim of exact
trapped-air fidelity or a substitute for the ordinary PressureFlow reference.

`WorldConfig`'s gas/B2 options are not serialized: construct a restore target
with the same options. B2 fall speed and inertia parcel coyote state are saved
and hashed. `World::pressure_bulk_falling` in `world_pressure_bulk.inc` uses
covered-pass bits only during the pass; outside it, Ballistic Water observes
saved fall speed/current cells. `World::reset_pressure_cell` clears stale fall
speed when material changes. The retained pour tests restore every tenth tick
through tick 100, with inertia both on and off. This scoped native continuation
contract does not turn an authored starting-canvas save or ordinary CYSD1 into
a complete application replay.

The [configuration reference](../reference/configuration-reference.md#pf-renaissance-construction-and-workbench-controls)
owns exact option ranges, launch overrides and the independent parcel/terrain
capacities. The [Water Lab guide](../operations/workbench-water-lab.md#pressureflow-renaissance-controls)
owns player controls. Historical same-machine measurements remain specific to
their source, scene, compiler, workers and configuration; the selected final
spike/restore correction deliberately retains the recorded cost trade-offs.
Fresh Linux/Windows runtime and final-head gates must qualify the actual
published source before mainline admission; older local DLL results do not.

## Moving pieces and dry rows (24 December 2026)

Two costs that grew with moving pieces, removed without changing a result:

- Composing the mask revoked every proof under every masked cell, twice a segment. The
  coordinator's ordered composition now compares old and new cover and renews only the
  cells whose cover changed. In a flooded tower with 41 pieces that part fell from 7.1
  to 1.2 ms a turn, and the slowest hundredth of turns from 37 to 28 ms.
- The bulk passes ask each row once whether it holds Water before asking anything of
  its cells.

`native/tests/test_pressure_mask_compose.cpp` runs both compositions side by side over
all three variants, with gas and bulk on and off, and compares the physical hash every
tick. Its printed histories also match the library before the change. A 420-turn tower
collapse was the same cell for cell. On screen that scene went from 43.5 to 49.9 fps,
against 54.0 on Wave Flow.
