---
title: Wave flow Water solver (experimental)
status: Current
document-kind: reference
scope: Current Wave Flow law, player defaults, bulk strip-parallel execution, admission, state and memory
canonical-for: [wave-flow-v1]
last-reviewed: 2027-01-01
related-documents: [liquid-solver-family-policy.md, pressure-flow-v1.md, inertial-cellular-v1.md, simulation-tick-and-threading.md, rigid-body-and-cellular-coupling.md, ../audits/2026-11-15-wave-mt-001-wave-flow.md, ../audits/2026-11-15-wave-mt-001-completion.md, ../audits/2026-12-31-waveflow-renaissance-2.md]
---

# Wave flow Water solver (experimental)

The [15 December Phase 4 preparation](../operations/wave-hybrid-phase4-admission.md)
records merged refinement/Hybrid source, canvas registration, temporary
unqualified runtimes and remaining spill disposition. It is source preparation,
not resulting-source runtime or mainline acceptance.

Wave Flow entered the shared Workbench through PR #631. New sandbox and Workbench sessions use the owner-approved gameplay profile with waterfall spill and ballistic release. Native callers opt in through `WorldConfig::wave_flow`; disabled Worlds keep their original kernels, physical hashes, save formats and memory use. Wave runs on the FreeMass carrier. The [ramp evaluation](../audits/2026-11-19-wave-water-ramp-003.md) records the default transition and the [Oil tank](../audits/2026-11-20-wave-oil-impinge.md) records the final playtest.

The additive C API and Godot evaluator expose the experimental law, worker and
substep selection, representative scenarios and copied native diagnostics.
The cumulative 010B native candidate adds exact CYPS6 continuation for admitted
Wave Worlds. Its 010C boat adapter uses a separately validated paired checkpoint;
see [save boundaries](../reference/level-saves-and-replay.md#bounded-native-boat-checkpoints).
These source-specific routes do not establish complete application or Rapier replay.
The [completion evidence](../audits/2026-11-15-wave-mt-001-completion.md) owns
historical implementation evidence; the [Astra takeover record](../audits/2026-11-15-wave-mt-001-astra-takeover.md)
and PR #631 ledger own resulting-source qualification. The
[original evidence](../audits/2026-11-15-wave-mt-001-wave-flow.md) is historical:
its timings and platform results do not qualify a later #618 candidate.

## What does the solver skip without changing the result?

Most of a live pool obeys the law in a way that is known beforehand. The passes in
[world_wave.inc](../../native/src/world_wave.inc) use that, with the row kernels of
[wave_rows.hpp](../../native/src/wave_rows.hpp):

| What | Condition | What it saves |
|---|---|---|
| Pool | One unbroken run of Water on a solid or the bottom of what is solved, every cell under its top Full before | The settle: the run is packed from the floor up, so its surface row and remainder say everything |
| Pack | The same run with loose Water above | The same, below the surface the loose Water lands on |
| Tail | `active_rows` + 1 exact full rows kept, at least four more below on a floor | Walking those lower rows |
| Deep row | A row of a strip with only solids and exact full cells below every responding band, no body, not the last row of its chunk | Reading, writing and moving anything there. Its heads are one number a column plus 255 a row, in `deep_base` |
| Quiet row | A deep row, or one without liquid | Its faces, all of them if the row beside it is quiet in the same way |
| Plain row | No cell of a material with a rule to run | The generic scheduler's scan, and a worker for a core made of such rows |
| Row kernels | AVX2; resting, sealed and falling pairs of cells, and falling beside air | Solving faces one by one |

Where a cell under a pool's top was not Full, what lies above it falls at most
`fall` rows, so the gaps below may add up to no more than that many cells. Water
over a solid cannot fall past it, so what is above and below settles separately.
A head is read through `head_at` by the hashes and the save. Every certificate is
derived, never hashed or saved, and ends with any write to the row or a wake.

`World::set_wave_full_solve(true)` solves everything literally and is the
reference. [test_wave_rows](../../native/tests/test_wave_rows.cpp) compares both on
random Worlds after every tick, and the vector kernels with their portable
versions. Without AVX2, and on the Web, the literal law solves every face. The
[journal](../audits/2026-12-31-waveflow-renaissance-2.md) has the measurements and
the faults found on the way.

## What it is, in one paragraph

Every existing Water law visits Water one cell at a time through the generic
kernel dispatch; the original experiment measured roughly 300–700 ns per visited cell on its stated machine. `wave_flow_v1`
instead solves all Water in bulk, in three simple passes over column strips,
and keeps one extra number per cell: the **flux** through its right-hand face.
Because that flux is remembered from tick to tick, a disturbance keeps moving
after the push that caused it. That remembered motion is what makes real waves:
two disturbances pass through each other, add where crests meet and cancel
where a crest meets a trough. There is no pressure solve, flood fill, gas
compartment or retained global pressure field. A local weight field is derived each round.

## Why this candidate

The original experiment compared three families before integration. These are
historical selection results, not final-candidate performance claims
([evidence](../audits/2026-11-15-wave-mt-001-wave-flow.md#candidate-comparison)).

| Candidate | Finding | Outcome |
|---|---|---|
| A. Parallelise `pressure_flow_v1` | At 2048² the cached+dormant variant measured 2.1 ticks/s on one worker and 5.7 on four in a dam break, and 8.5 ticks/s for a pool that is **at rest**. The cost is spread over serial preparation and the per-cell kernel, so more workers cannot reach the target | Not pursued |
| B. Whole-cell transport plus a separate coarse wave layer | A single height per column cannot describe caves, overhangs and stacked pools; whole cells quantise wave height to one cell, too coarse for interference | Analysed, not built |
| C. Local conserved mass with retained face flux | Standalone prototype: exact conservation, measured constructive and destructive interference, about five times faster than A on one worker before any optimisation | **Selected** |
| C without retained flux (ablation) | Levels correctly but transmits no wave at all | Rejected: momentum is what buys waves |

## The law

Mass is the existing fractional Water carrier (`state_a`, 255 = one full cell).
One round has three passes. A strip starts its next pass when it and the strips
beside it have finished the last one ([parallel execution](#parallel-execution)).
Each strip owns half the columns
of a contiguous chunk column (64 columns at the default 128-cell chunk size).

1. **Column pass** (owns its columns). For each column, bottom-up:
   - loose Water falls one cell;
   - a stack of full cells is treated as connected: a deficit left by sideways
     outflow is refilled from above in the same pass, so a deep pool never
     splits into two "surfaces";
   - excess is carried up to the surface, or stays as overfill under a solid
     ceiling. Extreme overfill is retained across that sealed segment if it
     cannot fit in one uint16 cell.

   Then, top-down, it derives each cell's **head**: the weight of the liquid
   resting on that cell's floor. Only a full cell carries what rests on it, so
   a falling curtain of thin cells exerts no pressure.
2. **Flux pass** (owns its faces). For each face between two cells in the same
   row: `flux += gain × (head left − head right)`, minus symmetric 1/128 damping,
   then limited (below). Only the top 32 rows of a stack originate a restoring
   response; exposed faces can pour. Two exceptions make rest possible
   ([coming to rest](#coming-to-rest)): small flux is damped hard and discarded
   across a level face, and a film on a solid floor levels directly.
3. **Apply pass** (owns its cells). Each cell gains what its left face carries
   and loses what its right face carries. Both sides evaluate the same pure
   function of the face, so mass is conserved exactly. Flux is held in 1/4096
   of a unit; the whole units a face moves in a round come from a stateless
   additive threshold sequence over rows and successive rounds. For a constant
   flux its average over all 4096 round phases is exact; a column's aggregate
   can still differ from its rounded total in any one round.

Why head is "weight above" rather than "height of the surface": moving one unit
sideways in a row then changes potential energy by exactly the head difference,
for any mixture of full, thin and falling cells. The retained flux therefore
cannot gain energy from a mis-stated surface. Three earlier variants that used
a surface height each pumped energy into the pool
([negative results](../audits/2026-11-15-wave-mt-001-wave-flow.md#negative-results)).

### Coming to rest

Law version 1 never came to rest once it had been disturbed. Each face rounded
its sub-unit flux to whole units with an independent random threshold. Across
the 32 responding rows that is about ±3 units of noise per face per round, and
the solver's deliberately low damping (1/128) amplified it into a permanent
slosh: adjacent columns traded about 25 units every few ticks, for ever. Only a
level pool that nothing had ever touched stopped being solved. Version 2 makes
rest reachable with four rules, none of which adds stored state:

| Rule | Value | What it does |
|---|---|---|
| Additive rounding | sequence over rows and rounds, per-column offset | Spreads thresholds to reduce the observed sampling noise; a constant flux has the same average over 4096 round phases, and rows remain out of step |
| Calm band (`kCalm`) | flux below ⅛ unit per round loses ⅛ per round | Absorbs what rounding leaves behind. A real wave is in this range only near its turning points, where its energy is in the heads |
| Rest rule (`kRestHead`, `kStick`) | heads within 1 unit and flux in the calm band → flux is discarded | Removes small momentum that would only flip a one-unit step; larger flux still follows the inertial law |
| Films | two partly filled cells on a solid floor exchange about ¼ of their difference with no momentum, while the donor exceeds the adhesion threshold and the difference exceeds 1 unit | Removes the long-lived creep of supported films; adhesion can leave an uneven residue |

Rest is exact: no cell changes and every retained flux is zero. That state is a
fixed point of the three passes, so a chunk at rest can stop being solved
without changing any later result. Measured consequences are in the
[completion record](../audits/2026-11-15-wave-mt-001-completion.md#2026-11-15-claude-review-rest-and-identity-repair).

The costs are deliberate and bounded. The rested pool regressions allow
neighbouring column totals to differ by one unit (1/255 of a cell). Supported
adhesion residue can remain more uneven, as described below. Ripples whose flux
never leaves the calm band (roughly 8 units of amplitude, 3% of a cell) die within
tens of ticks instead of fading slowly. A film has no waves at all.

### Limits that keep it stable

| Limit | Value | Reason |
|---|---|---|
| Responding rows per stack | 32 | Gravity can stay a true constant (wave speed ≤ ½ cell per round) instead of weakening with depth, which pumped energy |
| Inertia per face (`kCoast`) | 16 units per round | Small flows keep their momentum and make waves; large flows relax without overshoot |
| Downhill share | head difference ÷ (8 × responding rows) | The explicit-diffusion bound: two columns cannot swap places in one round |
| Pour into an empty cell | ¼ of the source cell | A pair of columns cannot invert |
| Adhesion threshold | 24 units with adhesion enabled; zero with it disabled | Stops continued thinning of a supported spill; the final residue can be below the threshold and can remain uneven |
| Receiver capacity | At most half its remaining uint16 capacity from each adjacent face | Simultaneous arrivals cannot overflow a cell |
| Sealed-stack inflow stop | Top mass at least 32,000 units | Stops additional inflow before the carrier limit |
| Derived head | At most 2²⁶ units | Bounds arithmetic for extreme legal sealed columns |

These are **bounded-approximation choices**, not physics. Their visible cost is
that bulk surges are sedate at one round per tick; see [limits](#limits).

The adhesion amount is a threshold for starting supported pouring or direct
film levelling, not a hard minimum mass. Like the per-cell Water law, a cell that starts above the threshold
can finish below it. Each film face uses the donor's mass before the apply pass;
two-sided outflow can therefore leave a supported row `[1, 25, 1]` at `[2, 23, 2]`,
or `[1, 32, 1]` at `[9, 16, 9]`. Quantity is unchanged. With adhesion enabled these
residues stop moving even though neighbouring masses differ by more than one
unit. Disabling adhesion wakes them and permits further levelling. The native
threshold regression checks both examples across strip and chunk seams with
one and four workers, including stable rest and region re-entry.

### Sealed passages

Water under a solid ceiling cannot rise, so inflow there becomes overfill. The
overfill adds head (stiffly, scaled by how many rows can respond) and pushes
onward. This gives U-tube equalisation with no pressure field. Its cost is that
a sealed passage temporarily stores extra Water as overfill. The ordinary
transport regime stays below the uint16 limit. For explicitly seeded extreme
volumes, a 64-bit column accumulator redistributes excess through the same
sealed segment up to 65,535 units per cell; it never discards quantity merely
to fit the preferred top cell. The derived head is bounded, so these extremes
are a numerical capacity contract, not a high-pressure physical model.

## Parallel execution

- Runs inside `World::begin_tick`, on the **existing** persistent worker pool,
  before the generic phased scheduler. No new threads.
- One dispatch runs every pass of the tick. Each job is one strip in one pass.
  It may start when the strip itself and its two neighbours have finished the
  pass before, so nobody waits for the whole World. A worker takes the earliest
  strip that is ready. Jobs depend only on earlier ones, so the earliest
  unfinished job is always running or ready. Worlds of chunks under 128 cells
  with a Hybrid drain slot keep a barrier after each pass, because that slot looks
  two strips away.
- The passes overlap, so their times are shares of the time the tick waited, by
  the work each pass did.
- Tasks are disjoint column strips. No pass reads anything another strip
  writes in that pass. There are no per-cell locks or atomics.
- No pass depends on task order, so **every worker count produces identical
  cells and complete Wave physical state**. Regressions compare 1, 2, 4 and 6
  workers, including fixed-seed edits, moving masks and signed-coordinate seams.
- `TickStats::worker_threads_observed` and `WaveFlowDiagnostics::maximum_participants`
  report actual pool participants, not configured capacity.
- Separate counter sets have a full cache line of trailing padding. Ordinary
  allocation avoids the aligned-allocation `CXXABI_1.3.11` dependency while
  retaining separation between concurrent writers; the Linux floor is unchanged.
- Wave writes contribute to `TickStats::moved_cells`, so a changed native Water
  publication advances the Godot render revision.

### Sparse work

- The exclusive owner derives the exact bounding rectangle of the current
  nonzero transient body cells before dispatch. The column pass probes only
  that occupied rectangle, instead of the configured obstacle allocation
  (which can cover a complete Workbench canvas for one small actor). The
  original configured region still determines dry/clean metadata, so this
  removes only lookups that must return zero. Cells, impulses, column order,
  barriers and physical sample admission are unchanged. This scoped PUBPRES
  successor is Draft/HOLD; [source proof and qualification](../audits/2026-11-24-pubpres-playability-final/native-architecture.md)
  distinguish native measurements from whole-Workbench playability.
- A chunk is solved until it is at exact rest, and again when an owner edit,
  kernel write, body mask or region re-entry touches it; its eight neighbours
  are solved with it. Rest means 30 consecutive ticks in which no cell changed
  and every retained flux was zero. Every one-unit change and nonzero face flux
  retains work, so a falling trickle cannot sleep halfway through a chunk
  crossing and Water that is still draining is still solved. A pool at rest
  dispatches no strip tasks; resident metadata checks still have a small cost.
- Disturbed Water does come to rest ([coming to rest](#coming-to-rest)). How
  long that takes is the time the Water really needs to stop: about a thousand
  ticks for a splashed pool, several thousand for a sheet one or two cells
  deep, and tens of thousands for a thin sheet draining off a long flat ledge.
- Inside a solved chunk, a column with no Water is skipped, and a half-chunk
  that is entirely empty is skipped.
- Workers never allocate. Before the passes the owner admits any missing
  neighbour chunk that liquid on a chunk edge needs. If
  `maximum_chunk_count` is reached the neighbour stays a wall: an explicit
  capacity outcome counted in `capacity_refusals`, with quantity unchanged.
  Admission candidates are sorted and deduplicated before capacity is spent.
- Sparse roster/task buffers are bounded by configured chunk capacity. Per-task
  column scratch grows on the owner thread when a taller solved column is first
  encountered; this is observed allocation, not an allocation-free tick claim.
  Steady-state reuse and actual allocated bytes are reported separately.

### Derived inert-column execution

The production candidate also keeps a non-authoritative certificate per column.
It says that a complete included column has neither Water nor Oil, its head and
solid/empty metadata are current, and no transient body occupies it. A second
certificate value distinguishes entirely Empty columns. The configured obstacle
allocation may still cover such a column: capacity alone does not require a body
lookup or a full column solve. The existing authoritative `dry`, clean and empty
bookkeeping is reproduced exactly when a certified column is skipped.

The exclusive owner rebuilds exact occupied row bounds for each mask column.
Bounds are mask-local unsigned offsets, so they never require a global endpoint
beyond the signed coordinate range. The column pass clips the first occupied row
and its extent to its bounded strip. Missing column-bound storage uses the full
occupied rectangle. Only Wave Worlds allocate the two 64-bit values per mask
column, during mask configuration; the owner rebuild allocates nothing per tick.

A leading run of certified inert chunks can skip per-row settling, support,
head and depth reconstruction. Two boundary rows remain available for head state
and Oil look-behind. If bottom-up overfill reaches that prefix, the original rows
are loaded and settled in full. This fallback retains extreme uint16 volumes;
it never changes the column topology or material law.

The flux pass can clear a fully included dry half in contiguous row spans.
Its derived zero-flux flag is valid only until the following apply barrier.
Apply skips a row only if its incoming boundary transfer is also zero. Selected
boundaries, retained paused flux and uncertain certificates use the original
paths. Owner/material wakes retire the certificates together with `dry`, and
positive Wave writes clear the affected column certificate.

Neither the column certificates, mask bounds nor the zero-flux flags participate
in physical/state hashes or persistence. Storage diagnostics include the extra
column bytes and mask bounds. `CYBERSAND_WAVE_VERIFY_NOWET` executes the original
column/face/apply work and checks each proposed skip independently, even with
`NDEBUG`. `CYBERSAND_WAVE_FORCE_RECTANGULAR_MASK` is a diagnostic build selection
that deliberately omits column-bound storage to exercise the conservative body
fallback; it adds no runtime setting. Neither verification option is used in
normal application builds.

The permanent `test_wave_mask_extremes` witness covers masks and occupied cells
at both signed limits. `test_wave_empty_derived` adds an overfill case that must
rise into a previously inert prefix and supports 1, 4 and 12 workers. Their
per-tick records are designed for accepted-baseline comparison; merely emitting
those records is not a differential pass. The focused `simulation-optimizations-*`
Makefile targets also exercise the 8-bit epoch clear with dense and sparse
directories, small-directory and no-directory fallbacks, and three wraps.
Production candidate qualification and owner acceptance remain separate gates.

### Fresh column gather without Water or Oil

The ADMISSION-003 completion candidate also checks a fact while loading the
existing column scratch: whether any included source cell is Water or Oil.
This boolean is local to one column invocation and creates no retained state.
Existing proven Empty spans remain zero-filled, excluded rows remain Solid,
and the original body-mask contact pass still runs before the decision. A
stored Water cell under a body conservatively selects the complete column law.

When no gathered cell is Water or Oil, every loaded mass is zero or Solid.
Settling cannot move or create mass, spill cannot find falling Water, heads
must be zero with Solid/zero metadata, and depth classification has no Wet
flags. The candidate writes those exact derived values, including the retained
prefix boundary, then executes the original scatter unchanged. Dry/clean
decisions, paused exclusions, retained-flux retirement, contacts, counters and
publication keep their existing authority and order. A column containing Water
or Oil runs the complete original arithmetic. No solved chunk, column, round,
sample population, wake or watchdog is removed.

`CYBERSAND_WAVE_VERIFY_NOWET` continues to execute the complete original
column law independently. `CYBERSAND_WAVE_VERIFY_EMPTY_DERIVED` still checks
actual stored cells, head and metadata before reuse and after certification.
Accepted-baseline differential qualification must compare complete physical
and state hashes, including original cache marks and flux; matching material
images alone is insufficient. The [candidate proof and execution
record](../../tools/admission_003/completion_003/native/WAVE-DRY-GATHER.md)
separates source review, local controls, hosted application qualification and
physical owner acceptance. The cumulative foundation remains Experimental /
Draft / HOLD until its independent admission obligations qualify.

### Selected region, edits and masks

Wave uses the same selected scheduling-core coverage as the phased scheduler.
Included cores run; excluded Water cells and their retained faces freeze. A face
crossing the selected boundary transfers no quantity, and its stored flux is
retained for re-entry. No elapsed-time catch-up occurs. Newly included resident
blocks wake Wave once at tick entry; equivalent coverage and coalesced
A-to-B-to-A requests do not repeatedly wake it. Unlike generic cellular halo
writes, Wave's bulk pass is strictly clipped to selected-core boundaries.

The Wave pass does not admit offscreen neighbour chunks. Ordinary selected
non-Water kernels retain their existing bounded halo semantics and may initiate
an interaction across a core boundary; Wave is not a new ownership boundary for
those kernels. A failed World remains quarantined regardless of region requests.

Explicit painting, erasure and external tuple displacement retire the edited
cell's right and left flux faces and invalidate its old support metadata. Moving
body masks remain transient solid barriers; stored Water under a body is retained.
Masks wake affected chunks, and copied contact observations use the existing
native contact accumulator. No native pool worker accesses Godot or Rapier objects.

`World::wave_column_task` clips each mask axis to its bounded local strip before
probing cells. `wave_clip_mask_axis` uses signed ordering and unsigned relative
distances, then narrows only values bounded by the strip size. It never forms a
global mask endpoint. Valid sparse origins may be more than `INT64_MAX` apart,
and a configured mask's mathematical endpoint may exceed the signed range;
only representable occupied cells are accessed. A distant, disjoint mask covers
no strip cells. This avoids overflow before a clamp could take effect.

The PUBPRES continuation also bounds obstacle probes by the actual sparse
occupied-cell rectangle, built once by the exclusive owner. The original
allocated mask region still controls dry/clean classification. Its separate
derived `empty_derived` half-cache certifies only that all actual cells are Empty
and retained head/meta bytes are zero; it makes no claim about flux. A complete
selected half outside actual occupied bounds can fill zero column scratch and,
if column physics leaves it empty, omit redundant zero scatter. Gravity,
refill, head/depth reconstruction, dry/clean decisions, retained-face retirement,
flux snapshot, flux and apply still run unchanged. Incoming Water, bodies or
other materials revoke reuse. Owner/material mutations wake the half, positive
Wave writes revoke it, and partial selections cannot certify untouched cells.
The [candidate proof and qualification record](../audits/2026-11-24-pubpres-playability-final/native-empty-derived.md)
distinguishes source correctness, native measurements and unfulfilled gameplay
acceptance. This continuation remains Draft/HOLD.

## Waterwall spill (experimental, WAVE-WATERWALL-001)

**Status:** Draft/HOLD branch `claude/wave-waterwall-001`, stacked on PR #661. It is
selected through `WaveFlowConfig::spill.enabled`. The Water Ramp player profile enables it. With spill off,
the law is the qualified Wave law: `test_wave_spill` pins cells, `state_hash`,
`physical_state_hash` and `content_hash` for 12 scenes (1/4 workers, 1/3
substeps, a selected region) to values computed from the unmodified #661 source.
The dated [evidence record](../audits/2026-11-17-wave-waterwall-001.md) holds the
diagnosis, the candidates that were tried, timings and Workbench captures.
The [18 November review remediation](../audits/2026-11-18-waterwall-review-remediation.md)
records the later corner, coordinate, force and Water Lab repairs and their
separate qualification status.

**The defect.** A large Water body standing on a ledge beside open air kept an
almost vertical face for thousands of ticks while a narrow stream trickled away.
Three limits in the original law combined to cause this. The Water was never
physically blocked, and it was not being replenished from above:

1. An exposed face donates at most ¼ of its cell per round into an Empty
   neighbour (`empty_pour_shift`). Falling Water then moves only one cell per
   round and carries no momentum. The face therefore feeds a curtain one or two
   cells wide.
2. Bulk flow toward that face is limited by `coast` (16 units per round) or by a
   share of the head that shrinks with stack depth (1/256 at 32 rows). The pool
   behind the face cannot supply it any faster.
3. Unsupported falling cells are treated as stacks, so heads and depth classes
   are derived for Water that rests on nothing.

The existing tuning ranges do not fix this cheaply. `coast` 64–255 drains the
reservoir about 3× faster but keeps a straight, thin curtain. Eight substeps
drain it about 8× faster at about 8× the tick cost.

**The mechanism.** Spill changes nothing in storage. Its only carried state is
one launch back-off flag, and every transfer goes through the existing conserved
faces or the ballistic parcel owner.

| Part | Rule |
|---|---|
| Falling Water | Water with no solid, full resting Water or solved edge beneath it is marked *falling* (depth code 6). It carries no head and falls `fall` cells per round (default 3) |
| Exposed face | A face whose receiver is falling Water, or Empty air with nothing able to support Water beneath it, discharges `1/2^share_shift` of the donor cell per round (default ½). Receiver room is shared between the two faces. A falling donor sheds only its mass above `stream`, so a stream stays together until it is dense |
| Pool feed | A wet-wet face may carry `draw` units per round (default 64, Coast stays 16) unless the flow runs against more than `draw_head` units of head. This lets the pool keep feeding its draining edge while reversing surges still relax |
| Ballistic release | Only when the World also enables `ballistic_water_v1`. In the last round of a tick, exposed faces beside Empty air are nominated into a fixed 512-entry list per strip, and the face itself carries nothing. After the passes, the tick owner serially launches up to `launch_budget` parcels (clamped to free pool slots) at `launch_speed/256 · √(2gh)` outward. Each launch is an exact transfer of at most one cell. A refused or deferred launch leaves the Water in its cell, and the next tick spills it through the grid |

| Blobs (`catch_falling`, default on) | A parcel older than the 4-tick self-contact grace merges into falling Wave Water instead of passing through it. Thrown water then clumps the falling stream into beads ("blobs") while the outer spray keeps arcing. Off: parcels fly through falling Water |
| Stream share (`stream_share`, default 0) | n/256 of each thrown share keeps pouring through the grid as a vertical stream, and the release may spawn into that falling Water. Measured on the supplied map: values above 0 thin the throw, draw the lip back toward vertical and slow draining, so the default is off |
| Stream draw (`stream_draw`, default 0) | n/256 of each thrown share additionally pours from the face cell through the grid as a vertical stream, without reducing the throw (2026-11-18). The face keeps being refilled by the pool feed, so the stream is drawn from the volume behind it. The poured amount is capped at half an Empty receiver; the launch then takes what the cell still holds, so ownership stays exact. Bound into identity only when non-zero |

Generic `ballistic_water_v1` (impact splashes, sprays, jets, nozzles and
body-launched or injected parcels) is admitted under Wave with or without spill
(2026-11-18; before that, #631 and this branch refused it). The release above
throws through the same parcel pool, so it needs `ballistic_water_v1` enabled;
the Workbench sets `launch_budget` to 0 when Ballistic Water is on without
Ballistic release, so spill then drains faces through the grid only. The
per-cell WCX-FR face scan is admitted under Wave only while spill is off, because
spill owns exposed faces. With spill on, parcels pass through falling Wave Water. They may not
land beyond a wall one cell thick, including a diagonal one, and they may not
step diagonally through such a wall even when the diagonal destination already
contains Water. Connected Water neighbours retain the existing merge priority.
Automatic spill and Face release check both spawn-cell coordinates against the
ballistic domain before q256 multiplication or the cell-centre offset. A
refusal leaves the donor with the grid owner; spill retains its usual grid
fallback, while Face release retains ordinary grid simulation.
A parcel is never born in, enters, lands in
or moves inside an unselected simulation core (outcome `Paused`). A parcel
leaving an overfilled cell (more than 255 units) takes exactly one cell, and a
deposit never adds to an overfilled cell.

**Determinism and ownership.** Workers write only their own task's candidate
list and half-chunk counters, and capacity is reserved by the owner before
dispatch. Launches run in sorted strip order on the owner thread. Results are
identical for 1–8 workers and repeat runs, under ThreadSanitizer too. Paused
cells are solid to both the column pass and the spill receiver and support
tests. A spill World therefore evolves identically against a paused floor and
a wall. Original Wave keeps its known stale-support read there.

**Body push.** Two new fields control the force Wave Water offers to bodies:
`WaveFlowConfig::body_push` (n/256, 0–1024, default 256) and
`body_push_by_mass` (0/1, default 0). With the defaults, the original
per-wet-cell contact is unchanged. With `body_push_by_mass`, each resting or
leaning contact is scaled by its cell's mass up to one cell. The contact count
is unchanged. The Workbench applies Body push to Water contact, boundary pressure,
displacement, incoming parcel impulse and optional impact-spray launch reaction.
The launch reaction already scales by the exact launched quantity; it does not
receive another per-cell mass multiplier. Body push 0 suppresses these Water
forces without disabling parcel launches or ownership transfers.
These fields are observation-only: they never change Water state
and are not bound into identity.

**Diagnostics** (`WaveFlowDiagnostics`, appended): `spill_units`, `relief_units`,
`spill_faces`, `last_falling_units/cells`, `launched_parcels/units`,
`launch_refusals`, `launch_deferrals`, `launch_capacity_skips` and
`launch_nanoseconds`. The candidate lists are counted in `storage_bytes`.

**Identity.** The spill configuration and the back-off flag are bound into
`state_hash` and `physical_state_hash` only while spill is enabled. Parcels are
bound by the existing ballistic block. `clear()` resets the flag. The cumulative
CYPS6 candidate retains these fields in an admitted Wave checkpoint.

**Limits.** Spill is an approximation: grid-only spill drops straight down, and
only ballistic release throws Water outward. Parcels are one cell each, at most
`launch_budget` per tick and at most the pool capacity (4096) live. A face
beyond those limits keeps spilling through the grid. Sealed reservoirs, narrow
slots, sub-threshold films and contained pools are unchanged in kind, although
pool feed makes bulk levelling faster.

## State, memory and identity

| Storage | Per cell | Kind |
|---|---|---|
| Water mass | existing `state_a` | Authoritative; unchanged carrier. May briefly exceed 255 as overfill |
| Retained flux | `int32` | Authoritative, solver-owned |
| Head | `int32` | Derived, rebuilt every round |
| Meta (gain, full, solid, wet, depth class) | `uint8` | Derived, with previous-full support retained into the next column pass |

The dense side arrays add nine bytes per resident cell on the existing
eight-byte cell. Per-column dryness flags, chunk metadata, task/roster capacity
and reusable column scratch are additional; `storage_bytes` includes their
allocated capacities. Nothing is allocated for this law when disabled.

**Complete identity:** Wave Worlds report physical hash version **6**. The hash
includes solver version, substeps, round/dither phase, flux, previous support and
weight metadata, quiet/wake eligibility and the sparse skip state, in addition
to the ordinary cells, masks, regions, policies and quantity ledger. Diagnostic
timing, participant counts and allocation capacities are excluded. This Wave
identity also excludes the redundant Empty/zero-derived cache: its certificate
can only replace reads/writes of values already determined by hashed actual
cells, head and meta. Original clean/dry/sleep/flux state remains hashed exactly.
The exact-rest certificate is excluded for the same reason. After two solves
that changed no cell and left every flux at zero, a chunk column between
equally still columns is not solved again until it is woken, a body enters
or leaves it, the settling rule changes, or its solved neighbourhood, selected
bounds or body mask change. A neighbour left out as dry air counts as still,
except below, where it decides what is a floor. Its sleep counter and
the round still advance, so the hash matches a World that solved everything.
Gas pockets, a wake peak of zero, the hybrid without spill, and chunks too small
for its drain slot keep the full solve. `rest equals the full solve` in
`test_wave_flow.cpp` runs both side by side through edits, bodies, regions and
settings. `set_wave_full_solve` is the comparison's switch. Compile `world.cpp`
with `CYBERSAND_WAVE_VERIFY_REST` to solve rested columns anyway and terminate
if one changes.
Hash version alone does not establish persistence support; the cumulative
CYPS6 route below has its own validation. The Wave identity deliberately binds
resident solver chunks; legacy complete hashes keep
their existing empty-resident equivalence and byte stream. `state_hash` of a
Wave World binds the same solver state (version, substeps, round, flux, weight
and support metadata, sleep and skip state), so two Worlds with equal cells and
different retained momentum never share it; for every other World it keeps its
historical definition and value. `content_hash` remains the documented
cells-and-temperature projection and is not a continuation identity.

**Cumulative candidate persistence:** admitted Wave Worlds report physical format
**6** and hash version **6**. `save_physical_state` stores retained Wave solver
state, ballistic state, the completed native frontier and the Wave transient
mask state; `restore_physical_state` validates the stream before returning a
private replacement World. The native codec preserves full botanical state and
rebuilds derived wake summaries. Material primitives and behavior-changing
material audition retain their earlier refusal precedence: format **0** still
means unsupported. This is a source-scoped 010B/010C candidate, not general
application replay or an automatic qualification of other platforms.

CYSD1 demo level copying/export and reconstruction remain refused for Wave:
that format cannot represent retained flux. Copying refuses before clearing a
transient mask or changing native state. Legacy non-Wave save formats retain
their existing bytes. Pressure voyage host-mask custody is a separate paired
adjunct described by the [save contract](../reference/level-saves-and-replay.md#bounded-native-boat-checkpoints).

**Mass access:** `World::liquid_mass` and the additive
`cybersand_world_liquid_mass_v2` return uint16 without truncation. The existing
uint8 C accessor keeps its ABI and saturates at 255. Exact quantities use the
wide accessor or native quantity ledger. Wave-only `set_cell_state` accepts the
full uint16 mass carrier, which permits exact overfilled-cell edits and drains;
ordinary FreeMass setters keep their prior bounds.

## Shared boat consumer interfaces (010B/010C candidate)

The cumulative native substrate exposes the following value interfaces in
[`World`](../../native/include/cybersand/world.hpp). Calls belong to the exclusive
native owner between completed ticks; native pool workers do not call Godot or
Rapier. The existing generation, interval and completed-image authorities remain
responsible for when consumers may publish or apply these values.

| Interface | Admission and custody |
|---|---|
| `withdraw_water_quantity(x, y, budget)` | Returns exactly the integer quantity removed. A reservoir may accept only that returned amount. Foreign, masked, nonresident and out-of-region cells are refused. Pressure withdrawal includes admitted overfill. |
| `deposit_water_quantity(x, y, budget, pressure_flow)` | Returns exactly the quantity accepted into visible capacity. A reservoir retains the remainder. Pressure inlet flow outside the admitted ordinary ±1024 or retained bulk ±6144 domain refuses before any mutation. Other solvers retain their existing external-write law. |
| `impart_wave_flow(faces, delta_flux)` | Applies a bounded input to existing retained flux, without creating or moving Water directly. At most 4096 faces, delta magnitude 64×4096 and external flux bound 128×4096 are admitted. The unchanged next Wave round owns actual transfer. |
| `WaveFlowImpulseResult` | Reports outcome, requested/changed and dry/blocked/nonresident/paused/saturated face counts, plus signed applied flux. A stopped input is a true no-op. |
| `transient_water_contact_impulse_x/y(body_id)` | Reads the Water-only partition of the existing contact observation. These heuristic contact values do not replace the total contact or ballistic impulse interfaces and do not independently establish momentum closure. |
| `capture_transient_obstacles_checkpoint` / `restore_transient_obstacles_checkpoint` | Supplies the bounded value adjunct for admitted pressure voyages. Restoration is restricted to a private completed C1024 pressure World with no existing mask domain; ordinary moving masks continue through set/clear. |

The following Godot boundaries belong to the joined 010C consumer plus companion
guards through `c8f5625833b0df2ec3aab7c8024552ab55313642`; the standalone 010B
core donor's older GDExtension does not expose these boat adapter operations.
Water-driver commands follow the consumer worker's exclusive,
completed native boundary. Direct calls and availability readback refuse an
active shared mechanical lease, coherent registry or M5 owner. None of these
interfaces transfers Rapier ownership or enables unfinished M5 operations.
The paired save and reservoir boundaries are defined by the
[save contract](../reference/level-saves-and-replay.md#bounded-native-boat-checkpoints),
with [source-bound corrective evidence](../audits/cumulative-development-baseline-010b/shared-boat-schema-consistency.json).

## Admission and refusal

`World::World` throws `std::invalid_argument` before allocating wave storage
when wave flow is requested with any of:

- substeps outside 1–8;
- a backend other than phased in-place;
- any Water mass profile other than 8 bits;
- Water assigned to anything but `freemass_v1` (the fractional carrier);
- settled discovery, or the per-cell WCX-FR face release while Waterwall spill
  is enabled;
- spill tuning outside its bounds while spill is enabled;
- an odd storage chunk size;
- a configured custom cellular transport policy, whose cadence/direction
  semantics Wave does not implement.

A nonzero Water coherence byte is explicitly refused before mutation, including
a zero-mass Water tuple that would otherwise normalize to Empty. Ordinary
zero-mass erasure without coherence remains valid. Coherent jets require a
different law; accepting an immortal countdown would be misleading.
Wave chunk admission also refuses the extreme signed-coordinate fringe unless
there is one complete chunk of halo headroom before each int64 endpoint.
Neighbour growth at that bound records `boundary_refusals` and retains quantity;
it never wraps coordinates. Excessive column scratch index range throws an
explicit capacity error.

If a defect ever produced a mass the carrier cannot hold, the tick throws and
the World is quarantined as failed, rather than wrapping the value.

## What stays the same, and what does not

| Area | Under wave flow |
|---|---|
| Water material identity, density, render coverage from `state_a` | Unchanged |
| Other materials | Sand keeps its sinking law. Water wakes other materials where it arrives or leaves. Oil can exchange with Water directly above it. |
| Body masks | Solid to Water; Water under a mask is frozen, as today |
| Body contacts | Recorded when Water rests on a body or leans on its side, through the existing `record_transient_contact` |
| Water's own per-cell kernel | Bulk Wave owns Water motion. Oil schedules the vertical Water–Oil density exchange. Nine passive solids offer their authored Water rule from their own side; other Water-initiated chemistry and density exchanges remain unsupported. Nonzero coherence is explicitly refused. |
| Floating rigid bodies | Wave supplies no upward body force. |

### Oil floating on Wave Water

When Oil touches Wave Water immediately above it, the heavier Water can sink one cell and lift the Oil into its place. This uses the existing density ordering and transports the full stored cells, including Water overfill, Oil state and temperature. Oil handles ignition and extinguishing first. Both endpoints must be visible to the simulation and eligible to move this tick. A solid obstruction or a body mask can shelter a pocket. The exchange requires neither spill nor ballistic release. An exposed Water edge still uses the configured release law.

Only a scheduled Oil cell checks for this contact. The Water worker count, Wave rounds and parcel budget do not control the rise rate. The owner prepares temperature storage for a warm exchange across a chunk edge before workers run.

Oil can flow into a lower opening. Once it rests on Water, or on one other Oil cell directly on Water, it stops taking random steps along the level surface. The second-row check uses the admitted two-cell rule radius. The column pass keeps floating Oil impermeable and omits the extra rigid-ceiling pressure response below it. A contiguous Oil layer pinned directly under a solid, body mask or paused region retains the rigid response. These rules allow surface spray to die out after a disturbance. [Tank measurements and Windows playtest](../audits/wave-oil-buoyancy-2026-11-19/evaluation.md) · [Source review](../audits/2026-11-19-wave-oil-buoyancy.md)

A thick floating Oil patch can spread over the pool. On the last Wave round, the column workers mark rows with at least three Oil cells directly on Water. After all workers and parcel launches finish, the owner can move the top Oil cell to a thinner part of the connected surface. Each move preserves the complete Oil cell and its temperature. The search reaches 16 columns in either direction, follows a rise or fall of at most one row per column, and checks up to 64 cells of Oil thickness. It needs open air above a Water-backed surface along the route. Walls, body masks, steep breaks and dry ground stop the search. The receiving layer must be at least two cells thinner than the donor. A uniform layer can settle and ordinary Wave Water continues to throw spray. Very deep deposits spread from eligible edges. [Radius-24 Oil and Lava replay](../audits/2026-11-19-wave-oil-lava.md)

An open Oil slick also follows the Water beneath it. In a rising column, once the top Water cell holds more than 1½ ordinary cells of volume, Water can lift the slick one row. As a wave recedes, less than ¼ cell of Water can drain into the full row below and lower the slick. The different thresholds prevent small fluctuations from repeatedly lifting and dropping a resting layer. The owner tests the actual Water quantities after the Wave and ballistic passes. It moves one complete Oil cell between the ends of the contiguous layer and accounts for the transferred Water. This applies to films one to 64 cells thick. A rigid cap, blocked path or paused boundary prevents the move. Consolidation on descent requires matching Water temperatures. [Saved impingement tank](../audits/2026-11-20-wave-oil-impinge.md)

Lava can initiate a quench when it touches Wave Water. Its Steam and Stone
products account for the full Water cell, including stored overfill. The
Workbench can keep reading spray and stepping the World after this reaction.
[Water quantity accounting](liquid-prepared-setup-and-receipts.md)

## Limits

- **Bulk surges are sedate.** At one round per tick a dam-break front moves
  about as fast as FreeMass. `substeps = 3` triples every speed for three times
  the Water work. Resulting-source benchmark CSVs, rather than inherited
  timings, determine the cost compared with other laws.
- **Waves are small-amplitude.** Above roughly four cells of amplitude the
  inertia limit turns wave motion into relaxation. Below roughly 3% of a cell
  the rest rules end a ripple quickly; films carry no waves.
- **Thin sheets drain slowly.** A sheet a cell or two deep on a long flat ledge
  takes tens of thousands of ticks to finish running off, and is solved (not
  asleep) until it has. The rested pool fixtures are level to one unit;
  supported adhesion residue can remain more uneven.
- **Falling Water loses sideways momentum**; waterfalls drop straight. Opt-in
  [Waterwall spill](#waterwall-spill-experimental-wave-waterwall-001) with
  ballistic release throws exposed-face Water outward as parcels.
- **Deep reservoirs drain through their top 32 rows and their exposed face.**
  Without spill, a tall exposed face can stand almost vertical for thousands of
  ticks (the "waterwall").
- **Water-owned material interactions are limited.** Sand can sink and active
  non-Water kernels can initiate their established reactions. Chalk, adobe, raw
  clay, rock salt, gypsum, quicklime, rammed earth, bare iron and sugar glass offer
  their Water rule themselves, only for Water, from the ordinary scheduler. The
  result does not depend on worker count, and Water that only wets a solid keeps
  its mass and is no quantity event. See the
  [reaction quality pass](../operations/reaction-quality.md).
- **General application replay and coherent emission remain unavailable.**
  The admitted native CYPS6 checkpoint retains running Wave state; ordinary
  authored reconstruction still starts fresh flux and is a different operation.
- Real Rapier/Needle, source-built Godot, Windows package and sanitizer
  qualification are separate evidence levels in the completion record. Native
  mask tests alone do not establish a live Rapier result. Automated Godot
  execution does not establish physical-GPU human acceptance; Web is unqualified.

## Controls

| Setting | Default | Meaning |
|---|---|---|
| `WorldConfig::wave_flow.enabled` | `false` | Opt in at construction |
| `WorldConfig::wave_flow.substeps` | `1` | Rounds per tick, 1–8 |

The ordinary feature launcher has **Wave Flow**. The equivalent direct route is
`-- --wave-flow` or `res://wave_flow_evaluation.tscn`; the Windows evaluation ZIP
provides `Test It.cmd`. The [evaluation guide](../operations/wave-flow-evaluation.md)
owns the launch and scene walkthrough.

The evaluator constructs a fresh native World when **Reset scene** applies
Wave/FreeMass/Inertial/PressureFlow selection, workers, substeps and world size.
It exposes ten scenes, 256/512/1024/2048 sizes, 1–32 workers, 1–8 Wave substeps,
native pacing 1–120 Hz and Rapier pacing 30–120 Hz. **Run/Pause**, **Single tick**
and **Disturb pool** control the scenario. Native tick timing is reported
separately from presentation rate. `get_wave_flow_status` returns copied
selection, actual participants, timing, tasks, solved chunks, allocated storage
and quantity; `inspect_wave_flow_cell` copies stored/visible uint16 mass and
retained face flux. A replacement creates the Water law selected by its destination session.

Moving-body and Needle scenes own actual Rapier objects on Godot's main thread;
only their bounded transient masks/contact values cross into native simulation.
Needle retains its existing authored weight and thrust; **W/A/D/S** provide
thrust/turn/reverse. The evaluator uses native material publication, with no
cosmetic animation standing in for the solver.

Source: [`wave_flow.hpp`](../../native/include/cybersand/wave_flow.hpp),
[`world_wave.inc`](../../native/src/world_wave.inc); hooks in
[`world.cpp`](../../native/src/world.cpp) (`begin_tick`, `ensure_chunk`,
`rule_is_active`, `mark_cell_dirty`, `merge_job_effects`, body-mask edits).
Regressions: [`test_wave_flow.cpp`](../../native/tests/test_wave_flow.cpp)
(`make wave-flow-test`, `wave-flow-sanitize`, `wave-flow-thread-sanitize`).


## Workbench authoring tuning

Wave Flow remains an experimental overlay on the `freemass_v1` Water carrier,
but the development Workbench now exposes its kinetic tuning profile directly.
The historical qualified-v2 constants remain the defaults. A Workbench rebuild
may vary substeps, active response depth, open/confined gain, sealed stiffness,
normal/calm damping, coasting, levelling, sleep/wake thresholds, rest/stick
thresholds, calm threshold, sealed saturation mass, empty/wet donor shares and
surface-film scaling.

The fixed-point flux width, absolute head clamp, two-face safety rules and native
bounds are not authoring controls. Empty-pour and wet-flow share shifts are
bounded at one or greater so two opposing faces cannot overdraw one donor in one
apply pass. Active rows remain at most 32 because the per-cell depth code is a
three-bit derived field.

Changing any Wave tuning in Workbench constructs a new exclusive World and
retains the authored cell inventory through the existing prepared replacement
transaction. Retained Wave face momentum is intentionally not migrated: tuning
starts a new law state. Non-default tuning is included in `state_hash()` and
the physical identity. The exact qualified-v2 parameter point retains its
historical hash path.

Live Wave cells can contain more than 255 mass units after ordinary simulation
ticks. Prepared Wave reconstruction uses the explicit `WaveStored16` setup
domain: Water mass 1–65,535, coherence zero, and the unchanged eight-bit quantity
scale. This is selected only for enabled Wave Worlds and never enters Water
normalization. Retuning retains every stored mass unit; the generic fractional
and whole-cell setup limits remain unchanged. A live switch to a law that cannot
represent an overfilled Wave cell refuses without changing the old World. Use
**Load / reset scene** to compare that law from the same authored scene instead.

### Ordinary Workbench configuration ownership

The Water solver in `workbench_water_spray_panel.gd` stages requested values.
`Main.workbench_apply` passes their original types through the simulation owner
and `MicroScenarioHost.install` to
`CyberDemoBridge::prepare_liquid_candidate`. Native preparation validates the
complete request and owns a private candidate World. Successful commit swaps
that World once; refusal preserves the old World and its native state. A cleared
pending request is not evidence of acceptance: the copied application receipt
must positively acknowledge the matching request/generation.

Workbench's schema-1 Baseline transport is a resolved table, and `unpack()` marks
it configured. Wave's qualified law rejects custom transport. The adapter
therefore recognizes only the exact Baseline values (all pair fields, horizontal
limits, cadence and the native Mercury period) and maps that representation to
native default transport for Wave. A changed value remains a custom-policy
refusal. This resolves PR #631's initial activation failure without weakening
the native law's custom-transport restriction.

Pool workers are a bounded integer construction option, 1–32; changing the value
prepares a new pool before commit. Applied status is copied from the actual
World: enabled law, parameter values, substeps, configured workers, observed
participants, session generation, completed ticks/rounds, health, storage,
capacity refusals and native tick time. Participant counts describe observed
task claimants, not CPU utilization or simultaneous execution. Invalid types and
out-of-range values are explicit refusals, not silently substituted defaults.

Wave tuning is retained across ordinary scene reconstruction and restart from
the accepted construction settings. Unsubmitted or refused panel edits are not
an accepted reset state. Pause/resume does not reconstruct the World. An explicit
Apply or scene reset creates a new law state and clears retained face flux.
Its Wave tick counters and sleep state also restart; material reconstruction is not exact physical continuation. The panel keeps
Wave tuning separate from other Water-law settings and displays requested and
native values independently.

The [owner guide](../operations/wave-flow-evaluation.md) describes editable
comparison scenes and the ordinary Windows launcher. The
[dated finisher record](../audits/2026-11-16-wave-workbench-631-finisher.md)
retains the original failures; final-source execution and independent review
remain separate source-bound evidence.

## Waterwall 002 sheet, crest and scale-selective damping

The Draft/HOLD successor to #672 exposes four optional integers. Zero selects the preceding behavior for each control.

| Control | Native setting and bounds | Effect |
|---|---|---|
| Deep gain | `deep_gain`, 0–512 | Separate restoring gain for connected deep Water. Dry and shallow fronts use ordinary Gain. Zero inherits Gain. |
| Flux smoothing | `flux_smoothing`, 0–64 | Each connected neighboring wet face contributes its retained-flux difference multiplied by this value divided by 256. Missing neighbors contribute zero difference. |
| Sheet rate | `spill.sheet_rate`, 0–127 | An exposed resting row can shed this many units per full cell of outward head each round. Deep rows pour through the grid. The top two cell-equivalents can throw parcels. |
| Coyote ticks | `spill.coyote_ticks`, 0–8 | A launched top crest adds its outward face velocity to the throw and travels level for this many active flight ticks before gravity acts. |

Each strip copies the row of faces it is about to solve, and the column pass leaves the faces of a strip's first and last column in `rim` for the strips beside it. That storage exists only when smoothing is selected: two values a row for each half of a chunk. Adjacent faces in a broad wave carry similar flux, so the correction is small. At strength 64 an alternating pattern of equal and opposite retained fluxes cancels in one round. Dry gaps, walls and selection boundaries end the stencil.

Sheet discharge reuses falling Water, the active band and bounded parcel nominations. Two faces of a donor may each spend at most half of its starting mass. With either new spill control active, a face reserves its throw before spending the rest of its half-budget on a grid pour. Each receiving face also caps inflow to half the free space. Serial launch checks remaining Water, spawn path and pool capacity. A refused launch leaves its quantity in the grid. An active crest countdown is hashed as future physical state. See the [dated evidence](../audits/2026-11-19-wave-waterwall-002.md).

## Shallow Water on level ground

The shipping player profile sets `floor_gain` to 1024. In `World::wave_flux_task`, the extra restoring force acts only at a normal, shallow advancing face above a continuous level solid floor. The lower of the two heads must be less than one full cell. Each side must reach real solid material at the same depth within three rows. Every intervening cell must be full Water and included in the solved region. This allows the bottom of a breaking wave to spread as a low sheet. A floor step, an unsupported receiver or a solver boundary uses the ordinary flux law.

The adjusted head contribution is limited to one cell of Water. Retained flux, the two-face donor bound, uint16 receiver room and the existing apply pass still account for every moved unit. The solver reads existing settled metadata and allocates no new state. Zero disables this law and omits it from both state hashes. The [ramp evaluation](../audits/2026-11-19-wave-water-ramp-003.md) compares a single active floor row, three active rows and raising gain throughout the pool.

Normal desktop sandbox, new Shared Workbench and ordinary curated Web demo constructors request the gameplay Water bundle. The Play Session course and authored policy comparisons use their explicit experiment constructors. Plain native construction retains the historical baseline law. V2 Workbench starts save material assignments and the authored canvas. The Web CYSD1 format supports FreeMass new demos and legacy slots. The cumulative native CYPS6 candidate adds a separate admitted Wave continuation route; authored starts and CYSD1 do not become physical checkpoints.

## Full-face Waterwall release

With spill and ballistic release enabled, `spill.full_face=1` lets each exposed, supported Water row nominate an outward parcel, including through an adjacent falling curtain. Exposed means the adjacent cell is falling Water or unsupported Empty. Water against a solid or another resting column still uses its ordinary contact law. The raw configuration has `full_face=0`. The Water Face evaluation stages it on with fall speed 3. [Water Lab](../operations/workbench-water-lab.md#try-full-face-release-at-fall-speed-3)

Each side derives its allowance from its own donor before the grid and parcel split. A grid transfer has a second limit of half the receiving room. A parcel can pass through a filled, falling receiver, as its quantity is carried by the ballistic pool. The larger of Sheet rate and Stream share, in 256ths of the face allowance, reserves a grid portion. Stream draw can use the remaining allowance. The owner still withdraws from the donor after the apply pass. Refusals keep their Water in the grid. The crest alone receives coyote flight.

A strip can retain up to 512 nominations. On overflow, full-face mode uses deterministic reservoir sampling across visited heights. The serial owner distributes the remaining launch quota through the retained nominations. Both stages count capacity deferrals. The pool and per-tick launch limits still apply. Every exposed row can participate over time. The number of simultaneous jets depends on available slots, Water quantity and geometry. [Measured face coverage and capacity tests](../audits/2026-11-19-wave-water-face-004.md)

## Deep pool feed and ramp crest direction

Adjacent horizontal faces can draw Water away from the same donor in opposite directions. With strong pool feed this can leave a narrow, almost empty column flanked by Water, making the upstream side of a moving crest unusually abrupt. The visible crest and the net quantity passing a point can travel in different directions. The [ramp replay](../audits/2026-11-19-wave-water-face-004.md) measures both independently.

The staged **Deep pool feed** control (`spill.deep_draw`, 0–127) limits the extra wet-to-wet pool feed when either connected stack has five or more responding rows. A zero value inherits ordinary Pool feed at all depths. In the evaluation profile the deep limit is 64 and ordinary Pool feed is 127. A face whose responding stacks stay below five rows still receives the selected shallow feed. Floor gain retains its existing level-ground rule. The limit does not reduce the ordinary Coast allowance or increase a lower Pool feed. Wall discharge and parcel flight use their separate existing budgets.

## Fast lip drain preset (2026-12-04)

The Water panel's **Fast lip drain** button (Waterwall spill row) stages the gameplay Wave and spill bundle with four changes. Coast becomes 256, so bulk flow can carry the two-face donor bound (half a cell per face per round) on momentum. Rounds per tick become 3. Throw speed becomes 512/256 of √(2gh). Parcels per tick become 1024. With spill release and a launch budget above 256, the Workbench raises the Ballistic Water pool from 4096 to 32,768 slots, as it does for PF bulk inertia, so the throws are not refused into the grid. The values are `FAST_LIP_DRAIN` in `godot/scripts/workbench_water_spray_panel.gd`. On the original #922 branch an owner `--workbench` launch opened with it. In cumulative 009 it remains an explicit opt-in profile/button; existing launch selections, raw and gameplay defaults are unchanged.

The following are retained #922 donor measurements, not new 009 qualification. Why these four, measured on the owner's water-silly-adv2 canvas with the bench scene `water-silly-adv2-canvas` and `variant=wavegame`, which mirrors `select_gameplay_water`:

- The gameplay preset drains the upper tank at 46 cells per tick and leaves 63k of about 115k cells after 20 s. The brink depth ratio is 0.31 (ideal ≈ 0.48) and the body stands as a tall dome.
- The launch budget alone (1024) gives 60 cells per tick and is saturated beyond that.
- Coast stops helping at 256: 81 cells per tick, ratio 0.44. Above that the two-face donor bound (`flow_share_shift` ≥ 1) limits each face to half its donor per round, about one cell per tick at two rounds.
- Throw speed 512 adds a little more: 90 cells per tick, 21.6k left at 20 s, ratio 0.48.
- A third round gives 111 cells per tick and 8.2k left at 20 s. A fourth round gives 129 cells per tick and 3.0k, against PF bulk's 137 and 1.6k.
- Rejected: a higher `gain` (unstable: 33 slits), the level shift, the sheet rate, the floor gain, and the deep pool feed (no effect). `flow_share_shift` 0 is refused, because the bound stops one donor being drained through both faces in the same round.

Cost (ABBA ×2, 6 workers, mean ms per tick):

| Scene | Gameplay | Fast lip drain | Change |
|---|---|---|---|
| water-silly-adv2 | 8.9 | 15.4 | +73% |
| deep | 7.1 | 11.6 | +62% |
| vessels | 12.4 | 17.8 | +44% |

On water-silly-adv2, PF bulk inertia costs 19.3 ms per tick, so the preset still runs 20% faster. The third round accounts for most of the increase.

Making bulk Wave flow faster without more rounds would mean letting a donor send its whole cell through one face when its other face draws nothing. The flux pass updates faces in place across parallel half-chunk strips, so that change needs a start-of-round flux copy and is not made here.

## Hybrid transport (experimental, #1015)

**Status:** Draft/HOLD candidate for WAVEFLOW-HYBRID-HYDRODYNAMICS-004
([#1015](https://github.com/techrote/cybersand/issues/1015)). Opt in with
`WaveFlowConfig::hybrid.enabled = 1`; it requires Waterwall spill, whose
falling-Water classification it uses. With `enabled = 0` (the default) every
existing Wave World keeps its law, hashes and CYPS6 continuation. A hybrid World
reports `physical_state_format_version() == 0`: its per-cell fall velocity is not
part of CYPS6. The writer rejects this mode before emitting any bytes.
Legacy spill with Ballistic Water retains CYPS6. See the
[checkpoint and catalogue comparison](../operations/wave-hybrid-phase4-admission.md#legacy-spill-successor-evidence). The dated
[evidence record](../audits/2026-12-13-waveflow-hybrid-004.md) owns the diagnosis,
measurements, rejected variants and residual defects.

**What it fixes.** With supplementary releases off, gameplay Wave drains a ledge
through two caps that act together: every bulk face is clipped at the
`coast`/`draw`/`deep_draw` limit (64 units per round on the measured fixture), and
the exposed brink can pass only half the free room of a dense curtain that falls
at a constant `fall` cells per round with no sideways speed. The curtain hugs the
wall and the reservoir surface stays flat right up to the brink: the waterwall.

| Part | Rule (source: `world_wave.inc`) |
|---|---|
| One-sided donor allocation | A wet-wet face may draw up to `hybrid.coast` units (or the downhill share), bounded by `donor >> hybrid.share_shift`. An exposed face sheds `donor >> hybrid.face_shift`. |
| Reconcile pass | `wave_reconcile_task`, a fourth barrier between flux and apply. Each cell gets a donor factor (its outgoing faces never take more than it holds, with one unit of headroom per rounded face) and a receiver factor. Apply moves `flux × min(donor factor, receiver factor)`; both sides evaluate the same pure function, so mass is conserved exactly. Retained flux is scaled by the same factor before the next round. |
| Throughflow | An open (falling or Empty) receiver accepts its free room plus the outflow it can itself pass on this round; resting Water may additionally overfill by `hybrid.compress` per round in the surface band (`compress_deep` below it). Credit is only given for outflow the next cell can take, which removed a drain geyser and brink jets. |
| Falling Water | Unsupported Water carries a horizontal velocity `vx` (1/256 cell per round) and a fall speed `vy` (1/16 cell per round). It starts at `launch`, gains `gravity` per round up to `vmax`, loses `drag`/256 of `vx` per round and merges mass-weighted. The column pass moves it `vy` cells (dithered, at least one); faces move it sideways by donor-cell transport. |
| Brink carry | Water poured into open air takes `carry`/256 (default 512) of the brink face velocity, capped at `carry_depth` × (√head − 16)/256 cell per round. A deep pour arcs out; a thin film tips over almost straight down (owner feedback, 13 December). |
| Deep flow | Wet faces below the 32 responding rows relax at gain `deep_flow` (default 4). A tall free-standing body then slumps instead of draining only through its top rows; contained waves also reflect more strongly. |

`vx`, `vy` and both factors are authoritative per-cell state of a hybrid World
and enter `state_hash`. With a nonzero drain slot, `physical_state_hash`
also binds them and the Hybrid settings. The original slot-zero physical
comparison omits those Hybrid fields for compatibility. Use `state_hash`
as well when comparing that profile. `fv` is per-round scratch.
Storage adds 13 bytes per resident cell (two int16, one uint8, two uint32) only when the hybrid is enabled. The
reconcile pass skips rows whose faces are all zero, so a resting pool pays only
the existing dry/zero-flux checks. Determinism is unchanged: no pass depends on
task order (`test_wave_hybrid` compares 1, 2, 4 and 6 workers, edits and a paused
region). All tuning is validated at construction (`validate_wave_flow_config`).

**Workbench.** Gallery profile 12, *Wave Hybrid · native discharge (#1015)*,
stages gameplay Wave with the hybrid on and spill throws, sheet shedding,
full-face release and Ballistic Water off, so all discharge is native. The
*Hybrid transport* switch beside the spill switches toggles it on any Wave
selection. `--workbench --wave-hybrid` opens directly on it. Status readback
reports the applied values under `get_wave_flow_status().hybrid`.

**Drain slot (DISCHARGE-005, opt-in).** `hybrid.slot` (0–32, default 0) limits
brink carry to pours into open air. Before a resting face hands its velocity to
the Water it pours, the flux pass walks at most `slot` cells along the
receiver's row in the pour direction. It reads only the start-of-round meta,
so the answer is deterministic. If the open run ends sooner at resting Water,
a solid, or a missing or excluded neighbour, the pour is a drain and keeps no
sideways speed. The lookahead does not wake excluded chunks. With small
native chunks a long slot can extend past the one-chunk solve halo. Even
resident air outside that halo counts as confined until included. For
example, a 32-cell scan can cross four 8-cell chunks. This is a conservative
boundary approximation, not a guarantee of chunk-size independence.

Without it, a plughole's two sides inherit opposite sideways speeds. They cross
below the hole and fan out as feather sprays. Overfill credited to the moving
receivers lands on the shelf, joins a supported stack and is carried up through
the hole as a jet above the tank. Slot 0 is the #1015 law byte for byte. The
field is hashed only when nonzero, so every existing hybrid hash is unchanged.
Gallery profile 13, *Wave Hybrid · smooth drains (DISCHARGE-005)*, is profile 12
with slot 8. The Workbench's **Drain slot** spin stages it on any hybrid
selection (`workbench_wave_hybrid_slot`), with native readback under
`hybrid.slot`. Measurements, tradeoffs and rejected alternatives:
[DISCHARGE-005](../operations/wave-discharge-005.md).

**Known limits.** Surface teeth remain on tall free-standing bodies under deep
flow; a drain can still show a short fountain during fast draining (slot 0;
see the drain slot above); deep convergence
caps that remove the teeth also starve communicating vessels and are left off;
falling Water's sideways transport is diffusive (donor-cell), so a nappe spreads
into spray rather than staying a sharp sheet. Trapped gas is not part of this
candidate. See the evidence record.

## Row windows in the column pass (24 December 2026)

The column pass now walks only the rows around liquid in each chunk column and
refreshes the rest in one pass. Results are unchanged: a randomized differential
(`native/tests/test_wave_windows.cpp`) and the flow, column, mask, hybrid, spill and
body-boundary suites print the same rows before and after. Wave Flow Water can also
borrow [head flow](quick-liquids.md) to find its level about seven times sooner; that
is off unless a scene asks for it.

## Changing the law of a running World

`World::retune_wave` takes a new `WaveFlowConfig` between ticks and keeps Water,
retained motion, parcels and the clock. It refuses, changes nothing and says why
when the law is invalid, or when it would need storage the World was built without:
turning Wave or Hybrid on or off. Every chunk is solved again. The law is part of
the identity, so the same change before the same tick gives the same future for
any worker count. A ramp is a change before every tick.

[wave_character.hpp](../../native/include/cybersand/wave_character.hpp) turns a few
directions (waves, flow, spray, glug, rest) into a law, and blends two laws. All
directions at zero return the base law bit for bit.

Fields newer than the CYPS6 configuration have a tag each in `kWaveOptions`. Only
those that differ from their default enter the hashes and the save, behind
extension bit 128. A World that uses none keeps its bytes and its identity.

## Quiet rest (optional)

The shipped damping lets waves travel, and also lets ripples nobody can see run
for ever. With `rest_ripple` above 0, the settling damping of `set_wave_settling`
applies where the columns of faces in a chunk and the eight around it have passed
no more than that many units a round, as a mean over sixteen neighbours, for
`rest_ripple_ticks`. It ends with the first stronger flow. A wave one cell high
passes about 127 units. Off by default.

## Distance detail (optional)

With `lod` at 1, distant Water takes fewer rounds of the **same** law, so it moves
more slowly. Distance is measured from the rectangles given to
`World::set_wave_interests`. Without any, all Water is near.

| Tier | Rounds | What differs |
|---|---|---|
| Near | every round | nothing: the exact law |
| Coarse | every second round of the World's count | half speed; nothing is thrown |
| Far | one coarse round in `lod_far_period` | slower still, with the settling damping, so it falls asleep |

A doubled round with a raised gain, meant to keep distant Water at full speed, tore
disturbed pools into tall columns and was removed (1 January 2027).

- **Stretches.** An unbroken vertical run of live chunks has one tier, so falling
  Water never meets a seam. Near and far stretches never touch.
- **What keeps Water near:** distance; anything but Water changing one of its
  cells (an edit, a breach, a reaction, not its own spray); a body in its columns;
  and `lod_hold` ticks after the last of these. Flow above `lod_lively` forbids
  the far cadence. Beyond the far boundary the settling damping still applies
  when flow promotes a stretch to coarse cadence. A stretch gives up detail only `lod_band` cells further out.
- **Seams.** In a round that one side does not take, the face between two
  stretches keeps its motion and carries nothing, as at the edge of a pause.
- **Quantity is exact** in every tier and every change, unless `lod_crumb` is set.
  Then far stretches may give up falling drops and last films of at most that many
  units, each booked as consumed, up to `lod_crumb_limit` millionths of the World's
  Water over its lifetime. `crumb_units` reports the loss.
- **Identity.** Interests, laws, timers and the loss are hashed and saved while the
  option is on. The loss total survives disabling detail and saving, so
  re-enabling it does not renew the budget. The display uses the same integer
  limit as the solver, based on held Water plus past loss. Hybrid transport and bulk pressure pockets refuse it.

## Cumulative 010A launch fidelity (12 December 2026)

The explicit `--workbench --claude-fast-lip` entry restores the original #922
launch bundle and initial FreeMass policy guard without replacing the cumulative
Workbench. Fast Lip's direct button and gallery profile 6 share the original
gameplay-bundle, four-overrides, then Wave-enable ordering recovered in #977
`95cf1722e3a61c39e790e3d64e59e22ece589624`. The cumulative compartment-capacity
parser, PF bulk/pour 8/inertia selection, all twelve comparison profiles and
ordinary launch defaults remain available. No native numerical source changes.
Matching the staged values alone does not certify historical runtime fidelity;
actual original-source comparison and renewed owner physical acceptance remain
separate evidence. See the [owner comparison guide](../operations/water-dynamics-evaluation.md).
