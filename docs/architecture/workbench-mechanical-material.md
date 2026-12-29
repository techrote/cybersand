---
title: Ordinary Workbench coherent material component
status: Current
document-kind: contract
canonical-for: [ordinary-workbench-coherent-material-component]
scope: Draft/HOLD same-World material adapter, bounded authoring, presentation and explicit retirement for cumulative mechanical reconciliation
keywords: [Workbench, ObjectShard, coherent material, native ownership, Rapier, segmentation]
last-reviewed: 2026-12-15
related-documents: [mechanical-consumers.md, mechanical-consumer-adapters.md, rapier-owned-physics-sessions.md]
---

# Ordinary Workbench coherent material component

`workbench_mechanical_material.gd` adapts the selected ObjectShard production
owner to an existing ordinary Workbench session. It is a candidate component
for cumulative mechanical reconciliation and remains Draft/HOLD. Its admission
does not establish complete application integration, cross-platform delivery or
physical owner acceptance.

## World and physical ownership

The caller lends its actual `CyberNativeCellWorld` only after the asynchronous
Workbench worker is exclusively parked at a completed boundary. The component
checks the native instance and World generation on subsequent operations. It
does not create a native World or advance a warm-up tick. An uncompleted initial
World, an already bound mechanical owner or an out-of-envelope region refuses
before physical resources are created.

The component creates a disabled-rendering SubViewport with its own physical
space and an identity-transformed Node2D. This private viewport is rooted
directly under the SceneTree root and belongs to the component's retirement
protocol, so destroying the caller's presentation scene during a physical query
cannot prematurely destroy in-flight physical resources. The existing
`object_shard_owned_session.gd` is the sole owner of that space, dynamic
material roster, geometry acknowledgement and segmented advancement. Isolation
of the physical space avoids inadvertently advancing legacy Workbench actors;
the ordinary application must separately admit an actor-free borrowed World.
The component has no frame loop, input listener, camera or session controller.

`advance(segments)` accepts 1 through 16 mechanical segments. The existing owner
prepares and commits every segment, then advances native semantic time once.
The component additionally verifies exactly one completed native tick. Pending,
refused and partially committed results retain the actual owner receipt. A
geometry or time disagreement requires explicit session replacement.

## Native material and authoring

The explicit native structural allowlist remains Wood, Wall, Concrete,
GraniteBlock, RedBrick, IndustrialBrick, ReinforcedConcrete, SteelPlate,
PaintedSteel, CorrugatedSteel, SteelGrating, CeramicTile, ChemicalGlass and
DarkGlass. Native source remains authoritative; appearance and the expanded
palette do not grant coherent-material capability. Biological tissue and all
other unadmitted materials remain ordinary native cells with their states intact.

`edit_cell` routes surrounding native edits through the native coordinator's
material accounting. Editing a brush's individual cells does not discover and
acquire each cell as a separate body: discovery occurs at the next completed
authoring/interval boundary. Nonempty paint over coherent inventory explicitly
refuses. Erasing a structural coherent cell uses the selected owner's witnessed
action and waits for acknowledged geometry installation. Product/cargo erasure
is outside this component's structural action domain and refuses.

`action` supports witnessed erase, Wood ignition, inspection, an upward impulse,
a vertical structural cut and the existing settled return. A cut is a sequence
of acknowledged cell edits and reports its actual committed count on any
partial failure. It never claims atomic rollback. Return still requires the
native supported speed, quarter-turn orientation, resident lattice and empty
destination conditions. Sleep alone does not qualify an arbitrary return. A piece
at rest at any other angle can be laid, and a scrap can crumble; see
[how a piece goes back](objectshard-under-collapse.md#how-does-a-piece-go-back-to-the-world).

The existing ceilings remain 16 material bodies, 16,384 cells per body,
131,072 aggregate body area (65,536 before
[ObjectShard under collapse](objectshard-under-collapse.md#what-are-the-limits)), 512 rectangles per body and 1,024 aggregate
mechanical shapes. Admission regions are 64–1024 cells on each side and at most
1,048,576 cells. Terrain uses 64-cell tiles, so its 256-tile ceiling admits a
1024-by-1024 region. Larger complete Worlds require a separate regional
ownership design; this component does not silently clip them.

The scene-backed ObjectShard owner also preflights the complete native terrain
publication against the ordinary bridge's unchanged 32,768-rectangle ceiling.
Per-tile limits do not replace that global bound. An excessive publication holds
before installing any successor terrain nodes; it never truncates geometry or
discards native cells to make the scene fit.

## Presentation and lifecycle

`frame()` returns detached cached material values from the last completed
synchronization or interval. `presentation_bodies()` returns only admitted body
poses, geometry/material revisions and copied RGBA pixels. Ordinary Workbench
retains its existing native renderer and camera mapping. Repeated rendering
does not trigger another native material census. An explicit `frame(true)` is
available for diagnostic full-World image requests, not ordinary frame pacing.

The host must synchronize the component after pumping ordinary queued native
edits. All mutating calls and native/physics reads run on the main owner thread.
No mutable native storage, live body node or shape RID is returned to the UI.

Native coherent-material capture explicitly refuses because ordinary save
formats do not reconstruct its ownership ledger. `stop()` uses the existing
owner's retirement protocol, preserving deferred custody if a physical callback
is in progress. Successful retirement fences the old native World and reports
`requires_world_replacement`; the host must restart or replace the session
before native-only continuation. A new wrapper around that old World cannot
make it valid again.

The 010B source enforces that same capability boundary at the native bridge.
`export_level`, `export_physical_state` and `capture_material_baseline` refuse
while a structural coordinator or M5 ledger remains attached. The refusal
precedes output allocation and the legacy level encoder's occupancy clearing.
Saving the retained authored start remains available; these native-only formats
do not become live coherent-body or compact-fragment saves.

Direct physical import, prepared Apply, demo reset and diagnostic reset share
one owner/resource replacement barrier. Pending transfers retain their existing
forward-completion requirement. Active compact resources require acknowledged
owner disposal, and an ordinary live coherent-body owner also requires its
native retirement acknowledgement. A refused prepared Apply retains its token
for explicit retry. `stop()` followed by deliberate World replacement remains
supported: native retirement keeps the old ledger diagnosable, then the adapter
releases its physical resources before the host reopens a fresh ordinary World.
No Cell, material catalogue, save layout or rectangle capacity changes follow.

`retirement_custody()` returns a strong value holder compatible with the ordinary
Main retirement collector: `retry()` attempts only retirement, and `rows()`
reports actual completion, retained native references, private viewports and
material bodies. A deferred holder must survive caller destruction until both
native and mechanical retirement complete. It does not advance a new simulation
step or detach the native World from its material owner. The controller remains
responsible for releasing its worker lease after the material holder completes.

An unavoidable caller `_exit_tree` must use `stop(true)`. SceneTree may already
be removing that caller from the root, so the component queues its sibling
viewport for deletion after native and Rapier retirement. It continues to
report deferred retirement and retain the native reference until that viewport
has actually disappeared. The request stays in effect across custody retries;
a retry cannot synchronously free an already queued viewport or lose the
requirement to replace the retired native World. Ordinary explicit preflight
retirement may continue to use synchronous `stop()` at a safe boundary.

## Executable qualification

`test_mechanical_persistence_boundaries.gd` exercises all three native-only
capture APIs twice for full, compact and pending custody, plus four actual
replacement entry points for each representation. It records complete material
counts/payloads, full and compact RIDs, shapes, terrain, occupancy and both clocks
before and after each refusal. Native-only capture/reopen continuation and
acknowledged owner retirement followed by ordinary simulation are positive
controls. `reduce_persistence_boundaries.py` independently requires all fifteen
cases and rejects adverse evidence mutations. This focused population does not
qualify the remaining M5 contact/cut trajectories or full save reconstruction.

`godot/tests/test_workbench_mechanical_material.gd` uses an actual native World
and the selected Rapier engine. It checks no-effect admission refusals, same-World
identity, ordinary authoring and picking, detached display values, protected
coherent paint, save refusal, 1/2/4/8/16-segment native time, actual separation,
continuing fragment motion, moving-return refusal, exact 16-body capacity with
the seventeenth component retained natively, and natural retirement.

Live Brush/Eraser admission checks the entire bounded circular footprint against
the current native coherent occupancy before the host queues or records the
stamp. A protected overlap refuses the complete stamp with a recoverable message;
the native coordinator independently retains the final write guard. Paused
PAINT keeps its existing preflight, readback and completion receipts. The
component exposes this guard as `brush_admission(center, radius)`; the ordinary
controller must apply it while a World is owned, including a held session.

The `--cumulative-materials` argument additionally requires Broad Oak 167,
Giant Redwood 186 and Living Lattice 197 to remain native with their exact tissue
payloads across refused coherent promotion. Omitting that argument is an
explicit narrower donor-runtime control and cannot qualify the expanded
material ecosystem. The original Acid/Wood, Lava ignition, Water, sleep/wake,
return and mechanical population suites remain separately required; this new
test does not replace them.

The cumulative component fixture additionally exercises actual Acid severance,
subsequent corrosion and supported still, grid-aligned return in one World:
five authored Wood equals two chemically destroyed plus three returned. This
zero-gravity authoring control does not replace the original 731-interval
ordinary-gravity fall/contact/sleep/wake/Acid chain. Actual Lava ignition has its
own retained quantity assertion. Registered 1/4/8/12/16-body populations and
the seventeenth deferred component run actual owner intervals. A 33,280-rectangle
native terrain specimen requires explicit global-capacity refusal, unchanged
native physical hash and complete physical-resource retirement.

The ordinary application worker handoff, integrated UI, graphical authoring,
complete save/replacement paths and portable Windows evaluator require separate
source-matched application qualification on the reconciled implementation.

## Owner material and operation matrix

Every supported entry below is an experimental Draft/HOLD capability. Native
catalogue availability does not imply coherent-body admission or exact save
continuation. The allowlist is defined by
`native/include/cybersand/object_shard.hpp::structural_material_supported`.

| Material or operation | Admission | Actual scope and remaining limit |
|---|---|---|
| Wood, ID 7 | Supported coherent material | Disconnected structural cells retain native payloads, become physical bodies, split, corrode, ignite, change geometry/mass/COM/inertia and use the bounded native-return protocol. The original gravity-driven five-Wood ledger remains independently required. |
| Wall 1, Concrete 31, GraniteBlock 40, RedBrick 43, IndustrialBrick 57, ReinforcedConcrete 58 | Supported inert coherent architecture | Disconnected components may become bodies; boundary-connected structures remain native terrain. Admission requires their existing inert rule contracts, not visual appearance. |
| SteelPlate 62, PaintedSteel 63, CorrugatedSteel 64, SteelGrating 66, CeramicTile 70, ChemicalGlass 71, DarkGlass 72 | Supported inert coherent architecture | Identity and cell payload survive ownership transfer. No new melting, fracture-strength, density or corrosion law is inferred from a material name. |
| Acid 12 and Lava 8 | Native environmental reagents | Actual native Acid can sever and further corrode detached Wood; native hot Lava can ignite continuing detached Wood. These liquids do not become coherent rigid material. |
| Water 3 | Native environmental material | Actual native Water extinguishes detached burning Wood in the cumulative fixture while retaining all 255 Water quanta across visible/overfill/ballistic ownership. The selected coordinator retains bounded contact/displacement paths. This does not establish general fluid/rigid coupling, hydrostatic buoyancy, Salva integration or arbitrary coherent-Water admission. |
| Sand 2 | Native material; bounded cargo path | An eight-Wood open pocket receives one truly falling native grain, updates installed mass from 8 to 9, continues and returns eight Wood plus one Sand natively. A five-Wood thin-cup case remains degraded: microunit physical-origin rounding can conservatively obstruct the aperture and retain Sand natively. Painting Sand does not make a rigid Sand body; arbitrary excavation/cargo is outside this scope. |
| Fire 6 and Smoke 4 | Native or owned reaction products | The existing chemistry/product lifecycle owns these outputs; users cannot promote an arbitrary painted Fire/Smoke region as structural matter. |
| Plant 11; BroadOak 167; GiantRedwood 186; LivingLattice 197 | Refused as coherent tissue | The cumulative fixture preserves material/state_a/state_b exactly across attempted structural discovery. Their native biological state is not converted into Wood or duplicated. This fixture does not qualify mature forest disturbance or the original 8,192-tick maturity contract. |
| Other living materials, roots, trunks, branches and all other unlisted catalogue entries | Native-only unless separately admitted | Keep ordinary native simulation. Tissue appearance, mechanical contact and palette membership confer no coherent-material support. Uncharacterised biological responses remain uncharacterised. |
| Native biological retirement into Wood 7 | Supported existing material transition before admission | An unsupported-parent living stem can become Wood through the existing native biological law. Only that resulting Wood may then be promoted. The cumulative fixture checks the native species debit/Wood credit, no living-ID promotion and preservation of the depleted `state_a=255` marker through promotion and return. It does not add direct coherent biological support. |
| Ordinary native paint beside bodies | Supported | Paused tools retain actual receipts; live stamps must pass the complete occupancy preflight. Owned material replacement refuses. Structural erase/split uses witnessed owner actions. |
| Native return | Supported within the existing narrow domain | Requires supported structural payload, sufficiently slow motion, quarter-turn lattice alignment, resident empty destinations and acknowledged retirement. Sleeping alone does not establish eligibility. |
| Current coherent-material save/reconstruction | Refused | Ordinary save formats do not encode the complete native ownership ledger. Save an authored start or keep the current World open; restart/restore is a new session, not exact continuation. |
| End mechanics | Supported with session replacement | Retirement fences the old native World. Restore the authored start or load another session; the retired World is not resumed as native-only state. |

The current coherent mass contract counts each occupied structural/cargo carrier
as one mass unit. Removing or redistributing carriers updates mass, COM and
inertia exactly under that contract. Catalogue-dependent physical density is
not established by this implementation, and mixed-material bodies must not be
presented as calibrated real-material mass models.

The native catalogue's `MaterialDefinition.density` is a directional cell-swap
comparison rank. `MaterialRules::can_density_exchange` compares those ranks;
`material_audition_supports_density` explicitly scopes its consumer away from
body mass and impulse. Wall's 65,535 value is a transport sentinel, while Wood's
rank is 720. Reusing those numbers as rigid-body mass would introduce an
unreviewed mechanical law and invalidate the original unit-carrier conservation
controls. Material-dependent mass remains an unfulfilled objective requiring a
separately reviewed physical policy.

The fixed envelope is 16 material bodies, 16,384 cells per body, 131,072 aggregate
body area, 512 shape rectangles per body and 1,024 aggregate mechanical shapes.
Complete resident regions are 64–1024 cells per side, at most 1,048,576 cells;
terrain has at most 256 tiles and **32,768 rectangles globally**. A seventeenth
component remains native/deferred. A complete terrain successor exceeding the
global rectangle budget refuses before installing any of that successor's
colliders; no fragment is silently deleted or geometry silently simplified.

Removing the final structural cell retires its physical body immediately after
the geometry acknowledgement, while its empty native `Draining` slot remains
fenced until the next completed native product/exchange step. A pending fragment
therefore resumes at that next native boundary rather than acquiring the slot
during the erase call. This distinction is visible at the 16-body ceiling:
physical body count can briefly be 15 while all 16 native slots remain retained.

## Fragment activation and sleep

Material bodies are reserved frozen with collision layer/mask 0 and become rigid
with layer/mask 1 on activation. Since FRAGMENT-CONTACT-004 (Draft/HOLD) a body
is always activated awake. An incoming sleep flag is counted in
`sleep_requests_awakened` and does not force sleep on activation. Rapier
determines subsequent sleep. Segment observation and native commit see the
same sleep sample without an intervening owner state write.
Sending a body to sleep in the same transition left the selected Rapier backend
without a contact against the static terrain it rested on. In Timber and Acid, a
one-cell Wood split child then fell through the intact Wall floor and held the
session at interval 337 (`NotResident`). A refused commit also carries an
owner-side `owner_witness` naming bodies whose attempted footprint leaves the
admitted bounds. See [FRAGMENT-CONTACT-004](../operations/fragment-contact-004.md).

## Structural Split

`action("split")` erases one full line of the selected body's structural cells
through the witnessed per-cell erase, then synchronises the population. Since
FRAGMENT-CONTINUITY-005 (Draft/HOLD), the line is chosen from occupied structural
cells, not from the carrier frame. It runs along the longer occupied axis and is
the interior line that best balances structural cells on both sides (ties: carrier
centre, then occupied centre). A parent keeps its carrier after a split, so the old
fixed `width / 2` column was empty on every repeat. The receipt adds `cut`,
`split_outcome` (`separated`, `separated_deferred` or `notched`) and
`new_body_ids`. Bodies under three occupied cells in both directions refuse with
`material_split_too_small`; a line with nothing erasable refuses with
`material_split_empty`. Neither changes state, and no accepted Split commits zero
cells. See [FRAGMENT-CONTINUITY-005](../operations/fragment-continuity-005.md).

## Mature botanical contact boundary

The additional `test_workbench_mechanical_biology_capacity.gd` grows the original
256-by-768 BroadOak seed/soil specimen in the actual cumulative native World,
then lends that same World to the selected Rapier owner. It records the original
8,192-tick horizon independently. In the pinned-625 Linux observation that
horizon still scanned 17,272 cells and scheduled 13 jobs; the separately bounded
hazard preflight reached literal rest after 593 further ticks. Sixteen additional
literal resting controls precede mechanical admission. This is not closure of
the original maturity or forest obligations.

The mixed continuation authors 17 SteelPlate components, admits 16, and preserves
the seventeenth natively. It exercises 2,048 actual native intervals with 8,203
mechanical segments, deferred fragmentation, exact draining-slot release,
continuing physical motion, sleep/wake, live Sand/Water edits, native root and
branch cuts, observed recolonisation and a separate complete trunk blocker.
Every material is compared with the native/coherent lifetime accounting ledger
at every completed interval. No living ID is promoted. The 255 authored Steel
carriers become 237 solely through the three-cell split and explicit fifteen-cell
body retirement.

The strict mixed crown-retirement assertion in the original cumulative
observations **failed**: ten unsupported
native foliage cells remain above the complete trunk blocker while sleeping
coherent-body raster masks cover their source cells. Their recorded parents are
Empty and unmasked. An independent World restored from the same pre-mechanical
mature checkpoint, with the same botanical and Sand/Water edits but no mechanical
objects, retires the entire crown. The mixed run produces 7,204 depleted native
Wood cells and retains 1,782 living cells below the blocker, but those positive
results do not erase the ten retained crown cells. The fixture keeps its zero
living-crown assertion and nonzero process exit. This was an explicit
mixed-domain defect in that source; the admission-closure correction and fresh
execution below preserve the original failure.

Source masks suspend native source processing, and a masked parent can suspend
support observation even when its stored material has become Empty. The original
unmasked botanical hazard protocol remains unchanged. No coherent biological
admission, cell deletion, mask tolerance change or new biological law is inferred
from this observation. The evidence record keeps independent native masking
controls, the original strict failures and a separate physical-unmask diagnostic.
In that separate diagnostic, owner-delivered impulses matching the ordinary
Pulse strength (18 velocity units per mass unit) lift the admitted bodies; all
ten retained crown cells subsequently retire during 128 additional native
intervals. This recovery does not change the initial strict failure, does not
claim exact save continuation and does not require a native state rewrite.
The complete original receipts and source/runtime identities are retained in
`docs/audits/cumulative-mechanical-reconciliation-001/specialist-b-mature-biology-capacity-qualification.json`.

### Admission-closure native contact correction

The successor corrects the ownership disagreement in `Coordinator::reconcile_overlap`.
The conservative mechanical raster still reserves the complete body geometry for
collision, displacement and accounting. Where a raster contact cell contains
retained native hard terrain, that terrain remains the native source and
collision authority; the coordinator no longer overlays it with a mutable Wall
proxy. This keeps existing botanical support and retirement laws executable.
Immutable actor occupancy and the native World source-mask rules are unchanged.

Native conversion or authoring invalidates the accepted composition witness.
The next owner boundary displaces any resulting movable carrier with its exact
payload and restores mechanical occupancy over the vacated cell, even when the
body pose is stationary. The focused native regression retains the original
terminal BroadOak tuple, tests supported rest followed by parent severance with
one and four workers, checks exact Dust and Steel quantities, rejects stale
composition reuse, and verifies Water exclusion after the contact cell retires.
Both attached and standalone owners also exercise explicit hard-terrain removal
and immediate stationary occupancy restoration without advancing native time.

This is a bounded native ownership correction. It does not alter the original
8,192-tick maturity contract, coherent biological admission, body budgets, or
the strict cumulative selected-engine fixture. Original failed executions remain
failed; fresh source-matched selected-engine and Windows executions are separate
admission gates.

The first corrected source, `efc882ce1faed9b895fedb2ca80ede8d6d1f8ca3`, was
independently executed with its fresh GCC 13.3 native candidate, official Godot
4.7 and the selected Rapier runtime. The unchanged strict fixture completed
naturally with 24,389 checks and no failures: zero living cells above the blocker,
1,782 below, 7,204 native Wood cells, exact Steel accounting and all 2,048 native
intervals completed. The original failed source was first independently replayed
and reproduced its 24,901-check failure. The 512-check difference is the original
fixture's conditional 128-interval physical-unmask diagnostic, which is entered
only after the crown assertion fails. No assertion or horizon was reduced.
The same first corrected runtime passed the existing worker/segment matrix for
one and four native workers and every segment count from one through sixteen,
plus partial/cancelled interval and original same-World Acid/Wood witnesses.
These Linux checkpoint results, hashes and remaining gates are recorded in
`docs/audits/cumulative-production-admission-closure-001/native/native-closure.json`.

### Natural dead-Wood continuation

The separate `test_workbench_mechanical_biology_return.gd` inherits the complete
strict mature fixture. In the original failed-source execution it continues
after the physical-unmask control. A supported settled six-cell Steel
body returns into the same native World and releases exactly one ownership slot.
Existing bounded discovery then admits a seventy-cell native Wood component
whose depleted `state_a=255` was produced by the original biological law. No
living material is admitted, and the fixed sixteen-body ceiling is retained.

The initially interlocked Wood moves only 0.00365 cells during sixty-four gravity
intervals. A distinct ordinary-authoring control removes 204 surrounding native
Wood cells, with an explicit occupancy refusal preserving one protected cell.
The existing finite Pulse then produces 27.61 cells of actual displacement.
Further structural editing removes exactly six coherent Wood cells. Existing
ignition creates accounted Fire products; the original 512-interval observation
still has no consumed Wood, with a live countdown of 22. Actual Fire exposure can
renew the shared combustion countdown, so this fixed horizon is not proof of a
completed burn. The separate continuation witnesses the first actual Wood debit
after 556 intervals, with twenty total owned Fire emissions. This does not claim
that the whole body has burned away.

The selected physical backend witnesses each material change: unit-carrier mass
is 70 on admission, 64 after the cut and 63 after the first burned cell. COM and
inertia are independently compared with surviving carrier moments and queried
back from the actual physics server after each installed geometry revision.
Eight retained Fire/Smoke products at the last observation have zero rigid mass
under the unchanged carrier policy. This evidence does not supply the separately
unfulfilled material-density policy.

On the first corrected source above, the unchanged continuation also completed
naturally: 27,068 checks and no failures. It retained the seventy-cell natural
Wood admission, sixteen-body ceiling, finite Pulse displacement and six-cell
structural cut, and observed one chemically consumed Wood cell and twelve owned
Fire products by its 512-interval sample. This execution no longer needs the
original conditional 128-interval lift control, so the continuation starts at a
different native frontier. The original 512-interval no-burn and 556-interval
first-burn observations remain historical results, not retrospectively passed
requirements. Neither execution admits living biological state as a rigid body.

These are continued physical and chemical controls within the original World,
not a reconstruction of coherent material. The strict inherited failure still
causes natural exit one. The optional continuation is not part of the successful
portable-application case registry, and it does not replace the unchanged
731-interval Acid/Wood sequence or the original botanical maturity horizon.

### Supplemental execution budget

Run the strict base fixture with the selected Godot 4.7 executable and the
source-matched native and repaired Rapier libraries staged by
`tools/cumulative_mechanical/run_biology_capacity.py`. The direct fixture command
is `Godot --headless --audio-driver Dummy --path <staged-godot-project> --script
res://tests/test_workbench_mechanical_biology_capacity.gd`; the optional dead-Wood
continuation substitutes `test_workbench_mechanical_biology_return.gd`.

Measured development Linux runs of the larger optional continuation used about
110–133 seconds wall time and at most 252,740 KiB process RSS. These measurements
include native seed growth, the mechanical campaign and the independent native
hazard control, but exclude editor import and source staging. They are
observations on this host, not portable upper bounds. The source-bound runner
allows 600 seconds for import and 1,200 seconds for the fixture. Reserve additional
memory for the editor, staged files and operating system; a one-GiB process
allowance exceeds the observed peak but is not a qualified universal ceiling.

### Same-frontier occupancy reuse review

This optimization remains an **isolated, unadmitted proposal**. Its actual
sixteen-body workload retained adverse inclusive timing despite lower occupancy
cost, so correctness qualification is not permission to include it in the
cumulative runtime. The following contract describes that separately reviewable
candidate, not the admitted production behavior.

The candidate skips identical clear/restamp only within the same completed native
tick. Every new native interval retains literal wake and contact opportunities.
Full admission, exact coordinate/body identity, fresh composition revisions,
chemistry-claim retirement and contact/ballistic accumulator resets remain in
force. The rejected cross-tick prototype lost blocked-Sand contacts and is not
an admitted optimization. In particular, this change does not remove the mature
mixed specimen's persistent per-native-tick work or the original masked-crown
defect. The later contact correction above is a separate change.

The independent `test_transient_composition_discovery.cpp` enables the opt-in
settled-discovery observer. Across repeated publications, real native edits
between segments and final empty-roster retirement, it compares complete native
and physical hashes, accounting, tile coverage, live occupancy and classified
payload against literal clear/restamp. Redundant mask witnesses fall from 3,073
to 193 while these semantic observations remain equal. Observer revisions and
work counters intentionally avoid the skipped no-change mutations.

## Inspector observation cost

`body_summary(id)` returns detached completed scalar identity, mass, COM,
inertia, pose, velocity and revision values. It keeps the same World/generation
fences as `frame()` but omits unrelated cell arrays, RGBA and terrain data. The
full detached diagnostic frame and body-presentation APIs remain available.

`benchmark_workbench_mechanical_inspector.gd` compares the original full-frame
copy and roster scan with the scalar summary on the same actual native/Rapier
World. It alternates pair order for populations 0/1/4/8/12/16, both paused and
with 61 real four-segment intervals interleaved. Each timing sample is the mean
of 32 observer calls. It checks scalar equality and unchanged native time and
revision during every measured pair. This is an isolated inspector-cost
experiment, not an owned/legacy physics-throughput or rendered-FPS claim.

`test_workbench_mechanical_retirement.gd` invokes retirement from an actual
selected-backend contact callback and immediately frees the original caller
host. It witnesses retained body, native World and private viewport through the
query, preserves the consumed partial interval, drops caller references, then
requires custody retry to release the final component reference, root viewport
and physical-space lease. Natural process termination is part of this test's
execution gate; a terminal assertion record alone is insufficient.

`test_workbench_mechanical_material_ecosystem.gd` adds all 14 structural
identities in one actual body, independent authored-cell COM/inertia witnesses,
selected-backend mass-property readback, changed geometry and complete native
return. Its Water, bounded Sand cargo and native dead-tissue transition cases
use the same actual World and selected Rapier owner. The thin-cup population is
reported separately as `DEGRADED` when its transfer target remains unmet; the
earlier failed transfer assertions remain preserved in
`docs/audits/cumulative-mechanical-reconciliation-001/specialist-b-ecosystem-qualification.json`.
The positive thicker-floor control does not erase the thin-cup observation or
qualify a general subcell-clearance correction.
