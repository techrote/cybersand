---
title: PixelFlyers material structures and geometry qualification
status: Current
document-kind: reference
scope: Native aircraft-local material ownership, exact geometry, mass properties, fragmentation and bounded reaction witnesses; integrated owner acceptance remains separate
canonical-for: [pixelflyers-material-structures]
last-reviewed: 2026-12-01
related-documents: [../../architecture/rigid-body-and-cellular-coupling.md, ../../systems/physical-actor-rigs.md]
---

# PixelFlyers material structures and geometry qualification

## Native ownership and actual geometry

**Current experimental implementation:**
[`aircraft_structure.hpp`](../../../native/include/cybersand/aircraft_structure.hpp)
owns the aircraft-local material array. Its Godot adapter,
[`CyberAircraftStructure`](../../../godot/native_extension/cyber_aircraft_structure.hpp),
returns copied values through the
[`aircraft_structure.gd`](../../../godot/scripts/pixelflyers/aircraft_structure.gd)
runtime helper. This is an independent bounded airframe owner. It does not import
the unaccepted ObjectShard M4 implementation or claim its fracture qualification.

The local grid accepts Empty and existing native Solid material IDs. Material
identity and descriptor density determine structural mass. The configurable
`mass_scale` converts the engine's existing density ratios to authored mechanical
mass units; it is not a claim of SI aircraft calibration. Every occupied cell is
a unit square, including its own polar inertia. Centre of mass and total inertia
are recomputed from the actual retained material after a successful edit.

Cells use integer coordinates inside the configured grid. Physics and rendering
share a centred local frame: cell `(x,y)` has centre
`(x + 0.5 - width/2, y + 0.5 - height/2)`. Collider centres, material render runs,
component centres, aerodynamic centroids and centre of mass use that frame.

The collision representation exactly covers occupied cells with nonoverlapping
rectangles. Matching row runs merge vertically. The implementation never fills a
hole to satisfy a collider budget. An edit that would exceed capacity refuses
atomically, leaving materials, geometry, revision and outbox untouched.

| Bound | Current value and behaviour |
|---|---|
| Local material grid | Each side at most 64; at most 4,096 cells |
| Authored regions | At most 16 unique IDs |
| Exact collider rectangles | At most 128 per material owner; over-budget edits refuse |
| Pending material parcels | At most 8,192; capacity refusal never discards material |
| Fragments per extraction | At most 8; minimum component size is explicit |
| Serial range | Positive integers through 2^53−1, preserved exactly in JSON |
| Mass scale | Finite 10^-9 through 10^-2 |

The principal Workbench admission limits remain separately enforced. These
airframe limits do not raise general actor, total proxy or terrain capacity.
The native Workbench owner accepts up to 128 exact rectangles only when its
immutable `material_geometry` flag is true. Other owners retain the existing
eight-rectangle ceiling. Each material aircraft still has one actual body, one
response budget and one mass/COM/inertia state.

## Native coupling and fast traversal

The material owner sample uses rectangle offsets relative to the actual COM;
world-space mask centres still come from the actual body pose and authored local
geometry. Its generic initial physical row is also COM-based. Material payload
changes may update mass, inertia and a common COM offset without changing the
rectangles' relative layout. Geometry edits require a reconstructed session.
Native admission caps mass at 1,000, inertia at 10^9, and each COM-relative offset
at 64 cells. Samples that resize or independently move proxies refuse.

The material path bounds each proxy's combined translation and rotational corner
travel to 128 cells per publication. Admitted sweeps sample at most half-cell
spacing, including travel beyond the legacy 32-cell endpoint fallback. An
over-budget sample refuses before replacing the accepted occupancy. This is a
bounded cellular sweep approximation; Rapier CCD and flight-level collision
qualification remain distinct.

The expanded fixed contact workspace holds 1,024 bins and 2,048 quadrature nodes,
uses 147,456 bytes once per native Workbench, and shares one owner response
budget across all rectangles. The maximum-capacity test checks finite forces,
passive energy, excess-input rejection and unchanged short-roster arithmetic.
Its AddressSanitizer/UndefinedBehaviorSanitizer run passed; LeakSanitizer remains
unavailable on this host.

## Material change, aerodynamic consequences and transfers

`remove_rect` and `remove_disc` remove actual material. The changed geometry
updates mass, centre of mass, inertia, connectivity, exact colliders and authored
region availability under one revision. Unchanged mechanical observations reuse
that geometry; they do not repeat connectivity or mass scans each physics step.

Aerodynamic regions publish the fraction of their original occupied area that
remains, and the geometric centroid of that remaining area. The flight model uses
these values for actual surface forces and their points of application. This
fraction measures occupancy, not structural strength. Propulsion regions expose
the same inspectable material-availability rule. Fragment owners retain their
share of the *original aircraft's* aerodynamic area; a detached part does not gain
a full wing merely because ownership changed.

Removed cells enter a native pending-material outbox with monotonic parcel
serials. `pending_parcels` does not relinquish ownership. The exclusive
environmental owner must place actual material successfully before the host calls
`acknowledge_materials`. Duplicate, stale or nonexistent acknowledgements refuse
the complete request. Pending parcels and all transfer counters survive export
and reopening.

The native ledger checks both cell count and material mass. Its mass identity is
initial mass plus explicit native-reaction mass change equals current structural
mass plus pending, released and detached mass. Released and detached counters
record ownership transfers; a pending parcel is not already a World cell.
The host must coordinate World placement and source acknowledgement at a safe
transaction boundary. Source removal alone does not qualify that integration.

Four-neighbour connectivity identifies disconnected structures. The component
containing the central anchor remains the principal body; if the anchor no longer
exists, the largest component remains. Eligible fragments are transferred into
independent native owners, largest first with deterministic ties. Components
below the requested minimum or beyond the available body budget remain owned by
the principal structure with their exact collider. Every returned fragment owner
must be retained until physical admission or deliberate laboratory teardown.

The runtime helper provides the centre-of-mass velocity correction for
fragmentation and material changes: the new COM velocity is the old COM velocity
plus angular velocity crossed with the rotated COM displacement. The planar
momentum witness verifies both linear and angular momentum across extraction.
`combine_mass_properties` uses the parallel-axis theorem for payload and ballast.

Intermediate weighted sums, moments and final COM/inertia must also remain
finite. Individually finite inputs can overflow multiplication; the adapter
refuses these cases before admitting a nonfinite physical mass matrix.

## Ballast release and immediate physical mass

The inert ballast rack represents the same uniform 4 by 4 square before and
after release. Its own polar inertia is `8 * mass / 3`; its stored local offset
is its actual mass centre. New aircraft use an external rack at `(0,22)`.
Mass trim changes the horizontal offset while retaining the stored vertical
offset. Explicit laboratory ballast adjustment is an authored mass resource;
it does not claim prior material collection from the World.

Admission checks combined mass, inertia and every COM-relative collider offset.
It also checks empty and full cargo endpoints before accepting an aircraft.
For the fixed compartment centre, intermediate COM coordinates stay between
those endpoints, while mass and inertia reach their maximum when full. This
prevents collection or release from crossing a native admission limit after
the World has already accepted a material transfer.

Release reserves logical, physical body and collider proxy capacity. The rack
must not overlap retained parent material, another body or hard terrain, and the
new body must fit within the canvas. Obstacle queries use the aircraft session's
actual permanent physics space, including provisional SubViewport worlds. A refusal retains original state and sole
ownership. The source structure and material cargo ledger do not change.
The released native owner contains sixteen Metal cells with the stored mass;
its motion inherits the rigid velocity field at the actual rack. Together with
the parent COM velocity correction, this decomposition preserves linear and
angular momentum and kinetic energy without an external impulse. The inert
square receives body drag, with no inherited aircraft wing lift or propulsion.
Ordinary detached aerodynamic regions retain their own actual availability.

The production-path
[`test_drop_weight.gd`](../../../godot/tests/pixelflyers/test_drop_weight.gd)
covers nine model/mass/rack/rotation combinations, eight refusal cases, actual
native geometry and reconstructed Rapier mass/motion, momentum/energy accounting,
inert aerodynamics and teardown. It also requires saved offset64 ballast to
refuse if the resulting COM-relative geometry exceeds native admission.
The recorder stops at the retained-World apply fence; the integrated Workbench
gate separately exercises actual owner replacement. The initial 242-check
version passed at checkpoint `a405ddf2d9e55c590f4df7759df9b8f3109c1920` in
[pinned Linux CI](evidence/structures/ci-a405-linux.json) and the
[actual extracted Windows application](https://github.com/techrote/cybersand/actions/runs/46544345901/job/142293679473).
The separate Windows rendering gate failed at that checkpoint; these application
results do not qualify the complete evaluator. The later tiny-fragment additions
below require their own exact-source CI run.

The pinned Rapier addon also needs immediate solver-matrix synchronization
after custom COM/inertia changes and after provisional bodies thaw. The
[source-backed candidate and strict physical impulse oracles](../../systems/pixelflyers-mass-properties.md)
distinguish the addon's reported fields from actual impulse response.
Synchronization is restricted to a live dynamic body on the main thread.
Ordinary Workbench pause gates stepping and input; provisional preparation
separately freezes bodies until adoption. The helper does not replace the COM
velocity correction or the independent runtime acceptance gates.

## Small-fragment inertia

The physical definition and live payload acknowledgement preserve the validated
native inertia. The earlier `max(0.01, inertia)` substitution changed tiny-body
response and could add rotational energy during fragmentation. At WISP's authored
material scale, a 2 by 2 Wood fragment has an analytic inertia of approximately
0.004764741. Its valid inertia must reach Rapier unchanged.

Admission also protects the actual lower bounds. The
[native publication adapter](../../../godot/native_extension/workbench_granular_coupling.inc)
requires mass and inertia of at least `1e-9`. The pinned addon's
[inverse mass and inertia calculation](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/bodies/rapier_body.rs)
uses approximate-zero checks; its locked godot-rust 0.5.5 dependency defines
[that threshold as `1e-5`](https://github.com/godot-rust/gdext/blob/v0.5.5/godot-core/src/builtin/math/float.rs).
The catalogue refuses that numerically zero domain, including empty/full cargo
endpoints, before construction. It does not fabricate a larger mass or inertia
and does not silently discard detached material.

The added regression extracts an actual four-cell native component through the
production fragment planner, reconstructs the two Rapier owners, and checks
momentum and energy conservation. It then checks the physical angular response
to a known impulse, followed by another first-impulse check after one actual Sand
cell leaves a native payload inventory and the live mass acknowledgement runs.
The native coupling suite independently admits the small positive inertia and
rejects values below its existing lower bound. These additions remain unqualified
until the corresponding new source is executed; the prior 242-check result does
not include them.

## Containment and bounded native reactions

Compartment regions describe interiors. A revision-cached empty-space flood fill
determines whether an interior reaches the outside of the grid. A puncture
therefore changes an inspectable breach state; there is no health-percentage
leak switch. Actual inventory leakage is a separate host/payload integration.

`react_contact` calls the existing native `MaterialRules::pair_reaction` resolver.
It admits only exterior-contact reactions whose environmental source product
equals the source material, allowing that World cell to remain unchanged. A
reaction that transforms or consumes its source is refused until an atomic
two-owner transfer exists. No custom fuel recipe, combustion law or temperature
solver is introduced.

The controlled Fire/GypsumBoard witness uses the actual native rule to produce
Dust. Dust leaves the structural array and remains in the pending outbox. A
second exposed layer can then react, creating a progressive containment breach.
Sealed interior faces cannot receive outside-contact reactions until connected
to the exterior. `contact_candidates(maximum,cursor)` returns at most eight copied
probes from native exterior-face geometry cached at revision time. The probe
binds an aircraft cell, its actual material ID, revision and adjacent exterior
point. Cyclic advancement follows acknowledged probe reads, including Empty
observations, so throttled sampling cannot repeatedly inspect only one subset.

`preview_contact` runs the same native pair-rule applicability check without
changing cells, revisions or ledgers. The exclusive World worker supplies actual
environmental material observations; main applies only matching target/revision
events at the existing paused reconstruction boundary. This leaves World reads
on the worker and permits source-preserving reactions without a second World
owner. Source-consuming reactions remain refused. Compartment breach is the
native flood-connectivity observation used by the payload leakage contract.
Full Wood combustion, heat conduction and crash-driven erosion remain separate.

## Finite canvas admission

The native finite setup descriptor now admits sides through 8,192 cells with an
independent 16,777,216-cell total-area ceiling. Native normalization and direct
initial pressure-capacity scans enforce that area boundary as well. The legacy
default preparation allowance remains 1,024 square; larger Workbench worlds
must supply explicit limits. The standalone
[`canvas admission test`](../../../native/tests/pixelflyers/test_flight_world_admission.cpp)
checks all eight supported flight dimensions, over-side and over-area rejection,
coordinate overflow and unchanged default limits using sparse native payloads.
That unit test does not claim full-world allocation or traversal; the integrated
Workbench environment gate supplies that evidence.

## Qualification and remaining acceptance

The standalone
[`native test`](../../../native/tests/pixelflyers/test_aircraft_structure.cpp)
covers analytic mass/inertia, mixed densities, exact collider raster coverage,
surface loss, connectivity, fragment caps, native reactions, containment,
ownership ledgers, failed transactions and reopen. Its deterministic editing
stress performs 4,096 operations, including 1,306 actual geometry mutations and
512 damaged-state reopen comparisons. It explicitly exercises an edit that
would require a 129th collider. This is an editing stress test, not a flight soak.

The
[`actual Godot/Rapier test`](../../../godot/tests/pixelflyers/test_aircraft_structure.gd)
checks native JSON serialization, immutable snapshots, hostile input, actual
Rapier mass and COM, impulse response, fragment momentum and direct integration
with the optional aerodynamic flight model. The first recorded 4.7 run passed
51 assertions. Removing 24 wing cells changed mass from 4.914 to 4.770, reduced
wing area to 61.9048%, and changed upward lift from 138.6 to 85.8 under identical
airflow. The same 10-unit impulse changed actual Rapier speed from approximately
2.0350 to 2.0964. Aerodynamic torque changed with the new surface centroid and COM.

Stage-one evidence is in
[`native-structure-stage1.json`](evidence/structures/native-structure-stage1.json),
[`sanitizers-structure-stage1.json`](evidence/structures/sanitizers-structure-stage1.json)
and [`godot-structure-stage1.json`](evidence/structures/godot-structure-stage1.json).
The native suite passed with AddressSanitizer and UndefinedBehaviorSanitizer.
LeakSanitizer was unavailable because this host runs under ptrace; that is an
explicit missing gate, not a leak-clean result. The Godot receipt records an
intermediate native binary; final source-matched rebuild and rerun remain separate.

The rebuilt stage-two Linux diagnostic runtime passed the same 51 structure
assertions and 50 actual native coupling checks. A controlled 64-cell traversal
displaced four intervening Sand cells while conserving all 24 stored Sand cells;
the inherited endpoint path displaced none. The exact 128-cell sweep boundary
was admitted and 129 cells refused without failing the World. These observations
are in [`godot-structure-stage2.json`](evidence/structures/godot-structure-stage2.json)
and [`native-coupling-stage2.json`](evidence/structures/native-coupling-stage2.json).
The diagnostic build allowed local compiler drift; pinned CI delivery and owner
evaluation remain separate.

An additional 4,096-step actual native publication stress kept 128 rectangle
proxies, changed mass/COM/inertia and rotation, and completed all 4,096 semantic
World ticks with finite response values. This controlled adapter workload took
2.498 seconds on the Linux test host; coupling p50/p95 was 314/392 microseconds,
with a 1,579-microsecond maximum. It is neither full flight throughput nor a soak.
See [`native-coupling-stress.json`](evidence/structures/native-coupling-stress.json).
The existing six-actor, 16-body, 20-mask Workbench regression also passed all 351
checks across 300 actual coupled steps and 59 material writes, recorded with the
compound capacity witness in
[`compound-capacity-stage2.json`](evidence/structures/compound-capacity-stage2.json).

`tools/pixelflyers/native_manifest.py` reuses the repository's committed-source
identity reader. Capture inputs before a source build, then run `sourcebuild`
with that capture and actual output. Both platforms bind the complete native
roster, including the new material owner headers. Changed source, missing inputs,
wrong platform and changed runtime bytes refuse. The manifest does not inherit
historical acceptance or claim its own execution gates.

## Evaluator evidence custody

The application runner requires a unique successful terminal assertion record
as well as a successful process exit. Source commit, actual runtime bytes,
executed test source and original logs are bound together. The standalone native
matrix records normal and ASan/UBSan builds, source inputs, compiler identity,
full compiler arguments and original execution logs. The stager compares the
compiler observation to the actual source-build record and rejects incomplete
or inconsistent required gates.

Windows rendered qualification requires eight original PNGs: the flight depot,
five Flight Lab tabs, SKYLINE and STRATOS. Receipts bind source, native runtime,
test, original log, image dimensions and exact file bytes. Structural PNG checks
reject corrupt or truncated images. These are automated application witnesses,
and grant no physical owner acceptance. Custody unit tests use synthetic
fixtures solely to check refusal behavior; those fixtures are never runtime
qualification evidence.

The source-build verifier deliberately requires the exact built commit.
Retaining the two qualified binaries and two manifests creates a separate Git
publication commit; it must not rewrite the manifest's tested source, build tree
or capture to that new commit. The explicit `verify-published` command admits
only the immediate single-parent child whose complete change set is exactly
those four runtime paths. It checks a clean tracked checkout, unchanged native
and builder inputs, both the committed manifest and canonical LFS pointer, and
the original qualification source/runtime identity. Extra source changes,
descendants, merges, stale pointers and substituted records refuse. This proves
publication identity, not additional execution or physical acceptance.

The publisher runs `stage_runtimes.py check-publication --source "$GITHUB_SHA"`
after the bot commit and before pushing under the unchanged source lease. A
retained Linux checkout can also be inspected explicitly:

```sh
python3 tools/pixelflyers/native_manifest.py verify-published --platform linux \
  --binary godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so \
  --manifest godot/addons/cybersand_native/runtime-provenance.linux.json
```

The added Git-history and pointer adversaries are synthetic identity tests;
fresh CI must execute them before their implementation is reported as qualified.

Reproduction commands from the repository root:

```sh
g++ -std=c++20 -O2 -Wall -Wextra -Werror -I native/include \
  native/tests/pixelflyers/test_aircraft_structure.cpp native/src/material_rules.cpp \
  -o /tmp/pixelflyers-structure-test
/tmp/pixelflyers-structure-test
godot --headless --path godot --script res://tests/pixelflyers/test_aircraft_structure.gd
```

Use the repository-pinned Godot 4.7, Rapier and rebuilt native extension for final
runtime qualification. The full integrated Workbench session transaction,
native World material deposition, fragment lifecycle, Windows package and owner
physical acceptance remain distinct from the bounded native/adapter witnesses.
Keep the mission Draft/HOLD.
